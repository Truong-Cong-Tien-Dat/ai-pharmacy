# Phase 4 — Dataset Preparation & OCR Baseline Specification

**Mục tiêu Phase 4:** Chuẩn bị chuẩn nhãn, công cụ sinh dữ liệu tổng hợp (synthetic) và quy trình kiểm thử toàn vẹn cho pipeline nhận diện đơn thuốc in máy (`YOLOv8n` phát hiện dòng thuốc + `VietOCR` đọc chữ + `Parser` trích xuất có cấu trúc theo hợp đồng AI v2).

---

## 1. Cấu trúc thư mục Dataset (`ai_service/data/`)

Thư mục `ai_service/data/` đã được loại trừ khỏi Git trong `.gitignore` (dòng `ai_service/data/`) để không đẩy hàng nghìn ảnh nặng lên GitHub.

```text
ai_service/data/
├── prototype/                  # Tập prototype 150 ảnh (Phase 4.3)
│   ├── images/                 # Ảnh đơn thuốc (.jpg)
│   ├── labels/                 # Nhãn YOLOv8n (.txt), mỗi ảnh một file cùng tên
│   ├── visual_check/           # ~10 ảnh vẽ đè bbox + ground truth để audit trực quan
│   ├── ocr_annotations.json    # Nhãn OCR + Parser ground truth đầy đủ cho từng ảnh & từng row
│   ├── data.yaml               # Cấu hình dataset cho Ultralytics YOLOv8
│   └── validation_report.json  # Kết quả kiểm tra tự động (integrity, bbox, schema)
└── (Phase 4.4+ full dataset sau khi duyệt prototype: train/ val/ test/ ...)
```

---

## 2. Quy chuẩn nhãn YOLOv8n (Detection — Stage 1)

- **Số lượng class:** Đúng **1 class duy nhất**:
  - `0: medicine_row`
- **Định nghĩa `medicine_row`:**
  - Một bounding box (`[x1, y1, x2, y2]` ở tọa độ pixel, xuất ra file `.txt` theo chuẩn YOLO `0 cx cy w h` chuẩn hóa `[0.0, 1.0]`).
  - Bao trọn **toàn bộ một mục thuốc hoàn chỉnh** trên đơn thuốc in máy: STT (nếu cùng hàng), tên thuốc, hàm lượng, quy cách/đơn vị, số lượng cấp phát, và dòng hướng dẫn/cách dùng gắn với mục thuốc đó — **kể cả khi thông tin trải trên 1, 2 hay 3 dòng hoặc nhiều cột** (dạng bảng).
  - **Không** bao gồm:
    - Tiêu đề đơn thuốc, tên phòng khám/bệnh viện, tên bác sĩ, ngày kê, chẩn đoán, thông tin hành chính bệnh nhân.
    - Hàng tiêu đề bảng (`STT | Tên thuốc | ĐVT | Số lượng`).
    - Phần ghi chú/tái khám/chữ ký ở cuối đơn hoặc các mục thuốc khác (không gộp 2 mục thuốc vào 1 bbox).
- **Yêu cầu tọa độ sau biến đổi hình học (rotation / affine / crop):**
  - Mọi biến đổi tọa độ phải biến đổi trực tiếp đa giác 4 góc của vùng `medicine_row` gốc rồi lấy bounding box bao nhỏ nhất (axis-aligned tight bbox) được kẹp gọn trong `[0, width] × [0, height]`.
  - Bắt buộc `0 <= x1 < x2 <= width`, `0 <= y1 < y2 <= height`, không có giá trị NaN/Inf, không vượt biên `[0, 1]` trong file YOLO `.txt`.

---

## 3. Quy chuẩn nhãn OCR & Parser (Stage 2 + Post-processing)

Mỗi ảnh trong `ocr_annotations.json` chứa metadata ảnh và danh sách `rows` theo đúng thứ tự từ trên xuống dưới. Mỗi phần tử `medicine_row` có cấu trúc:

