# Báo Cáo Tích Hợp AI Full-Stack & Kiểm Thử End-to-End (Phase 6)

- **Ngày thực hiện:** 2026-12-10
- **Môi trường kiểm thử:** Flutter Web (`127.0.0.1:8765`) + Dart Frog Backend (`127.0.0.1:8081`) + FastAPI AI Service (`127.0.0.1:8000`, `OMP_NUM_THREADS=4`, `MKL_NUM_THREADS=4`)
- **Database kiểm thử:** `ai_pharmacy_test` (đã xác minh qua `scripts/assert_test_database.py` trước mọi thao tác ghi; database chính `ai_pharmacy` không bị chạm tới).

---

## 1. Xác minh Model thật & Hợp đồng AI v2 (`ai_service`)

1. **Weights đã nạp thực tế (không fallback ngầm):**
   - Detector: `ai_service/models/yolov8n_medicine.pt` (`yolov8n`, 1 class `medicine_row`).
   - OCR: `ai_service/models/vietocr/{config.yml, weights.pth}` (`vietocr 0.3.13` CPU `vgg_transformer`).
2. **Endpoint `GET /health` (`200 OK`):**
   ```json
   {
     "status": "up",
     "service": "ai-pharmacy-ai-service",
     "version": "1.0.0",
     "yolo_available": true,
     "ocr_engines": {"vietocr": true, "rapidocr": true, "easyocr": false},
     "ocr_ready": true,
     "detector_ready": true,
     "pipeline_ready": true,
     "mode": "model"
   }
   ```
3. **Edge cases `POST /ai/prescription/scan` (multipart field `image`, kiểm chứng qua FastAPI `TestClient(app)`):**
   - File rỗng (`b''`) → `400 Bad Request` (`{"detail": "File ảnh rỗng"}`).
   - Dữ liệu ảnh hỏng (`b'not-an-image'`) → `422 Unprocessable Entity` (`{"detail": "Ảnh không hợp lệ hoặc quá lớn"}`).
   - Ảnh trắng trơn `400x300` → `200 OK`, `medicines: []`, `warnings` cảnh báo không phát hiện được dòng thuốc.
   - Ảnh đơn thuốc thật từ `dataset_v1/test/` → `200 OK`, `schema_version: "2.0"`, `engine: {"detector": "yolov8n", "ocr": "vietocr", "mode": "model"}`, các dòng khuyết số lượng giữ nguyên `quantity: null` + `warnings: ["QUANTITY_UNCERTAIN"]`.
4. **Hồi quy AI Service:**
   - `/tmp/aipharmacy_phase3_venv/bin/python -m pytest tests -q -o addopts=''` → **`69 passed, 6 warnings in 46.90s`**.

---

## 2. Cấu hình dữ liệu kiểm thử V5.0 trên `ai_pharmacy_test`

Để kiểm thử trọn vẹn nghiệp vụ V5.0 với ảnh từ `dataset_v1/test/` trên `ai_pharmacy_test`, Admin (`admin@aipharmacy.vn`) đã cấu hình các thuốc seed tương ứng qua `PUT /api/v1/medicines/{id}`:

| ID | Tên thuốc | Phân loại (`sale_classification`) | `online_sale_allowed` | Giới hạn mua (Rolling Window) |
|----|-----------|-----------------------------------|-----------------------|-------------------------------|
| `18` | `Cetirizine 10mg` | `OTC` | `true` | Tối đa `2` Hộp / `30` ngày |
| `11` | `Canxi + Vitamin D` | `OTC` | `true` | Tối đa `3` Hộp / `30` ngày |
| `21` | `Nước mắt nhân tạo` | `OTC` | `true` | Không giới hạn |
| `6` | `Augmentin 625mg` | `RX` | `false` | Chặn bán trực tuyến |
| `20` | `Losartan 50mg` | `RX` | `false` | Chặn bán trực tuyến |
| `24` | `Salbutamol inhaler` | `RX` | `false` | Chặn bán trực tuyến |

---

## 3. Kết quả kiểm thử End-to-End Full-Stack (Playwright Chromium 1248, Desktop `1440×900`)

