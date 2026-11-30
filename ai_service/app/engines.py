"""Các engine OCR/detect, mỗi engine là một lớp có giao diện giống nhau.

Kiến trúc 2-stage (mục 39):

    Stage 1 — Detection: YOLOv8 tìm vùng từng dòng thuốc (Hướng B, mục 40).
              Ưu điểm: giảm lỗi ghép nhầm số lượng giữa các dòng.

    Stage 2 — OCR: VietOCR (ưu tiên) hoặc EasyOCR đọc chữ trong mỗi vùng.

Mỗi engine trả về danh sách dòng text. Nếu thiếu model, service tự hạ cấp
xuoống engine dưới để luồng vẫn chạy được, đồng thời báo engine đã dùng.
"""

from __future__ import annotations

import io
import logging
from dataclasses import dataclass
from typing import Protocol

from .config import settings

logger = logging.getLogger(__name__)


@dataclass
class EngineResult:
    """Kết quả thô của một engine: các dòng text đọc được."""

    lines: list[str]
    engine: str
    raw_text: str = ""
    processing_ms: int = 0
    warnings: list[str] = None  # type: ignore[assignment]

    def __post_init__(self) -> None:
        if self.warnings is None:
            self.warnings = []


class BaseEngine(Protocol):
    name: str

    def available(self) -> bool:
        """Engine có dùng được không (model đã tải hay chưa)."""

    def read(self, image_bytes: bytes) -> EngineResult:
        """Đọc ảnh và trả về các dòng text."""


# ---------------------------------------------------------------------------
# Tiện ích ảnh
# ---------------------------------------------------------------------------


def load_image(image_bytes: bytes):
    """Open full-resolution image and apply EXIF orientation."""
    from PIL import Image, ImageOps

    Image.MAX_IMAGE_PIXELS = 20_000_000
    image = Image.open(io.BytesIO(image_bytes))
    image.load()
    image = ImageOps.exif_transpose(image)

    # Chuyển về RGB để các thư viện OCR không lỗi với ảnh xám / alpha.
    if image.mode != "RGB":
        image = image.convert("RGB")

    return image


def split_into_text_lines(text: str) -> list[str]:
    """Tách text OCR thô thành các dòng có nghĩa.

    VietOCR trả về từng dòng (list[str]), EasyOCR có thể trả về tất cả
    nội dung trong một chuỗi. Hàm này chuẩn hoá về cùng một kiểu: list dòng.
    """
    lines = []
    for raw in text.splitlines():
        stripped = raw.strip()
        if stripped:
            lines.append(stripped)
    return lines


