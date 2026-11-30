"""FastAPI app — AI Microservice (mục 34, 35, 52).

Endpoint chính:
    POST /ai/prescription/scan   multipart/form-data, field `image`
                                -> {"medicines": [{"name", "quantity"}]}

AI service nằm SAU core backend: chỉ backend được gọi vào đây, frontend
không gọi trực tiếp (mục 52).
"""

from __future__ import annotations

import asyncio
import logging
import threading
import time

from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from . import __version__
from .config import settings
from .engines import EngineResult
from .pipeline import get_pipeline, to_response

logging.basicConfig(
    level=logging.DEBUG if settings.debug else logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)
logger = logging.getLogger("ai_service")

# Số tác vụ quét đơn thuốc được chạy đồng thời.
#
# Mỗi lần quét giữ một model OCR trong bộ nhớ, nên chạy không giới hạn sẽ khiến
# service bị OOM hoặc trả lời chậm dần.
#
# Dùng `threading.BoundedSemaphore` chứ không phải `asyncio.Semaphore`: việc
# nặng đã chạy trong thread, nên khoá ở tầng thread vừa đúng chỗ vừa không bị
# gắn vào event loop. Semaphore của asyncio gắn với loop đầu tiên dùng nó và
# sẽ ném "bound to a different event loop" nếu app chạy lại ở loop khác (hay
# gặp trong test và khi worker khởi động lại).
_scan_slots = threading.BoundedSemaphore(settings.max_concurrent_scans)

# Số tác vụ đang chạy, để log cảnh báo khi phải xếp hàng.
#
# `threading.BoundedSemaphore` không có `locked()` như bản asyncio, nên theo dõi
# riêng thay vì dò trạng thái khoá.
_scan_active = 0
_scan_state_lock = threading.Lock()

app = FastAPI(
    title="AI Pharmacy - Prescription Recognition Service",
    description=(
        "Đọc nội dung đơn thuốc từ ảnh và trả về danh sách tên thuốc + số lượng. "
        "AI không tự quyết định thuốc bán, không tự tạo đơn — "
        "việc đó thuộc về Core Backend và người dùng."
    ),
    version=__version__,
)

# Chỉ cho phép backend (và Flutter Web khi chạy dev) gọi vào.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # MVP: AI service chỉ nội bộ, không expose ra ngoài
    allow_credentials=False,
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)


class MedicineDetection(BaseModel):
    """Một thuốc AI đọc được. Đây là dữ liệu THÔ (mục 41)."""

    row_id: str | None = None
    name: str | None = Field(None, description="Tên thuốc đọc được từ đơn")
    strength: str | None = None
    quantity: int | None = Field(None, description="Số lượng cấp, null nếu chưa rõ")
    unit: str | None = None
    dosage_form: str | None = None
    raw_text: str | None = Field(None, description="Dòng gốc OCR đọc được")
    bbox: list[int] | None = None
    detection_confidence: float | None = None
    ocr_confidence: float | None = None
    warnings: list[str] = []


class ScanResponse(BaseModel):
    """Hợp đồng JSON với Core Backend (mục 35)."""

    schema_version: str = '2.0'
    status: str = 'review_required'
    medicines: list[MedicineDetection]
    raw_text: str | None = None
    engine: dict = Field(..., description="Detector/OCR/mode thực sự đã chạy")
    processing_ms: int | None = None
    warnings: list[str] | None = None


@app.get("/health", summary="Kiểm tra tình trạng AI service")
async def health() -> dict:
    """Health check cho backend gọi trước khi upload ảnh."""
    pipeline = get_pipeline()
    ocr_engines = pipeline.ocr_engines_status()
    yolo_ready = pipeline.detector_available

    # Dịch vụ vẫn "up" ngay cả khi thiếu model: pipeline có đường fallback
    # và backend cần biết service còn sống để hiển thị lỗi phù hợp.
    #
    # Vì vậy cần hai trường tách bạch, không gộp làm một:
    # - `status`         : service có sống không (dùng cho /health của backend)
    # - `ocr_ready`      : có đọc được chữ trong ảnh không (dùng cho chức năng
    #                      quét đơn). Khi False, app phải nói rõ là do thiếu OCR
    #                      chứ không nói chung chung "AI không sẵn sàng".
    ocr_ready = any(ocr_engines.values())
    return {
        "status": "up",
        "service": "ai-pharmacy-ai-service",
        "version": __version__,
        "yolo_available": yolo_ready,
        "ocr_engines": ocr_engines,
        "ocr_ready": ocr_ready,
        "detector_ready": yolo_ready,
        "pipeline_ready": ocr_ready,
        "mode": "model" if yolo_ready and ocr_engines.get('vietocr') else
                ("fallback" if ocr_ready else "unavailable"),
    }


@app.get("/v1/models", summary="Khai báo model theo chuẩn OpenAI")
async def list_models() -> dict:
    """Liệt kê các stage mà service này thật sự cung cấp.

    Endpoint này theo khuôn dạng OpenAI `/v1/models` vì nhiều công cụ (SDK
    OpenAI, LangChain, trợ lý AI trong IDE) dò endpoint này để biết service có
    dùng được không. Thiếu nó thì chúng dò liên tục và ghi vào log 404.

    Danh sách được dựng từ trạng thái thật của pipeline, nên không hứa hào
    nhiều hơn khả năng: thiếu engine OCR thì endpoint này cũng nói rõ là thiếu.
    """
    pipeline = get_pipeline()
    ocr_engines = pipeline.ocr_engines_status()
    yolo_ready = pipeline.detector_available
    now_ms = int(time.time() * 1000)

    models = [
        {
            "id": "prescription-scan",
            "object": "model",
            "created": now_ms,
            "owned_by": "ai-pharmacy",
            # Thông tin riêng: endpoint chuẩn không có trường này, nhưng
            # backend và app dùng để phân biệt "service sống" với "OCR sẵn
            # sàng" — hai việc khác nhau.
            "capabilities": {
                "yolo_detector_available": yolo_ready,
                "ocr_engines": ocr_engines,
                "ocr_ready": any(ocr_engines.values()),
            },
        }
    ]

    return {"object": "list", "data": models}