### 3.1. Luồng chính #1 — `test_00101.jpg` (`table_bordered`: OTC + RX + Khuyết số lượng → `DRAFT` → `MOCK` Pay)
- **Upload (`SCR-06`) & Scan HTTP E2E:** `5,355 ms` UI round-trip (`4,378 ms` HTTP trực tiếp tới `ai_service`, `processing_ms = 4,276 ms`) → lưu `RX00107` (`id=107`).
- **Kết quả nhận diện & đối chiếu (`SCR-08`):**
  - `Losartan 50mg` (`50mg`, `1 Hộp`) → khớp `id=20` (`PARTIAL_MATCH`), hiển thị `Rx · Không bán trực tuyến` và cảnh báo chặn mua online.
  - `Nước mắt nhân tạo` (`3 Chai`) → `NOT_FOUND` (khác đơn vị `Chai` vs `Chai 10ml`), hiển thị gợi ý `Nước mắt nhân tạo`.
  - `Cetirizine 10mg` (`10mg`, `quantity: null`) → khớp `id=18` (`PARTIAL_MATCH`), hiển thị `OTC · Đủ điều kiện bán trực tuyến`, cảnh báo `QUANTITY_UNCERTAIN` và ô nhập tay `Nhập SL`.
- **Xác nhận → `DRAFT` → `MOCK` Payment:**
  - Người dùng (`user@aipharmacy.vn`) bỏ `Losartan 50mg` và `Nước mắt nhân tạo`, nhập tay số lượng `1` cho `Cetirizine 10mg`, bấm `Xác nhận` → `Lưu vào đơn hàng của tôi` → tạo đơn `HD000227` (`Nháp`, `27.000đ`).
  - Mở `HD000227` → `Tiếp tục mua` → `Thanh toán 27.000đ` → xác nhận hộp thoại giả lập `MOCK` → trạng thái chuyển **`Đã thanh toán` (`PAID`)**, snackbar `Thanh toán thành công`.

### 3.2. Luồng #2 — `test_00019.jpg` (`camera_mode=True`, `multiline_split`: Kiểm tra ảnh chụp & Rolling Window Limit)
- **Scan HTTP E2E:** `9,422 ms` UI round-trip (`8,197–8,613 ms` HTTP trực tiếp) → lưu `RX00108` (`id=108`).
- **OCR + Parsing:** Nhận diện đủ 6 dòng (`Cefixim 200mg`, `Gaviscon [qty=null]`, `Coversyl 5mg`, `Augmentin 625mg [1 Hộp]`, `Canxi % Vitamin D`, `Cetirizine 10mg [10mg, 3 Hộp]`).
- **Kiểm tra Rolling Window Limit:** Sau khi bỏ 5 dòng đầu và giữ `Cetirizine 10mg` (`3 Hộp = 81.000đ`), bấm `Xác nhận` → `Mua ngay`. Backend từ chối đúng nghiệp vụ V5 và UI hiển thị thông báo **`Đã vượt giới hạn mua 2 Hộp trong 30 ngày`** (JSON details: `medicine_id=18, unit="Hộp", max_quantity=2, already_purchased=2, remaining_quantity=0, period_days=30`).

### 3.3. Luồng #3 — `test_00000.jpg` (`camera_mode=True`, `table_borderless`), Lịch sử (`SCR-10`) & Admin (`SCR-20`)
- **Scan #3 (`test_00000.jpg`):** `9,218 ms` UI round-trip (`6,875 ms` HTTP trực tiếp) → lưu `RX00109` (`id=109`), nhận diện 5 dòng thuốc.
- **Lịch sử đơn thuốc (`SCR-10`):** Hiển thị đầy đủ `RX00109`, `RX00108`, `RX00107` trên tài khoản khách hàng.
- **Admin Giám sát AI (`SCR-20`):** Đăng nhập `admin@aipharmacy.vn`, mở tab `Giám sát AI` → hiển thị thống kê (`50 Tổng lượt quét`, `2 Thất bại`) và các lượt quét mới từ model thật (`RX00109`, `RX00108`, `RX00107`) dưới mục `Lượt quét thành công`.

---

## 4. Ảnh minh họa E2E đã kiểm tra trực quan (`docs/screenshots/`)

