# AI Pharmacy — Báo Cáo Tổng Kết Hoàn Thiện Hệ Thống (Phase 7 Final Summary)

**Ngày hoàn thiện:** 2026-12-12  
**Trạng thái:** Hệ thống đầy đủ (`Flutter Web + Dart Frog Backend + FastAPI AI Service + MySQL ai_pharmacy`) đã đồng bộ V5.0, có trọn bộ ảnh thật, mô tả chi tiết 24 sản phẩm và sẵn sàng demo/báo cáo khóa luận.

---

## 1. Kiến trúc hệ thống & Công nghệ đã triển khai

| Thành phần | Công nghệ | Địa chỉ chạy thực tế | Trạng thái xác minh |
|---|---|---|---|
| **Frontend** | Flutter 3.47.2 / Dart 3.13.2 (`API_BASE_URL=http://127.0.0.1:8081`) | `http://127.0.0.1:8765` | `flutter analyze` 0 issues · `flutter test` **31 PASS** · Web build PASS |
| **Core Backend** | Dart Frog 1.2.14 REST API (`backend/build/bin/server.dart`) | `http://127.0.0.1:8081` | `GET /health` `200 OK` (`mysql: ai_pharmacy`, `ai_service: up`) · `dart test` **42 passed, 1 skipped** |
| **Database chính** | MySQL `ai_pharmacy` (V5.0 đầy đủ sau migrations `002`, `003`, `004`) | `127.0.0.1:3306 / ai_pharmacy` | Schema khớp 100% chuẩn V5.0 (`0` diff), **24** sản phẩm có ảnh, mô tả & policy V5.0, **0** đơn/quét test tồn dư |
| **AI Service** | Python 3.12 (`ai_service/.venv`) · FastAPI + `YOLOv8n` + `VietOCR 0.3.13` | `http://127.0.0.1:8000` | `GET /health` `200 OK` (`mode: "model"`, `yolo_available: true`, `vietocr: true`) · `pytest` **74 passed, 5 warnings** |

---

## 2. Hoàn thiện Ảnh sản phẩm thật, Mô tả chi tiết & Chuẩn hóa Database `ai_pharmacy`

