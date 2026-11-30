"""Cấu hình AI Service, đọc từ biến môi trường."""

import os
from dataclasses import dataclass, field


def _env_int(key: str, default: int) -> int:
    try:
        return int(os.getenv(key, str(default)))
    except ValueError:
        return default


def _env_bool(key: str, default: bool) -> bool:
    raw = os.getenv(key)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


@dataclass
class Settings:
    # Đường dẫn model. Nếu file không tồn tại thì tự dùng đường fallback.
    yolo_model_path: str = os.getenv(
        "YOLO_MODEL_PATH", "models/yolov8n_medicine.pt"
    )
    vietocr_model_path: str = os.getenv(
        "VIETOCR_MODEL_PATH", "models/vietocr"
    )

    # Bật YOLO. Tắt nếu chưa có model để chạy nhanh.
    enable_yolo: bool = _env_bool("ENABLE_YOLO", True)

    # Ngưỡng confidence để giữ vùng detect của YOLO.
    yolo_confidence: float = float(os.getenv("YOLO_CONFIDENCE", "0.25"))
    yolo_iou: float = float(os.getenv("YOLO_IOU", "0.45"))

    # Giới hạn ảnh đầu vào.
    max_image_bytes: int = _env_int("MAX_IMAGE_MB", 8) * 1024 * 1024
    max_image_dimension: int = _env_int("MAX_IMAGE_DIMENSION", 2400)

    # Số ảnh crop nhỏ nhất để coi là dòng thuốc hợp lệ.
    min_crop_height: int = _env_int("MIN_CROP_HEIGHT", 12)

    # Số tác vụ quét ảnh chạy đồng thời. Mỗi tác vụ giữ model trong RAM nên
    # không nên để cao; phần đông phải xếp hàng.
    max_concurrent_scans: int = _env_int("MAX_CONCURRENT_SCANS", 2)

    # Trần thời gian cho một lần quét, tính cả lúc chờ chỗ.
    scan_timeout_seconds: float = float(
        os.getenv("SCAN_TIMEOUT_SECONDS", "30")
    )

    # Cho phép debug log chi tiết.
    debug: bool = _env_bool("AI_DEBUG", False)

    # Engine sẽ dùng nếu mọi model đều không khả dụng.
    fallback_engine: str = "heuristic"


settings = Settings()