1. `docs/screenshots/phase6-e2e-review-scan1-1440.png` — `SCR-08` sau khi quét `test_00101.jpg`: `Losartan 50mg` (`Rx · Không bán trực tuyến`) và banner cảnh báo thuốc khuyết số lượng.
2. `docs/screenshots/phase6-e2e-review-cetirizine-1440.png` — `SCR-08` hiển thị `Cetirizine 10mg` (`OTC · Đủ điều kiện bán trực tuyến`, `QUANTITY_UNCERTAIN`, ô `Nhập SL`).
3. `docs/screenshots/phase6-e2e-draft-order-1440.png` — `SCR-13` `Đơn hàng của tôi` hiển thị `Đơn HD000227 (Nháp)` tạo từ đơn AI `RX00107`.
4. `docs/screenshots/phase6-e2e-paid-order-1440.png` — `SCR-14` `Đơn hàng HD000227` chuyển sang `Đã thanh toán` sau thanh toán giả lập `MOCK`.
5. `docs/screenshots/phase6-e2e-review-scan2-1440.png` — `SCR-08` từ ảnh camera `test_00019.jpg` (`Cetirizine 10mg`, `3 Hộp`, `81.000đ`) trước khi kiểm tra giới hạn mua.
6. `docs/screenshots/phase6-e2e-history-1440.png` — `SCR-10` `Lịch sử quét đơn thuốc` ghi nhận `RX00109`, `RX00108`, `RX00107`.
7. `docs/screenshots/phase6-e2e-admin-ai-1440.png` — `SCR-20` `Giám sát AI` trên giao diện Quản trị.

---

## 5. Trạng thái máy chủ Demo (`ai_pharmacy_test`)

- **Flutter Web:** `http://127.0.0.1:8765` (`HTTP 200`)
- **Core Backend (Dart Frog):** `http://127.0.0.1:8081` (`MYSQL_DATABASE=ai_pharmacy_test`)
- **AI Service (FastAPI + YOLOv8n + VietOCR):** `http://127.0.0.1:8000`
- **Tài khoản demo trên `ai_pharmacy_test`:**
  - Khách hàng: `user@aipharmacy.vn` / `Password123` *(Lưu ý: tài khoản này đã đạt hạn mức test `2/2` Hộp `Cetirizine 10mg` trong 30 ngày để kiểm chứng rolling window; `Canxi + Vitamin D` vẫn còn `3/3` Hộp và `Nước mắt nhân tạo` không giới hạn).*
  - Quản trị: `admin@aipharmacy.vn` / `Password123`

## 6. Cập nhật Pipeline thực tế & Tái huấn luyện `dataset_v3_mixed` (2026-12-10)

### 6.1 Nâng cấp tiền xử lý, hậu xử lý & tái huấn luyện sạch từ đầu
- **Auto Document Crop & Segment (`ai_service/app/engines.py`):** bổ sung `auto_crop_document` với `_expand_paper_margin` để cắt gọn nền chăn/bàn khi chụp điện thoại, chuyển đổi tọa độ `YoloDetector.detect_rows` về lại không gian tờ đơn chuẩn, và cải thiện tách dòng dựa trên nền cục bộ (`segment_row_lines`, ngưỡng `local_bg - gray >= 22`).
- **Cấu hình detector (`ai_service/app/config.py`):** cập nhật `yolo_confidence = 0.15`, `yolo_iou = 0.45`.
- **Parser đơn bệnh viện (`ai_service/app/parsing.py`):** bổ sung chuẩn số lượng `x 10 ống` / `x 20 viên` / `x 10 gói` (`QUANTITY_X_NUMBER_UNIT`), chuẩn hóa đơn vị `Ống`, xử lý số thứ tự `1/`, `4/`, `5//` và loại bỏ mảnh hướng dẫn sử dụng sót đầu dòng trước dòng mục thuốc có đánh số.
- **Tái huấn luyện sạch `dataset_v3_mixed` (`model=yolov8n.pt` trên Colab GPU):** kết hợp `2.000` ảnh `dataset_v1/train` + `700` ảnh `hospital_rx` train (`2.700` train) và `300` ảnh `dataset_v1/val` + `100` ảnh `hospital_rx` val (`400` val), đảm bảo `zero_hash_leakage` (`test_hash_overlap=0`) so với tập `dataset_v1/test` (300 ảnh / 1.362 GT rows).
- **Trạng thái nạp model:** `ai_service/models/yolov8n_medicine.pt` (`6,499,882` bytes), `GET http://127.0.0.1:8000/health` trả về `200 OK` (`mode: "model"`, `yolo_available: true`, `vietocr: true`).
- **Kiểm thử hồi quy Python:** `74 passed, 6 warnings in 45.02s` (`pytest tests -q -o addopts=''`).