@app.post(
    "/ai/prescription/scan",
    response_model=ScanResponse,
    summary="Nhận diện thuốc + số lượng từ ảnh đơn thuốc",
)
async def scan_prescription(image: UploadFile = File(...)) -> dict:
    """Nhận ảnh đơn thuốc, trả về danh sách thuốc AI đọc được.

    Body: multipart/form-data, field `image`.
    """
    if not image.filename:
        raise HTTPException(status_code=400, detail="Thiếu file ảnh")

    # Chỉ nhận ảnh (mục 52).
    content_type = image.content_type or ""
    if not content_type.startswith("image/"):
        raise HTTPException(
            status_code=415,
            detail=f"Chỉ chấp nhận file ảnh, nhận được: {content_type or 'unknown'}",
        )

    image_bytes = await image.read()
    if not image_bytes:
        raise HTTPException(status_code=400, detail="File ảnh rỗng")

    if len(image_bytes) > settings.max_image_bytes:
        limit_mb = settings.max_image_bytes // (1024 * 1024)
        raise HTTPException(
            status_code=413,
            detail=f"Ảnh vượt quá giới hạn {limit_mb} MB",
        )

    # Decode before entering the model pipeline: MIME headers alone are not
    # evidence that the upload is a supported, safe image.
    try:
        import io
        from PIL import Image, UnidentifiedImageError

        Image.MAX_IMAGE_PIXELS = 20_000_000
        with Image.open(io.BytesIO(image_bytes)) as probe:
            if probe.format not in {'JPEG', 'PNG', 'WEBP', 'BMP'}:
                raise ValueError('unsupported image format')
            width, height = probe.size
            if width < 20 or height < 20 or width * height > 20_000_000:
                raise ValueError('invalid image dimensions')
            probe.verify()
    except (ValueError, UnidentifiedImageError, OSError, Image.DecompressionBombError):
        raise HTTPException(status_code=422, detail='Ảnh không hợp lệ hoặc quá lớn')

    pipeline = get_pipeline()

    try:
        # `scan` là CPU-bound (nạp ảnh, YOLO, OCR) và mất hàng giây. Chạy thẳng
        # trong coroutine sẽ giữ event loop, khiến /health không trả lời được
        # trong lúc đang quét — đúng cái lỗi "OCR chạy thì health treo".
        #
        # Đưa sang thread qua `run_in_threadpool` (anyio, mặc định cap 40 luồng)
        # là đủ cho mức tải của MVP; semaphore bên dưới còn giới hạn số việc
        # đồng thời ở mức thấp hơn để tránh tranh giàm bộ nhớ với model nặng.
        async def _scan() -> EngineResult:
            global _scan_active

            """Chờ chỗ trống rồi quét, trong một thread riêng.

            Việc chờ chỗ cũng nằm trong threadpool để không giữ event loop, và
            để `wait_for` bên ngoài có thể buông cả lúc chờ lẫn lúc quét.
            """
            with _scan_state_lock:
                _scan_active += 1
                queuing = _scan_active > settings.max_concurrent_scans
                active = _scan_active
            if queuing:
                logger.warning(
                    "Đã có %d tác vụ quét, vượt giới hạn %d — phải xếp hàng",
                    active,
                    settings.max_concurrent_scans,
                )

            await run_in_threadpool(_scan_slots.acquire)
            try:
                return await run_in_threadpool(pipeline.scan, image_bytes)
            finally:
                _scan_slots.release()
                with _scan_state_lock:
                    _scan_active -= 1

        # Timeout cho cả lúc chờ chỗ lẫn lúc quét. Không có giới hạn, một ảnh
        # khó có thể treo request vô thời hạn và giữ chỗ mãi mãi.
        try:
            result = await asyncio.wait_for(
                _scan(),
                timeout=settings.scan_timeout_seconds,
            )
        except asyncio.TimeoutError as exc:
            logger.warning(
                "Quét ảnh vượt quá %s giây, hủy",
                settings.scan_timeout_seconds,
            )
            raise HTTPException(
                status_code=504,
                detail=(
                    "Ảnh đơn thuốc quá phức tạp, xử lý quá "
                    f"{settings.scan_timeout_seconds:.0f} giây. "
                    "Vui lòng chụp rõ hơn hoặc thử ảnh khác."
                ),
            ) from exc
    except HTTPException:
        raise
    except Exception as exc:  # pragma: no cover - phụ thuộc model
        logger.exception("Lỗi khi xử lý ảnh đơn thuốc")
        raise HTTPException(
            status_code=500, detail="Lỗi xử lý ảnh đơn thuốc"
        ) from exc

    payload = to_response(result)

    # Không nhận diện được gì -> trả 200 kèm danh sách rỗng và cảnh báo.
    # Backend sẽ đổi trạng thái prescription thành FAILED và hiển thị
    # message thân thiện cho người dùng (mục 50).
    if not payload["medicines"]:
        logger.info("Không nhận diện được thuốc nào: %s", payload.get("warnings"))

    return payload
