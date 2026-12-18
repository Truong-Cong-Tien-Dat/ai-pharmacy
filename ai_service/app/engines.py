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


def _normalize_document_for_yolo(image):
    """Chỉ tăng sáng dịu khi ảnh quá tối (< 105), giữ nguyên ảnh đủ sáng để tránh detect nhầm tiêu đề."""
    import cv2
    import numpy as np
    from PIL import Image

    arr = np.asarray(image)
    if arr.ndim != 3 or arr.shape[0] < 64 or arr.shape[1] < 64:
        return image

    gray = cv2.cvtColor(arr, cv2.COLOR_RGB2GRAY)
    if float(np.median(gray)) >= 105.0:
        return image

    lab = cv2.cvtColor(arr, cv2.COLOR_RGB2LAB)
    l_chan, a_chan, b_chan = cv2.split(lab)
    clahe = cv2.createCLAHE(clipLimit=1.3, tileGridSize=(8, 8))
    l_eq = clahe.apply(l_chan)
    merged = cv2.cvtColor(cv2.merge([l_eq, a_chan, b_chan]), cv2.COLOR_LAB2RGB)
    return Image.fromarray(merged)


def deskew_for_boxes(
    image, boxes: list[tuple[int, int, int, int]]
) -> tuple[object, list[tuple[int, int, int, int]]]:
    """Ước lượng góc nghiêng (±5°) riêng trên vùng các box YOLO, xoay ảnh và thu gọn viền nghiêng thừa."""
    import cv2
    import math
    import numpy as np
    from PIL import Image

    if not boxes or image.width < 120 or image.height < 120:
        return image, boxes

    arr = np.asarray(image)
    bx1 = max(0, min(b[0] for b in boxes))
    by1 = max(0, min(b[1] for b in boxes))
    bx2 = min(image.width, max(b[2] for b in boxes))
    by2 = min(image.height, max(b[3] for b in boxes))
    if bx2 - bx1 < 60 or by2 - by1 < 24:
        return image, boxes

    band = arr[by1:by2, bx1:bx2]
    gray = cv2.cvtColor(band, cv2.COLOR_RGB2GRAY) if band.ndim == 3 else band
    local_bg = cv2.morphologyEx(
        gray,
        cv2.MORPH_CLOSE,
        cv2.getStructuringElement(cv2.MORPH_RECT, (25, 13)),
    )
    ink = ((local_bg.astype(np.int16) - gray.astype(np.int16)) >= 18).astype(np.float32)

    bh, bw = ink.shape[:2]
    scale = min(1.0, 480.0 / float(max(bh, bw)))
    rw = max(48, int(round(bw * scale)))
    rh = max(24, int(round(bh * scale)))
    small = cv2.resize(ink, (rw, rh), interpolation=cv2.INTER_AREA)

    base_var = float(np.var(small.sum(axis=1)))
    if base_var <= 1e-6:
        return image, boxes

    best_angle = 0.0
    best_var = base_var
    center_s = (rw / 2.0, rh / 2.0)
    for step in range(-20, 21):
        angle = step * 0.25
        if angle == 0.0:
            continue
        mat = cv2.getRotationMatrix2D(center_s, angle, 1.0)
        rot = cv2.warpAffine(
            small,
            mat,
            (rw, rh),
            flags=cv2.INTER_LINEAR,
            borderMode=cv2.BORDER_CONSTANT,
            borderValue=0.0,
        )
        v = float(np.var(rot.sum(axis=1)))
        if v > best_var:
            best_var = v
            best_angle = angle

    if abs(best_angle) < 0.4 or best_var < base_var * 1.05:
        return image, boxes

    cx, cy = (bx1 + bx2) / 2.0, (by1 + by2) / 2.0
    mat_full = cv2.getRotationMatrix2D((cx, cy), best_angle, 1.0)
    rotated_arr = cv2.warpAffine(
        arr,
        mat_full,
        (image.width, image.height),
        flags=cv2.INTER_CUBIC,
        borderMode=cv2.BORDER_REPLICATE,
    )
    rot_img = Image.fromarray(rotated_arr)

    sin_a = abs(math.sin(math.radians(best_angle)))
    new_boxes: list[tuple[int, int, int, int]] = []
    for x1, y1, x2, y2 in boxes:
        box_w = max(1, x2 - x1)
        box_h = max(1, y2 - y1)
        pts = np.array(
            [[x1, y1, 1.0], [x2, y1, 1.0], [x1, y2, 1.0], [x2, y2, 1.0]],
            dtype=np.float32,
        )
        tpts = pts @ mat_full.T
        nx1 = max(0, int(round(float(tpts[:, 0].min()))))
        nx2 = min(rot_img.width, int(round(float(tpts[:, 0].max()))))

        # Tâm box giữ đúng vị trí dọc; nếu box quá cao do bao trọn dòng nghiêng (>=74px),
        # thu nhẹ phần góc nghiêng thừa để tránh chạm vào dòng trên/dưới.
        mid_pt = np.array([[ (x1 + x2) / 2.0, (y1 + y2) / 2.0, 1.0 ]], dtype=np.float32) @ mat_full.T
        my = float(mid_pt[0, 1])
        tilt_pad = min(10.0, 0.35 * box_w * sin_a) if box_h >= 74 else 0.0
        half_h = max(14.0, (box_h / 2.0) - tilt_pad)
        ny1 = max(0, int(round(my - half_h)))
        ny2 = min(rot_img.height, int(round(my + half_h)))
        if nx2 > nx1 and ny2 > ny1:
            new_boxes.append((nx1, ny1, nx2, ny2))

    new_boxes.sort(key=lambda b: ((b[1] + b[3]) / 2.0, b[0]))
    logger.info(
        "Đã xoay chỉnh vùng %d dòng thuốc %.2f độ (var %.1f -> %.1f)",
        len(new_boxes),
        best_angle,
        base_var,
        best_var,
    )
    return rot_img, new_boxes