```json
{
  "row_id": "row_001",
  "bbox": [42, 210, 760, 274],
  "lines": [
    "1. Paracetamol Stella 500mg",
    "Cách dùng: Ngày uống 2 lần, mỗi lần 1 viên",
    "SL: 20 Viên"
  ],
  "raw_text": "1. Paracetamol Stella 500mg\nCách dùng: Ngày uống 2 lần, mỗi lần 1 viên\nSL: 20 Viên",
  "ground_truth": {
    "name": "Paracetamol Stella 500mg",
    "strength": "500mg",
    "quantity": 20,
    "unit": "Viên"
  },
  "text": "1. Paracetamol Stella 500mg SL: 20 Viên"
}
```

### Quy tắc bắt buộc đối với Ground Truth
1. **`lines`**: Mảng chuỗi từng dòng văn bản nằm trong `medicine_row`, xếp đúng thứ tự đọc **trên → dưới**, **trái → phải**. Không để rỗng.
2. **`raw_text`**: Nối từ `lines` theo `\n` (hoặc khoảng trắng tùy chuẩn 1 dòng), chứa toàn bộ chữ gốc thực tế xuất hiện trong `bbox` của `medicine_row`.
3. **`ground_truth.name`**: Tên thuốc gốc (tương ứng catalog/đơn, không bịa thêm tên khác).
4. **`ground_truth.strength`**: Hàm lượng ghi rõ trên đơn (ví dụ `"500mg"`, `"625mg"`, `"1000mg"`, `"50mcg"`). Nếu sản phẩm/đơn **không ghi hàm lượng** (ví dụ `"Gastrolyt-M"`, `"Nước mắt nhân tạo"`) → bắt buộc là **`null`**.
5. **`ground_truth.quantity`**: Số nguyên (`int`) là **số lượng cấp phát thực tế** trên đơn (ví dụ `20` trong `20 Viên`, `1` trong `1 Hộp`).
   - Nếu trên đơn thuốc không ghi hoặc bị che/khuyết cột số lượng → bắt buộc để **`null`**.
   - **Tuyệt đối không** lấy số từ liều dùng/cách dùng (như `"2 lần"`, `"mỗi lần 1 viên"`, `"500mg"`) hoặc tự nhân số ngày × số viên để suy đoán thành `quantity`.
6. **`ground_truth.unit`**: Đơn vị tính đi kèm số lượng cấp phát (ví dụ `"Viên"`, `"Hộp"`, `"Vỉ"`, `"Chai"`, `"Tuýp"`, `"Gói"`). Nếu không có đơn vị cấp phát (chỉ ghi `SL: 10` hoặc thiếu số lượng) → bắt buộc để **`null`**.

---

## 4. Tiêu chí kiểm tra tự động Prototype (Phase 4.3 Gate)

Mỗi lần sinh dataset prototype (150 ảnh) phải đạt 100% các kiểm tra tự động:
1. Đủ đúng 150 cặp `images/rx_XXXXX.jpg` ↔ `labels/rx_XXXXX.txt` và 150 bản ghi trong `ocr_annotations.json`.
2. Toàn bộ ảnh mở đọc & `Image.verify()` hợp lệ, đúng kích thước thực tế, 0 ảnh rỗng/hỏng.
3. Mọi nhãn YOLO có class id = `0`, 4 tọa độ số thực hữu hạn trong `(0, 1]`, khớp số dòng với `ocr_annotations.json`, không bị `w <= 0` hoặc `h <= 0`.
4. Mọi `bbox` pixel thỏa `0 <= x1 < x2 <= image_width`, `0 <= y1 < y2 <= image_height` và chiều cao tối thiểu đạt ngưỡng crop (`>= 12px`).
5. Mọi `ground_truth` có `name` và `raw_text` không rỗng, `lines` không rỗng, kiểu dữ liệu `strength`/`quantity`/`unit` đúng quy tắc `null` (không rỗng kiểu `""` hay `0`).
6. Xuất tối thiểu 10 ảnh vào `visual_check/` có vẽ đè khung `medicine_row` + in thông tin ground truth để rà soát bằng mắt.