def segment_text_lines(image) -> list:
    """Conservative horizontal line crops for VietOCR recognition.

    This is a Phase 2 baseline, not a trained layout detector. The original
    row image is retained when segmentation is uncertain.
    """
    import numpy as np

    gray = np.asarray(image.convert("L"))
    ink = (gray < 185).sum(axis=1) >= max(2, image.width // 200)
    bands = []
    start = None
    for y, active in enumerate(ink):
        if active and start is None:
            start = y
        if start is not None and (not active or y == len(ink) - 1):
            end = y if not active else y + 1
            if end - start >= 6:
                bands.append((max(0, start - 3), min(image.height, end + 3)))
            start = None
    return [image.crop((0, top, image.width, bottom)) for top, bottom in bands] or [image]


# ---------------------------------------------------------------------------
# Stage 1: YOLOv8 — detect dòng thuốc
# ---------------------------------------------------------------------------


class YoloDetector:
    """Bọc YOLOv8 để phát hiện vùng chứa dòng thuốc.

    Model được nạp một lần rồi cache lại (`self._model`). Nếu file model
    không tồn tại hoặc thiếu thư viện `ultralytics`, detector tự báo
    không khả dụng để pipeline chuyển sang đường khác.
    """

    name = "yolov8"

    def __init__(self, model_path: str | None = None) -> None:
        self._model_path = model_path or settings.yolo_model_path
        self._model = None
        self._load_attempted = False

    def available(self) -> bool:
        if not settings.enable_yolo:
            return False
        if self._model is not None:
            return True

        if self._load_attempted:
            return False
        self._load_attempted = True

        try:
            import os

            from ultralytics import YOLO

            if not os.path.exists(self._model_path):
                logger.warning(
                    "Không tìm thấy model YOLO tại %s — bỏ qua stage detect",
                    self._model_path,
                )
                return False

            self._model = YOLO(self._model_path)
            logger.info("Đã nạp model YOLO: %s", self._model_path)
            return True
        except ImportError:
            logger.warning(
                "Chưa cài `ultralytics` — bỏ qua stage detect YOLO. "
                "Cài bằng: pip install ultralytics"
            )
            return False
        except Exception as exc:  # pragma: no cover - phụ thuộc môi trường
            logger.warning("Không nạp được model YOLO: %s", exc)
            return False

    def detect_rows(self, image) -> list[tuple[int, int, int, int]]:
        """Trả về danh sách bbox (x1, y1, x2, y2) của các dòng thuốc."""
        if not self.available():
            return []

        try:
            results = self._model.predict(
                image,
                conf=settings.yolo_confidence,
                iou=settings.yolo_iou,
                verbose=False,
            )
        except Exception as exc:  # pragma: no cover
            logger.warning("YOLO predict lỗi: %s", exc)
            return []

        boxes: list[tuple[int, int, int, int]] = []
        for result in results:
            for box in getattr(result, "boxes", []) or []:
                try:
                    x1, y1, x2, y2 = (int(v) for v in box.xyxy[0].tolist())
                except Exception:  # pragma: no cover
                    continue

                # Bỏ vùng quá thấp — nhiều khả năng là gạch kẻ/nét giấy.
                if (y2 - y1) < settings.min_crop_height:
                    continue

                boxes.append((x1, y1, x2, y2))

        # Sắp xếp theo vị trí dọc: dòng trên trước, cùng hàng thì trái trước.
        boxes.sort(key=lambda b: (b[1] // 20, b[0]))
        return boxes


# ---------------------------------------------------------------------------
# Stage 2: OCR
# ---------------------------------------------------------------------------


class VietOcrEngine:
    """OCR chính: VietOCR, ưu tiên cao nhất cho tiếng Việt (mục 41)."""

    name = "vietocr"

    def __init__(self, model_path: str | None = None) -> None:
        self._model_path = model_path or settings.vietocr_model_path
        self._predictor = None
        self._load_attempted = False

    def available(self) -> bool:
        if self._predictor is not None:
            return True
        if self._load_attempted:
            return False
        self._load_attempted = True

        try:
            from vietocr import Predictor

            self._predictor = Predictor(
                config_path=f"{self._model_path}/config.yml",
                weight_path=f"{self._model_path}/weights.pth",
                cpu=True,
            )
            logger.info("Đã nạp VietOCR từ %s", self._model_path)
            return True
        except ImportError:
            logger.warning(
                "Chưa cài `vietocr` — sẽ dùng engine OCR thay thế. "
                "Cài bằng: pip install vietocr"
            )
            return False
        except Exception as exc:  # pragma: no cover - phụ thuộc môi trường
            logger.warning("Không khởi tạo được VietOCR: %s", exc)
            return False

    def read(self, image) -> list[str]:
        if not self.available():
            return []
        try:
            results = self._predictor.predict(
                image,
                f"{self._model_path}/config.yml",
            )
        except Exception as exc:  # pragma: no cover
            logger.warning("VietOCR predict lỗi: %s", exc)
            return []
        return split_into_text_lines("\n".join(str(r) for r in results))


class RapidOcrEngine:
    """OCR chạy được ONNX — lựa chọn mặc định cho máy dev (mục 41).

    VietOCR đọc tiếng Việt tốt nhất nhưng cần torch, nặng vài GB. EasyOCR cũng
    kéo theo torch. RapidOCR chạy trên ONNX Runtime: model tải sẵn trong gói,
    không cài gì thêm, nên đây là engine duy nhất chạy được ngay sau khi
    `pip install rapidocr-onnxruntime`.

    Thứ tự ưu tiên: VietOCR (chất lượng tốt nhất) -> RapidOCR (mặc định) ->
    EasyOCR -> heuristic parser.
    """

    name = "rapidocr"

    def __init__(self) -> None:
        self._engine = None
        self._load_attempted = False

    def available(self) -> bool:
        if self._engine is not None:
            return True
        if self._load_attempted:
            return False
        self._load_attempted = True

        try:
            from rapidocr_onnxruntime import RapidOCR

            self._engine = RapidOCR()
            logger.info("Đã nạp RapidOCR (ONNX)")
            return True
        except ImportError:
            logger.warning(
                "Chưa cài `rapidocr-onnxruntime` — sẽ thử engine sau. "
                "Cài bằng: pip install rapidocr-onnxruntime"
            )
            return False
        except Exception as exc:  # pragma: no cover - phụ thuộc môi trường
            logger.warning("Không khởi tạo được RapidOCR: %s", exc)
            return False

    def read(self, image) -> list[str]:
        if not self.available():
            return []

        try:
            # RapidOCR nhận đường dẫn hoặc ndarray; numpy tương thích và
            # tránh phải ghi ảnh xuống đĩa.
            import numpy as np

            array = np.array(image)
            result, _elapsed = self._engine(array)
        except Exception as exc:  # pragma: no cover
            logger.warning("RapidOCR predict lỗi: %s", exc)
            return []

        if not result:
            return []

        # Mỗi phần tử là [hộp, text, điểm tin cậy].
        lines: list[str] = []
        for item in result:
            if len(item) >= 2:
                lines.append(str(item[1]))
        return split_into_text_lines("\n".join(lines))


class EasyOcrEngine:
    """OCR thay thế, dùng khi không có VietOCR.

    Hỗ trợ tiếng Việt (`vi`) và là lựa chọn nhẹ hơn nhiều so với YOLO+VietOCR.
    """

    name = "easyocr"

    def __init__(self) -> None:
        self._reader = None
        self._load_attempted = False

    def available(self) -> bool:
        if self._reader is not None:
            return True
        if self._load_attempted:
            return False
        self._load_attempted = True

        try:
            import easyocr

            self._reader = easyocr.Reader(["vi", "en"], gpu=False, verbose=False)
            logger.info("Đã nạp EasyOCR")
            return True
        except ImportError:
            logger.warning(
                "Chưa cài `easyocr` — sẽ dùng heuristic parser. "
                "Cài bằng: pip install easyocr"
            )
            return False
        except Exception as exc:  # pragma: no cover - phụ thuộc môi trường
            logger.warning("Không khởi tạo được EasyOCR: %s", exc)
            return False

    def read(self, image) -> list[str]:
        if not self.available():
            return []
        try:
            results = self._reader.readtext(image, detail=1, paragraph=True)
        except Exception as exc:  # pragma: no cover
            logger.warning("EasyOCR predict lỗi: %s", exc)
            return []

        lines: list[str] = []
        for item in results:
            # paragraph=True -> (bbox, text); detail=1 -> tuple 4 phần tử.
            if len(item) >= 2:
                lines.append(str(item[1]))
        return split_into_text_lines("\n".join(lines))