def split_wide_ocr_span(span_img):
    """Tách đoạn ảnh đơn dòng quá dài (w/h > 14.5) tại khoảng trắng tự nhiên giữa từ để VietOCR không bị nén mất chữ."""
    import cv2
    import numpy as np

    w, h = span_img.size
    if w / max(1, h) <= 14.5 or w < 420:
        return [span_img]

    gray = np.asarray(span_img.convert("L"))
    local_bg = cv2.morphologyEx(
        gray,
        cv2.MORPH_CLOSE,
        cv2.getStructuringElement(cv2.MORPH_RECT, (25, 13)),
    )
    ink = (local_bg.astype(np.int16) - gray.astype(np.int16)) >= 18
    margin = min(3, h // 5)
    col_sum = (ink[margin : h - margin, :] if h > 10 else ink).sum(axis=0)

    lo, hi = int(w * 0.35), int(w * 0.72)
    best_mid: int | None = None
    best_len = 0
    cur_start: int | None = None
    for x in range(lo, hi):
        if col_sum[x] == 0:
            if cur_start is None:
                cur_start = x
        elif cur_start is not None:
            gap_len = x - cur_start
            if gap_len > best_len:
                best_len = gap_len
                best_mid = (cur_start + x) // 2
            cur_start = None
    if cur_start is not None and (hi - cur_start) > best_len:
        best_len = hi - cur_start
        best_mid = (cur_start + hi) // 2

    if best_mid is None or best_len < 2:
        return [span_img]

    left = span_img.crop((0, 0, min(w, best_mid + 2), h))
    right = span_img.crop((max(0, best_mid - 2), 0, w, h))
    return split_wide_ocr_span(left) + split_wide_ocr_span(right)


def _enhance_span_for_ocr(span_img):
    """Giữ nguyên sắc nét RGB tự nhiên của đoạn chữ (tránh khuếch đại nhiễu/bóng chữ khi quét VietOCR)."""
    return span_img


def _split_tall_cell_ranges(sub_ink, y1: int, y2: int, cw: int) -> list[tuple[int, int]]:
    """Tách đoạn ảnh quá cao (>= 30px) tại thung lũng mực giữa 2 đỉnh chữ để không gộp 2 dòng vào VietOCR."""
    import numpy as np

    span_h = y2 - y1
    if span_h < 30 or cw < 100:
        return [(y1, y2)]

    # Bỏ qua dải 36px ngoài cùng bên trái nếu có vòng tròn bút bi quanh STT (2), (3).
    body_start = min(36, max(0, cw // 8)) if cw >= 140 else 0
    slice_ink = sub_ink[y1:y2, body_start:]
    row_proj = slice_ink.sum(axis=1).astype(np.int32)
    max_proj = int(row_proj.max()) if len(row_proj) else 0
    if max_proj < 6:
        return [(y1, y2)]

    lo = max(10, int(span_h * 0.22))
    hi = min(span_h - 10, int(span_h * 0.80))
    if hi <= lo:
        return [(y1, y2)]

    # Chỉ xét các điểm chia mà CẢ phía trên lẫn phía dưới đều có đỉnh dòng chữ thực sự
    # (tránh chọn nhầm vùng trống cuối ảnh do vòng tròn bút bi trên lề trái gây ra).
    min_peak_req = max(12, int(max_proj * 0.22))
    best_rel: int | None = None
    best_val: int | None = None
    best_min_peak = 0
    for rel in range(lo, hi):
        up = int(row_proj[:rel].max())
        down = int(row_proj[rel + 1 :].max())
        if up < min_peak_req or down < min_peak_req:
            continue
        val = int(row_proj[rel])
        if best_val is None or val < best_val:
            best_val = val
            best_rel = rel
            best_min_peak = min(up, down)

    if (
        best_rel is not None
        and best_val is not None
        and best_val <= max(4, int(best_min_peak * 0.16))
    ):
        split_y = y1 + best_rel
        left_parts = _split_tall_cell_ranges(sub_ink, y1, split_y, cw)
        right_parts = _split_tall_cell_ranges(sub_ink, split_y + 1, y2, cw)
        return left_parts + right_parts

    return [(y1, y2)]


def segment_row_lines(image) -> list[list]:
    """Tách vùng `medicine_row` thành từng dòng visual, mỗi dòng gồm các ô/cụm chữ từ trái sang phải.

    Dùng nền cục bộ (morphological closing) để chịu được bóng đổ góc/giấy màu,
    X-split cột trước rồi Y-split dòng (kể cả tách các đoạn quá cao >= 30px) theo thứ tự đọc.
    """
    import cv2
    import numpy as np

    gray = np.asarray(image.convert("L"))
    h, w = gray.shape
    if h < 12 or w < 12:
        return [[_enhance_span_for_ocr(image)]]

    # Ước lượng nền giấy cục bộ: nét chữ tối bị closing lấp sạch nên nền bóng tối vẫn tách rõ chữ.
    local_bg = cv2.morphologyEx(
        gray,
        cv2.MORPH_CLOSE,
        cv2.getStructuringElement(cv2.MORPH_RECT, (29, 15)),
    )
    ink = (local_bg.astype(np.int16) - gray.astype(np.int16)) >= 18

    # Ngưỡng col_sum >= 2; bỏ qua các cột đường kẻ dọc liền mạch > 85% chiều cao.
    col_sum = ink.sum(axis=0)
    col_active = (col_sum >= 2) & (col_sum < max(12, int(h * 0.85)))
    col_gap = max(16, min(26, h // 2))

    x_ranges: list[tuple[int, int]] = []
    start_x: int | None = None
    last_x: int | None = None
    for x, active in enumerate(col_active):
        if active:
            if start_x is None:
                start_x = x
            last_x = x
        elif start_x is not None and last_x is not None and (x - last_x) >= col_gap:
            if last_x + 1 - start_x >= 4:
                x_ranges.append((max(0, start_x - 4), min(w, last_x + 5)))
            start_x = None
            last_x = None
    if start_x is not None and last_x is not None and (last_x + 1 - start_x >= 4):
        x_ranges.append((max(0, start_x - 4), min(w, last_x + 5)))

    if not x_ranges:
        return [[_enhance_span_for_ocr(image)]]

    cells: list[tuple[int, int, int, int, object]] = []
    for x1, x2 in x_ranges:
        cw = x2 - x1
        sub_ink = ink[:, x1:x2]
        row_sum = sub_ink.sum(axis=1)
        # Giữ nguyên các dòng chữ in đậm ngang cột; chỉ loại đường kẻ bảng mảnh (<=3px) phủ >= 92% cột.
        row_active = row_sum >= 2
        thick_rule = row_sum >= max(16, int(cw * 0.92))
        yr = 0
        while yr < h:
            if thick_rule[yr]:
                ye = yr
                while ye < h and thick_rule[ye]:
                    ye += 1
                if (ye - yr) <= 3:
                    row_active[yr:ye] = False
                yr = ye
            else:
                yr += 1
        y_start: int | None = None
        for y, active in enumerate(row_active):
            if active and y_start is None:
                y_start = y
            if y_start is not None and (not active or y == h - 1):
                y_end = y if not active else y + 1
                span_h = y_end - y_start
                # Bỏ qua dải kẻ ngang mỏng bị lẫn ở rìa trên/dưới crop.
                if span_h >= 11 or (span_h >= 8 and cw < 120):
                    for sy1, sy2 in _split_tall_cell_ranges(sub_ink, y_start, y_end, cw):
                        if (sy2 - sy1) < 8:
                            continue
                        cy1 = max(0, sy1 - 4)
                        cy2 = min(h, sy2 + 4)
                        raw_crop = image.crop((x1, cy1, x2, cy2))
                        cells.append((cy1, cy2, x1, x2, _enhance_span_for_ocr(raw_crop)))
                y_start = None

    if not cells:
        return [[_enhance_span_for_ocr(image)]]

    cells.sort(key=lambda c: ((c[0] + c[1]) / 2.0, c[2]))
    grouped: list[list[tuple[int, int, int, int, object]]] = []
    for cell in cells:
        cy = (cell[0] + cell[1]) / 2.0
        placed = False
        for grp in grouped:
            grp_cy = sum((c[0] + c[1]) / 2.0 for c in grp) / len(grp)
            if abs(cy - grp_cy) <= 13.0:
                grp.append(cell)
                placed = True
                break
        if not placed:
            grouped.append([cell])

    for grp in grouped:
        grp.sort(key=lambda c: c[2])

    return [[c[4] for c in grp] for grp in grouped]


def segment_text_lines(image) -> list:
    """Tách crop thành danh sách đoạn ảnh theo thứ tự đọc từ trên xuống, trái sang phải."""
    return [span for line_spans in segment_row_lines(image) for span in line_spans]


# ---------------------------------------------------------------------------
# Stage 1: YOLOv8 — detect dòng thuốc
# ---------------------------------------------------------------------------


def auto_crop_document(image):
    """Tự động cắt gọn vùng tờ đơn thuốc khi ảnh chụp có nền tối/hoa văn bao quanh rộng.

    Chỉ kích hoạt khi viền ảnh có nền ngoài tờ giấy rõ rệt và vùng đơn thuốc chiếm
    < 80% diện tích ảnh gốc, để không ảnh hưởng các ảnh scan tràn viền như `dataset_v1`.
    Trả về `(cropped_or_original, (offset_x, offset_y), did_crop)`.
    """
    import cv2
    import numpy as np

    arr = np.asarray(image)
    h, w = arr.shape[:2]
    if h < 120 or w < 120:
        return image, (0, 0), False

    gray = cv2.cvtColor(arr, cv2.COLOR_RGB2GRAY)
    chroma = arr.max(axis=2).astype(np.int16) - arr.min(axis=2).astype(np.int16)
    paper_like = (gray >= 130) & (chroma <= 40)

    bh_px = max(8, int(0.05 * h))
    bw_px = max(8, int(0.05 * w))
    top_paper = float(paper_like[:bh_px, :].mean())
    bot_paper = float(paper_like[h - bh_px :, :].mean())
    left_paper = float(paper_like[:, :bw_px].mean())
    right_paper = float(paper_like[:, w - bw_px :].mean())
    overall_paper = float(paper_like.mean())

    # Bỏ qua ảnh scan hoặc ảnh chụp đã tràn khung giấy sẵn.
    if overall_paper >= 0.82 or min(top_paper, bot_paper, left_paper, right_paper) >= 0.72:
        return image, (0, 0), False

    # Dùng nét chữ in tương phản ngang để tách vùng tờ đơn khỏi nền hoa văn sáng/tối.
    bh = cv2.morphologyEx(
        gray,
        cv2.MORPH_BLACKHAT,
        cv2.getStructuringElement(cv2.MORPH_RECT, (15, 5)),
    )
    sobelx = np.abs(cv2.Sobel(gray, cv2.CV_32F, 1, 0, ksize=3))
    text_px = ((bh >= 36) & (sobelx >= 45)).astype(np.uint8) * 255
    word_mask = cv2.morphologyEx(
        text_px,
        cv2.MORPH_CLOSE,
        cv2.getStructuringElement(cv2.MORPH_RECT, (17, 3)),
    )
    word_mask = cv2.morphologyEx(
        word_mask,
        cv2.MORPH_OPEN,
        cv2.getStructuringElement(cv2.MORPH_RECT, (9, 3)),
    )

    row_counts = (word_mask > 0).sum(axis=1)
    win = max(15, int(h * 0.025))
    row_smooth = np.convolve(
        row_counts.astype(np.float32),
        np.ones(win, dtype=np.float32) / win,
        mode="same",
    )
    ys = np.where(row_smooth >= max(24.0, w * 0.035))[0]
    if len(ys) == 0:
        return image, (0, 0), False

    gap_tol = max(12, int(0.045 * h))
    segs: list[tuple[int, int]] = []
    start_y = end_y = int(ys[0])
    for y in ys[1:]:
        yi = int(y)
        if yi - end_y <= gap_tol:
            end_y = yi
        else:
            segs.append((start_y, end_y))
            start_y = end_y = yi
    segs.append((start_y, end_y))
    y1, y2 = max(segs, key=lambda seg: row_counts[seg[0] : seg[1] + 1].sum())

    col_counts = (word_mask[y1 : y2 + 1, :] > 0).sum(axis=0)
    col_w = max(11, int(w * 0.02))
    col_smooth = np.convolve(
        col_counts.astype(np.float32),
        np.ones(col_w, dtype=np.float32) / col_w,
        mode="same",
    )
    xs = np.where(col_smooth >= max(4.0, (y2 - y1) * 0.01))[0]
    if len(xs) == 0:
        return image, (0, 0), False
    x1, x2 = int(xs[0]), int(xs[-1])

    pad_x = max(16, int(0.03 * w))
    pad_y = max(20, int(0.035 * h))
    cx1, cy1 = max(0, x1 - pad_x), max(0, y1 - pad_y)
    cx2, cy2 = min(w, x2 + pad_x), min(h, y2 + pad_y)
    area_ratio = ((cx2 - cx1) * (cy2 - cy1)) / float(w * h)
    if area_ratio >= 0.80 or area_ratio < 0.12:
        return image, (0, 0), False

    return image.crop((cx1, cy1, cx2, cy2)), (cx1, cy1), True


def _expand_paper_margin(doc_image):
    """Đệm lề trung tính đồng màu giấy cho ảnh vừa auto-crop để khớp tỷ lệ YOLO đã train."""
    import numpy as np
    from PIL import ImageOps

    arr = np.asarray(doc_image)
    bright = arr[arr.mean(axis=2) >= 150]
    fill = (
        tuple(int(v) for v in np.median(bright, axis=0))
        if len(bright)
        else (225, 225, 225)
    )
    pad_lr = max(48, int(round(doc_image.width * 0.16)))
    pad_t = max(20, int(round(doc_image.height * 0.055)))
    pad_b = max(40, int(round(doc_image.height * 0.13)))
    padded = ImageOps.expand(
        doc_image,
        border=(pad_lr, pad_t, pad_lr, pad_b),
        fill=fill,
    )
    return padded, pad_lr, pad_t


def _resolve_model_path(raw_path: str) -> str:
    """Cho phép nạp đường dẫn tương đối kể cả khi chạy từ thư mục cha của ai_service."""
    import os
    from pathlib import Path

    if os.path.exists(raw_path):
        return raw_path
    candidate = Path(__file__).resolve().parent.parent / raw_path
    return str(candidate) if candidate.exists() else raw_path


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

            resolved = _resolve_model_path(self._model_path)
            if not os.path.exists(resolved):
                logger.warning(
                    "Không tìm thấy model YOLO tại %s — bỏ qua stage detect",
                    self._model_path,
                )
                return False

            self._model = YOLO(resolved)
            logger.info("Đã nạp model YOLO: %s", resolved)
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
        """Trả về danh sách bbox (x1, y1, x2, y2) của các dòng thuốc theo toạ độ ảnh gốc."""
        if not self.available():
            return []

        doc_image, (off_x, off_y), did_crop = auto_crop_document(image)
        if did_crop:
            infer_image, pad_lr, pad_t = _expand_paper_margin(doc_image)
            bound_x1, bound_y1 = off_x, off_y
            bound_x2, bound_y2 = off_x + doc_image.width, off_y + doc_image.height
        else:
            infer_image, pad_lr, pad_t = image, 0, 0
            bound_x1, bound_y1 = 0, 0
            bound_x2, bound_y2 = image.size

        try:
            infer_for_yolo = _normalize_document_for_yolo(infer_image)
            results = self._model.predict(
                infer_for_yolo,
                conf=settings.yolo_confidence,
                iou=settings.yolo_iou,
                verbose=False,
            )
        except Exception as exc:  # pragma: no cover
            logger.warning("YOLO predict lỗi: %s", exc)
            return []

        raw_boxes: list[tuple[float, int, int, int, int]] = []
        for result in results:
            for box in getattr(result, "boxes", []) or []:
                try:
                    rx1, ry1, rx2, ry2 = (int(round(v)) for v in box.xyxy[0].tolist())
                    conf = float(box.conf[0]) if getattr(box, "conf", None) is not None else 1.0
                except Exception:  # pragma: no cover
                    continue

                ox1 = rx1 - pad_lr + off_x
                oy1 = ry1 - pad_t + off_y
                ox2 = rx2 - pad_lr + off_x
                oy2 = ry2 - pad_t + off_y

                x1 = max(bound_x1, min(bound_x2, ox1))
                y1 = max(bound_y1, min(bound_y2, oy1))
                x2 = max(bound_x1, min(bound_x2, ox2))
                y2 = max(bound_y1, min(bound_y2, oy2))

                # Bỏ vùng quá thấp hoặc rỗng — nhiều khả năng là gạch kẻ/nét giấy.
                if x2 <= x1 or (y2 - y1) < settings.min_crop_height:
                    continue

                raw_boxes.append((conf, x1, y1, x2, y2))

        # Loại bỏ các box con nằm lọt bên trong box lớn hơn hoặc trùng cùng 1 hàng có confidence cao hơn.
        raw_boxes.sort(key=lambda item: item[0], reverse=True)
        kept: list[tuple[int, int, int, int]] = []
        for _conf, x1, y1, x2, y2 in raw_boxes:
            area_curr = max(1, (x2 - x1) * (y2 - y1))
            w_curr = max(1, x2 - x1)
            h_curr = max(1, y2 - y1)
            contained = False
            for kx1, ky1, kx2, ky2 in kept:
                ix1 = max(x1, kx1)
                iy1 = max(y1, ky1)
                ix2 = min(x2, kx2)
                iy2 = min(y2, ky2)
                if ix2 > ix1 and iy2 > iy1:
                    inter = (ix2 - ix1) * (iy2 - iy1)
                    area_kept = max(1, (kx2 - kx1) * (ky2 - ky1))
                    w_overlap = (ix2 - ix1) / min(w_curr, max(1, kx2 - kx1))
                    h_overlap = (iy2 - iy1) / min(h_curr, max(1, ky2 - ky1))
                    if inter / min(area_curr, area_kept) >= 0.65 or (
                        h_overlap >= 0.72 and w_overlap >= 0.70
                    ):
                        contained = True
                        break
            if not contained:
                kept.append((x1, y1, x2, y2))

        # Sắp xếp theo vị trí tâm dọc: dòng trên trước, cùng hàng thì trái trước.
        kept.sort(key=lambda b: ((b[1] + b[3]) / 2.0, b[0]))
        return kept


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
            from pathlib import Path

            from vietocr.tool.config import Cfg
            from vietocr.tool.predictor import Predictor

            resolved_dir = Path(_resolve_model_path(self._model_path))
            config_path = resolved_dir / "config.yml"
            weight_path = resolved_dir / "weights.pth"
            if not config_path.is_file() or not weight_path.is_file():
                logger.warning(
                    "Thiếu file model VietOCR tại %s — bỏ qua VietOCR",
                    resolved_dir,
                )
                return False

            cfg = Cfg.load_config_from_file(str(config_path))
            cfg["weights"] = str(weight_path.resolve())
            cfg["device"] = "cpu"
            if isinstance(cfg.get("cnn"), dict):
                cfg["cnn"]["pretrained"] = False
            if isinstance(cfg.get("dataset"), dict):
                cfg["dataset"]["image_max_width"] = max(
                    1024, int(cfg["dataset"].get("image_max_width", 512))
                )

            self._predictor = Predictor(cfg)
            logger.info("Đã nạp VietOCR từ %s", resolved_dir)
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
            text = self._predictor.predict(image)
        except Exception as exc:  # pragma: no cover
            logger.warning("VietOCR predict lỗi: %s", exc)
            return []
        return split_into_text_lines(str(text or ""))

    def read_batch(self, images: list) -> list[str]:
        """Đọc hàng loạt ảnh crop bằng nhóm tỷ lệ gần nhau để tránh padding đen gây ảo giác."""
        if not images or not self.available():
            return [""] * len(images)

        def _aspect_w(item: tuple[int, object]) -> int:
            w, h = item[1].size
            return round((w * 32.0) / max(1, h))

        indexed = sorted(enumerate(images), key=_aspect_w)
        out = [""] * len(images)
        i = 0
        while i < len(indexed):
            base_w = _aspect_w(indexed[i])
            bucket: list[tuple[int, object]] = []
            while (
                i < len(indexed)
                and _aspect_w(indexed[i]) <= max(base_w * 1.25, base_w + 32)
                and len(bucket) < 8
            ):
                bucket.append(indexed[i])
                i += 1
            batch_imgs = [b[1] for b in bucket]
            try:
                preds = self._predictor.predict_batch(batch_imgs)
                for (orig_idx, _), txt in zip(bucket, preds):
                    out[orig_idx] = str(txt or "").strip()
            except Exception:
                for orig_idx, img in bucket:
                    out[orig_idx] = " ".join(self.read(img)).strip()
        return out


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
