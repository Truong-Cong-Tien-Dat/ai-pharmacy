"""Pipeline nhận diện đơn thuốc: ảnh -> YOLO -> VietOCR -> JSON (mục 39).

Điểm quan trọng: pipeline luôn trả về cấu trúc JSON đúng định dạng mà
Core Backend mong đợi, kể cả khi phải dùng đường fallback. Backend không
cần biết engine nào đã chạy thực tế.
"""

from __future__ import annotations

import logging
import time

from .config import settings
from .engines import (
    EasyOcrEngine,
    EngineResult,
    RapidOcrEngine,
    VietOcrEngine,
    YoloDetector,
    deskew_for_boxes,
    load_image,
    segment_row_lines,
    segment_text_lines,
    split_wide_ocr_span,
)
from .parsing import (
    DetectedMedicine,
    filter_section_boxes,
    parse_lines,
    parse_medicine_row,
    sanitize_ocr_text,
)

logger = logging.getLogger(__name__)


class ScanPipeline:
    """Điều phối detect + OCR + parsing."""

    def __init__(self) -> None:
        self._detector = YoloDetector()
        # Thứ tự là thứ tự ưu tiên. RapidOCR đứng giữa: tốt hơn EasyOCR với
        # bản chữ in nhỏ của đơn thuốc, lại nhẹ hơn hẳn vì không cần torch.
        self._ocr_engines = [
            VietOcrEngine(),
            RapidOcrEngine(),
            EasyOcrEngine(),
        ]

    @property
    def detector_available(self) -> bool:
        """Stage 1 (YOLO) đã sẵn sàng hay chưa."""
        return self._detector.available()

    def ocr_engines_status(self) -> dict[str, bool]:
        """Trạng thái từng engine OCR để health check báo cáo."""
        return {engine.name: engine.available() for engine in self._ocr_engines}

    def scan(self, image_bytes: bytes) -> EngineResult:
        started = time.perf_counter()
        warnings: list[str] = []

        image = load_image(image_bytes)

        # --- Stage 1: phát hiện dòng thuốc ------------------------------
        boxes = self._detector.detect_rows(image) if self._detector.available() else []
        if boxes:
            image, boxes = deskew_for_boxes(image, boxes)
        else:
            warnings.append(
                "Không dùng YOLO (thiếu model hoặc không phát hiện được dòng thuốc); "
                "OCR toàn ảnh."
            )

        # --- Stage 2: OCR -------------------------------------------------
        engine_used = None
        lines: list[str] = []
        detected_rows: list[DetectedMedicine] = []
        raw_text = ""

        if boxes:
            # Nếu VietOCR khả dụng, gom toàn bộ span của mọi vùng crop trong ảnh để
            # chạy một lượt predict_batch trên CPU (giảm chi phí gọi nhiều lần).
            vietocr_engine = next(
                (e for e in self._ocr_engines if e.name == "vietocr" and e.available()),
                None,
            )
            if vietocr_engine is not None:
                box_groups: list[tuple[tuple[int, int, int, int], list[list[tuple[int, int]]]]] = []
                all_chunks = []
                for box in boxes:
                    x1, y1, x2, y2 = box
                    crop = image.crop((x1, y1, x2, y2))
                    line_groups = segment_row_lines(crop)
                    row_struct: list[list[tuple[int, int]]] = []
                    for grp in line_groups:
                        grp_spans: list[tuple[int, int]] = []
                        for sp in grp:
                            chunks = split_wide_ocr_span(sp)
                            start = len(all_chunks)
                            all_chunks.extend(chunks)
                            grp_spans.append((start, len(chunks)))
                        row_struct.append(grp_spans)
                    box_groups.append((box, row_struct))

                decoded = (
                    vietocr_engine.read_batch(all_chunks)
                    if hasattr(vietocr_engine, "read_batch")
                    else [" ".join(vietocr_engine.read(sp)).strip() for sp in all_chunks]
                )
                raw_box_entries: list[tuple[tuple[int, int, int, int], list[str]]] = []
                for box, row_struct in box_groups:
                    crop_lines = []
                    for grp_spans in row_struct:
                        vals = []
                        for start, cnt in grp_spans:
                            joined = sanitize_ocr_text(
                                " ".join(
                                    v.strip()
                                    for v in decoded[start : start + cnt]
                                    if v and v.strip()
                                )
                            )
                            if joined:
                                vals.append(joined)
                        if vals:
                            crop_lines.append(" | ".join(vals))
                    if crop_lines:
                        raw_box_entries.append((box, crop_lines))

                filtered_entries = filter_section_boxes(raw_box_entries)
                for (x1, y1, x2, y2), crop_lines in filtered_entries:
                    if settings.debug:
                        logger.debug("YOLO box (%d,%d,%d,%d) OCR=%s", x1, y1, x2, y2, crop_lines)
                    parsed_item = parse_medicine_row(crop_lines)
                    if parsed_item is not None:
                        lines.extend(crop_lines)
                        parsed_item.row_id = f"row_{len(detected_rows)+1:03d}"
                        parsed_item.bbox = [x1, y1, x2, y2]
                        detected_rows.append(parsed_item)
                if raw_box_entries:
                    engine_used = vietocr_engine.name
            else:
                raw_box_entries = []
                for box in boxes:
                    x1, y1, x2, y2 = box
                    crop = image.crop((x1, y1, x2, y2))
                    for engine in self._ocr_engines:
                        if not engine.available():
                            continue
                        crop_lines = engine.read(crop)
                        if crop_lines:
                            raw_box_entries.append((box, crop_lines))
                            engine_used = engine.name
                            break
                    else:
                        logger.debug("Bỏ qua crop không OCR được: %s", box)
                for (x1, y1, x2, y2), crop_lines in filter_section_boxes(raw_box_entries):
                    parsed_item = parse_medicine_row(crop_lines)
                    if parsed_item is not None:
                        lines.extend(crop_lines)
                        parsed_item.row_id = f"row_{len(detected_rows)+1:03d}"
                        parsed_item.bbox = [x1, y1, x2, y2]
                        detected_rows.append(parsed_item)

        if not lines:
            # OCR cả ảnh: hoặc không có bbox, hoặc OCR từng crop thất bại.
            for engine in self._ocr_engines:
                if not engine.available():
                    continue
                lines = engine.read(image)
                if lines:
                    engine_used = engine.name
                    break

        if not lines:
            warnings.append(
                "Không đọc được chữ từ ảnh. "
                "Vui lòng chụp rõ, chính giữa khung hình đơn thuốc."
            )
            return EngineResult(
                lines=[],
                engine="none",
                raw_text="",
                processing_ms=self._elapsed_ms(started),
                warnings=warnings,
            )

        raw_text = "\n".join(lines)
        logger.info(
            "OCR xong bằng %s: %d dòng trong %dms",
            engine_used,
            len(lines),
            self._elapsed_ms(started),
        )

        detected = detected_rows if detected_rows else parse_lines(lines)
        if not detected:
            warnings.append(
                "OCR đã đọc được chữ nhưng không tìm ra dòng thuốc nào. "
                "Ảnh có thể không phải đơn thuốc."
            )

        # Gắn engine vào EngineResult để backend/UI hiển thị minh bạch.
        result = EngineResult(
            lines=lines,
            engine=engine_used or settings.fallback_engine,
            raw_text=raw_text,
            processing_ms=self._elapsed_ms(started),
            warnings=warnings,
        )
        # Gắn tạm danh sách thuốc vào để main dùng, không nhét vào JSON engine.
        result.medicines = detected  # type: ignore[attr-defined]
        result.detector_used = bool(boxes and detected_rows)  # type: ignore[attr-defined]
        return result

    @staticmethod
    def _elapsed_ms(started: float) -> int:
        return int((time.perf_counter() - started) * 1000)


def to_response(result: EngineResult) -> dict:
    """Chuyển kết quả pipeline sang JSON đúng hợp đồng với backend (mục 35)."""
    medicines: list[DetectedMedicine] = getattr(result, "medicines", [])

    payload = {
        "schema_version": "2.0",
        "status": "review_required",
        "medicines": [m.to_dict() for m in medicines],
        "raw_text": result.raw_text,
        "engine": {
            "detector": "yolov8n" if getattr(result, "detector_used", False) else None,
            "ocr": result.engine if result.engine != "none" else None,
            "mode": "model" if getattr(result, "detector_used", False)
                    and result.engine == "vietocr" else
                    ("fallback" if result.engine != "none" else "unavailable"),
        },
        "processing_ms": result.processing_ms,
    }
    if result.warnings:
        payload["warnings"] = result.warnings

    return payload


# Pipeline dùng chung: nạp model một lần rồi tái sử dụng cho mọi request.
_pipeline: ScanPipeline | None = None


def get_pipeline() -> ScanPipeline:
    global _pipeline
    if _pipeline is None:
        _pipeline = ScanPipeline()
    return _pipeline
