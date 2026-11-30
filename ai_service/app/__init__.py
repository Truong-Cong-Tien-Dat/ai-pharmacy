"""AI Prescription Recognition Service.

Kiến trúc 2-stage theo tài liệu (mục 39-41):

    Ảnh đơn thuốc
        ↓
    YOLOv8 (detect từng dòng thuốc — Hướng B, mục 40)
        ↓
    Crop từng dòng
        ↓
    VietOCR (đọc tên thuốc + số lượng)
        ↓
    Post-processing
        ↓
    JSON {"medicines": [{"name": ..., "quantity": ...}]}

Nguyên tắc bất di bất dịch (mục 10, 63):
    AI CHỈ ĐỌC nội dung đơn thuốc và trả về tên + số lượng.
    AI KHÔNG tự chọn thuốc bán, không tự xác nhận đơn, không tạo order,
    không quyết định thuốc tương đương hay tồn kho.

Những việc đó thuộc về Core Backend và người dùng.

Vì sao có fallback: YOLOv8 + VietOCR là model lớn, tải chậm và nặng.
Để luồng end-to-end chạy được ngay khi chưa có model, service sẽ tự
chuyển sang đường OCR thay thế (EasyOCR nếu có, hoặc heuristic regex)
và ghi rõ engine đã dùng trong response để backend/UI biết.
"""

__version__ = "1.0.0"