### 6.2 Đối chiếu Benchmark trên tập chuẩn `dataset_v1/test` (300 ảnh / 1.362 GT rows)

| Phiên bản weights | Precision (detect_rows) | Recall (detect_rows) | F1 (detect_rows) | YOLO.val Precision | YOLO.val Recall | mAP50 | mAP50-95 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Phase 5 gốc (`dataset_v1`) | 98.67% (`conf=0.15`) | 98.24% | 98.45% | 97.65% (`conf=0.25`) | 97.71% | 97.96% | 93.87% |
| Fine-tune `dataset_v2_hospital` (overfit) | 85.30% | 89.06% | 87.14% | — | — | 91.97% | 69.80% |
| **Train sạch `dataset_v3_mixed` (hiện tại)** | **98.75%** (`TP=1343, FP=17, FN=19`) | **98.60%** | **98.68%** | **98.86%** | **95.81%** | **99.51%** | **95.08%** |

- Tốc độ trung bình trên CPU local: `YOLO.val` đạt `1.3ms` preprocess, `84.4ms` inference, `0.8ms` postprocess/ảnh; `detect_rows` qua pipeline thực tế đạt `303.2 ms/ảnh`.

### 6.3 Kết quả HTTP `POST /ai/prescription/scan` trên 2 ảnh chụp thực tế

- **`ai_service/data/test.jpg` (`6.282 ms` HTTP, `processing_ms=6274`, `detector: yolov8n`, `ocr: vietocr`, bắt được `5/6` dòng):**
  - `row_001`: `1911. CZARTAN 50 (50MG` | hàm lượng `50MG` | số lượng `30 Viên` | bbox `[41, 692, 686, 753]`
  - `row_002`: `AMLODACZYDUS (5MG` | hàm lượng `5MG` | số lượng `30 Viên` | bbox `[45, 747, 687, 806]`
  - `row_003`: `BISOLOC 2.5 (2.5MG` | hàm lượng `2.5MG` | số lượng `15 Viên` | bbox `[48, 801, 683, 861]`
  - `row_004`: `CALCI D3 (400MG%2000` | hàm lượng `400MG` | số lượng `1 None` | bbox `[48, 850, 672, 913]`
  - `row_005`: `S-LIPISTAD STELLA 20 (ZOMG` | hàm lượng `None` | số lượng `30 Viên` | bbox `[48, 906, 681, 963]`
  - *Giới hạn còn lại:* bỏ sót dòng `6. FREECLO` ở mép dưới và OCR đọc nhầm ký tự đơn vị ở `row_004` (`(400MG%2000` -> `1 None`).

- **`ai_service/data/Test2.jpg` (`11.093 ms` HTTP, `processing_ms=11086`, `detector: yolov8n`, `ocr: vietocr`, bắt được `5/6` dòng — tăng từ `0/6` trước `v3_mixed`):**
  - `row_001`: `convong` | hàm lượng `None` | số lượng `30 Ống` | bbox `[45, 469, 706, 548]`
  - `row_002`: `Dexketoprofen Eu-dexfen 35mmonous` | hàm lượng `None` | số lượng `None` | bbox `[42, 519, 697, 605]`
  - `row_003`: `Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg` | hàm lượng `25mg` | số lượng `10 Gói` | bbox `[53, 584, 686, 651]`
  - `row_004`: `Yinyocein Letrofam 10 mắng ? chiếu) sau án` | hàm lượng `None` | số lượng `20 viên` | bbox `[51, 638, 690, 702]`
  - `row_005`: `G' Asytvilleucine Tanganil 500mg 500mly sau Ấn` | hàm lượng `500mg` | số lượng `20 viên` | bbox `[51, 691, 686, 751]`
  - *Giới hạn còn lại:* bỏ sót dòng `1/` sát đường kẻ ngang trên cùng và chữ in nhỏ/bóng tối góc ảnh vẫn gây nhiễu VietOCR ở một số dòng.