### 2.1 Bộ ảnh sản phẩm thuốc thật chuẩn hóa (`backend/assets/medicines/`)
- Tải và chuẩn hóa **23/24 ảnh chụp sản phẩm thuốc thật** (hộp thuốc, vỉ viên nén/nang, tuýp sủi, chai siro, dung dịch súc miệng, gói bù điện giải ORS, lọ nhỏ mắt, bình xịt mũi, bình xịt định liều MDI) từ Wikimedia Commons (`real_01_paracetamol_stella.jpg` … `real_24_salbutamol_inhaler.jpg`) thông qua script [fetch_real_medicine_images.py](file:///home/dat/Documents/TestDANC/flashflow/scripts/fetch_real_medicine_images.py); riêng `#13 Paracetamol Sirup 60ml` giữ ảnh minh họa vector [med_13_paracetamol_sirup.png](file:///home/dat/Documents/TestDANC/flashflow/backend/assets/medicines/med_13_paracetamol_sirup.png) làm dự phòng hợp lệ do chưa có ảnh chai siro Paracetamol mở đạt chuẩn.
- Mọi ảnh chụp thật được xoay đúng EXIF, giữ nguyên tỷ lệ gốc (không cắt góc hộp thuốc) và căn giữa trên khung vuông thống nhất **`600×600` px nền trắng `#FFFFFF`**, phục vụ qua endpoint công khai `GET /files/medicines/{name}` tại [name.dart](file:///home/dat/Documents/TestDANC/flashflow/backend/routes/files/medicines/%5Bname%5D.dart) (CORS enabled).
- Cập nhật [app_config.dart](file:///home/dat/Documents/TestDANC/flashflow/app/lib/core/config/app_config.dart) (`resolveImageUrl`), [models.dart](file:///home/dat/Documents/TestDANC/flashflow/app/lib/shared/models/models.dart) và nền thẻ `#FFFFFF` đồng bộ tại [common_widgets.dart](file:///home/dat/Documents/TestDANC/flashflow/app/lib/shared/widgets/common_widgets.dart).
- Kiểm chứng qua Playwright (`1440×900` & `1440×1280`): **20/20** ảnh ở trang 1 Danh mục (`SCR-04`) tải về **HTTP 200** qua CORS, **0** ảnh lỗi, **0** request thất bại; kiểm tra 3 màn hình Chi tiết sản phẩm (`Paracetamol Stella 500mg` OTC có giới hạn, `Augmentin 625mg` Rx, `Cetirizine 10mg` OTC) hiển thị đầy đủ ảnh và mô tả 4 mục không tràn khung hay cắt chữ:
  - [phase7-real-product-images-1440.png](file:///home/dat/Documents/TestDANC/flashflow/docs/screenshots/phase7-real-product-images-1440.png)
  - [phase7-product-detail-1440.png](file:///home/dat/Documents/TestDANC/flashflow/docs/screenshots/phase7-product-detail-1440.png)

### 2.2 Đồng bộ Schema V5.0, Mô tả chi tiết & Dữ liệu sạch trên `ai_pharmacy`
- Đã sao lưu `ai_pharmacy` trước migration tại `/tmp/ai_pharmacy_pre_v5_backup.sql` (`36.081` bytes), áp dụng tuần tự [002_phase2.sql](file:///home/dat/Documents/TestDANC/flashflow/db/migrations/002_phase2.sql), [003_v5_purchase_policy.sql](file:///home/dat/Documents/TestDANC/flashflow/db/migrations/003_v5_purchase_policy.sql), và [004_v5_catalog_policies_and_images.sql](file:///home/dat/Documents/TestDANC/flashflow/db/migrations/004_v5_catalog_policies_and_images.sql) (đồng thời cập nhật [seed.sql](file:///home/dat/Documents/TestDANC/flashflow/db/seed.sql)).
- **Làm giàu mô tả sản phẩm ([enrich_medicine_descriptions.py](file:///home/dat/Documents/TestDANC/flashflow/scripts/enrich_medicine_descriptions.py)) & Thống kê dữ liệu trên `ai_pharmacy`:**
  - **24/24** sản phẩm có mô tả tiếng Việt chuẩn hóa gồm 4 mục (`Công dụng chính`, `Cách dùng tham khảo`, `Lưu ý & Chống chỉ định`, `Bảo quản`, độ dài `519–683` ký tự), phân biệt rõ lời khuyên an toàn cho OTC và yêu cầu tuân thủ đơn bác sĩ đối với Rx; giao diện [medicine_detail_screen.dart](file:///home/dat/Documents/TestDANC/flashflow/app/lib/features/medicine/screens/medicine_detail_screen.dart#L356-L420) hiển thị qua thẻ `_DescriptionCard`.
  - **24/24** sản phẩm có `image_url` hợp lệ (`23` ảnh thật `/files/medicines/real_*.jpg` + `1` ảnh dự phòng `/files/medicines/med_13_paracetamol_sirup.png`) và tồn kho chuẩn (`Amoxicillin ABC 500mg` giữ tồn thấp `8` hộp để minh họa cảnh báo tồn kho).
  - **15 sản phẩm `OTC`** (`online_sale_allowed = 1`), trong đó **8** sản phẩm cấu hình rolling-window limit (VD: `Panadol Extra 500mg`: tối đa `2 Hộp / 7 ngày`; `Cetirizine 10mg`, `Paracetamol Stella 500mg`, `Loratadine 10mg`, ...: `2 Hộp / 30 ngày`; `Canxi + Vitamin D`: `3 Hộp / 30 ngày`) và **7** sản phẩm OTC không giới hạn (`Nước mắt nhân tạo`, `Vitamin C Stella 500mg`, ...).
  - **9 sản phẩm `RX`** (`online_sale_allowed = 0`: `Amoxicillin ABC/XYZ`, `Augmentin 625mg`, `Azithromycin 500mg`, `Amlodipine 5mg`, `Losartan 50mg`, `Xịt mũi Fluticasone`, `Omeprazole 20mg`, `Salbutamol inhaler`) bị khóa bán trực tuyến theo đúng nghiệp vụ V5.0.
  - Đã dọn sạch dữ liệu đơn hàng/quét test cũ (`orders = 0`, `prescriptions = 0`, `cart_items = 0`, xóa user `@example.test`, giữ nguyên `pharmacist@aipharmacy.vn` ở vai trò `PHARMACIST`). Tài khoản `user@aipharmacy.vn` còn nguyên hạn mức (`Cetirizine 10mg`: `2/2 Hộp`, `Canxi + Vitamin D`: `3/3 Hộp`, `Paracetamol Stella 500mg`: `2/2 Hộp`).
  - [print_database_name.dart](file:///home/dat/Documents/TestDANC/flashflow/backend/tool/print_database_name.dart) xác nhận mặc định trỏ vào **`ai_pharmacy`**.

---

## 3. Bảng tổng hợp số liệu thực nghiệm AI (Phase 4 → Phase 6 — Phục vụ Báo cáo Khóa luận)

Tất cả các phép đo chuẩn bên dưới đều chạy trên tập khóa kín **`dataset_v1/test`** (`300` ảnh độc lập, `1.362` GT `medicine_row`, `0` rò rỉ dữ liệu SHA-256 & pool thuốc so với `train`/`val`):

| Chỉ số đánh giá | Phase 4 Baseline *(No YOLO + RapidOCR)* | Phase 5 Pipeline v1 *(`YOLOv8n` v1 + `VietOCR` + Parser)* | Phase 6 Upgrade (`v3_mixed`) *(`dataset_v3_mixed` + Auto Crop + Hospital Parser)* |
|---|---:|---:|---:|
| **Detector `YOLO.val` (`mAP50` / `mAP50-95`)** | — | `97,96%` / `93,87%` | **`99,51%` / `95,08%`** |
| **Detector `YOLO.val` (`Precision` / `Recall`)** | — | `97,65%` / `97,71%` | **`98,86%` / `95,81%`** |
| **Pipeline `detect_rows` (`P` / `R` / `F1`)** | — | `98,67%` / `98,24%` / `98,45%` (`conf=0.15`) | **`98,75%` / `98,60%` / `98,68%`** (`TP=1343, FP=17, FN=19`) |
| **OCR (`CER` / `WER`) — 30 ảnh đầu đối xứng** | `42,38%` / `93,33%` | **`32,55%` / `41,81%`** *(toàn 300 ảnh: `25,16%` / `36,14%`)* | Dùng `VietOCR` + `segment_row_lines` cục bộ |
| **End-to-End Row (`Precision` / `Recall` / `F1`)** | `29,90%` / `100,00%` / `46,04%` | **`91,33%` / `90,46%` / `90,89%`** | — |
| **Trích xuất trường (`name` / `strength` / `qty` / `unit`)** | `35,02%` / `51,32%` / `46,62%` / `19,75%` | **`75,33%` / `84,95%` / `83,26%` / `83,11%`** | Bổ sung parser bệnh viện `x N ống/viên/gói` |
| **`full_row_exact` (đúng cả 4 trường)** | `6,31%` (`86/1.362`) | **`72,03%`** (`981/1.362`, **×11,4** baseline; `96,34%` trên ảnh sạch) | — |
| **Bảo vệ khuyết số lượng (`133` GT `qty=null`)** | `96,24%` (`128/133`) | `93,86%` trong `114` dòng matched (`107/114`) | Giữ nguyên quy tắc fail-closed `quantity = null` |
| **Kiểm thử ảnh chụp thực tế (`test.jpg`, `Test2.jpg`)** | — | `Test2.jpg`: `0/6` dòng *(bản overfit `v2`)* | `test.jpg`: **`5/6` dòng** (`6.282 ms`) · `Test2.jpg`: **`5/6` dòng** (`11.093 ms`) |

---

## 4. Kịch bản Demo 5 Phút (Trên Database chính `ai_pharmacy`)

- **URL ứng dụng:** `http://127.0.0.1:8765`
- **Core Backend API:** `http://127.0.0.1:8081` (`MYSQL_DATABASE=ai_pharmacy`)
- **AI Service:** `http://127.0.0.1:8000` (`mode: "model"`)
- **Tài khoản demo (mật khẩu chung `Password123`):**
  - Khách hàng: `user@aipharmacy.vn` *(hạn mức mua còn nguyên vẹn 100%)*
  - Quản trị: `admin@aipharmacy.vn`

### Các bước trình diễn đề xuất (5 phút):
1. **Phút 1 — Danh mục thuốc thật & Chi tiết V5.0 (`SCR-03`, `SCR-04`, `SCR-05`):**
   - Đăng nhập `user@aipharmacy.vn`, mở `Danh mục thuốc` để trình diễn 24 sản phẩm kèm ảnh chuẩn hóa `600×600` và nhãn phân loại OTC / Rx.
   - Mở `Paracetamol Stella 500mg` (`OTC`, `Giới hạn: 2 Hộp / 30 ngày · Đã mua: 0 · Còn có thể mua: 2 Hộp`, thẻ `Mô tả & Hướng dẫn` 4 mục) và mở `Augmentin 625mg` (`Rx · Thuốc kê đơn không được thanh toán trực tuyến`).
2. **Phút 2 — Quét đơn thuốc AI (`SCR-06` → `SCR-08`):**
   - Vào `Quét đơn thuốc`, upload ảnh đơn thuốc in máy (`ai_service/data/dataset_v1/test/images/test_00101.jpg` hoặc ảnh chụp điện thoại `ai_service/data/test.jpg`).
   - Quan sát `YOLOv8n + VietOCR` nhận diện tên thuốc tiếng Việt có dấu, hàm lượng, số lượng; thuốc `RX` (`Losartan 50mg`) bị khóa mua online; dòng khuyết số lượng hiện cảnh báo `QUANTITY_UNCERTAIN` và ô `Nhập SL`.
3. **Phút 3 — Xác nhận, Tạo đơn nháp & Thanh toán giả lập (`SCR-09` → `SCR-14`):**
   - Chọn `Cetirizine 10mg` (`2 Hộp`), bấm `Xác nhận` → `Lưu đơn nháp` hoặc `Mua ngay` → hoàn tất thanh toán giả lập `MOCK` (`Đã thanh toán`).
4. **Phút 4 — Kiểm chứng Rolling Window Policy V5.0:**
   - Quay lại `Cetirizine 10mg` (lúc này đã mua `2/2` Hộp) và thử thêm vào giỏ hoặc mua qua AI → Backend và UI chặn ngay (`Đã vượt giới hạn mua 2 Hộp trong 30 ngày`), đảm bảo không thể vượt qua API hay luồng quét đơn.
5. **Phút 5 — Quản trị (`SCR-16`..`SCR-20`):**
   - Đăng xuất, đăng nhập `admin@aipharmacy.vn`: trình diễn Dashboard Tổng quan, Quản lý thuốc (phân loại OTC/Rx & hạn mức rolling window), Quản lý đơn hàng và màn hình `Giám sát AI` hiển thị lịch sử lượt quét vừa thực hiện.
