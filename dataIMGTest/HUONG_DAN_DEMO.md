# HƯỚNG DẪN BỘ ẢNH DEMO ĐƠN THUỐC (`dataIMGTest/`)

Bộ ảnh trong thư mục `dataIMGTest/` được chuẩn bị riêng cho buổi demo bảo vệ đồ án trên **Database chính `ai_pharmacy`**, đảm bảo tên thuốc, hàm lượng, đơn vị tính và chính sách OTC/Rx khớp với danh mục 24 sản phẩm hiện có trong hệ thống.

## Thông tin môi trường chạy Demo

- **Flutter Web:** `http://127.0.0.1:8765`
- **Core Backend (Dart Frog):** `http://127.0.0.1:8081` (`MYSQL_DATABASE=ai_pharmacy`)
- **AI Service (FastAPI + YOLOv8n v3 + VietOCR):** `http://127.0.0.1:8000`
- **Tài khoản demo Khách hàng:** `user@aipharmacy.vn` / `Password123`
- **Tài khoản demo Quản trị (Admin):** `admin@aipharmacy.vn` / `Password123`

> **Lưu ý khi demo quy trình đối chiếu danh mục (Catalog Matching) ở Backend:**
> Trong `PrescriptionService._matchMedicine`, Backend đối chiếu đồng thời **tên thuốc / hoạt chất**, **hàm lượng (`dosage`)** và **đơn vị bán (`unit`)** trong cơ sở dữ liệu. Vì vậy:
> - Những dòng có **đơn vị trên đơn khớp `unit` trong DB** (ví dụ `Hộp` = `Hộp`, `Tuýp` = `Tuýp`) sẽ tự động khớp chuẩn (`MATCHED`).
> - Những dòng có **đơn vị khác `unit` đóng gói trong DB** (ví dụ đơn ghi `Viên`, `Vỉ`, `Chai` trong khi DB bán theo `Hộp`, `Chai 10ml`, `Bình xịt`) sẽ không tự quy đổi ngầm nhằm đảm bảo an toàn bán thuốc, mà yêu cầu người dùng rà soát / chọn thủ công trên màn hình Review (`SCR-08`).

---

## Chi tiết 5 ảnh trong `dataIMGTest/` và kịch bản thuyết trình

### 1. `01_demo_tong_hop_otc_rx.jpg` — Ảnh chính demo luồng chuẩn V5.0 (Khuyên dùng đầu tiên)
- **Bố cục:** Đơn phòng khám rõ nét (`clinic_list`), gồm 4 dòng thuốc nằm trọn trong danh mục `ai_pharmacy`.
- **Nên dùng ở bước nào:** Bước chính demo chức năng **Quét đơn thuốc AI → Rà soát → Tạo đơn nháp → Thanh toán giả lập**.
- **Kết quả AI thực tế (`YOLOv8n + VietOCR`):** Bắt đủ **4/4 dòng**:
  1. `Paracetamol Stella 500mg` | Hàm lượng: `500mg` | SL: `1 Hộp` → **Khớp DB `#1`** (`OTC`, được bán online, giới hạn `2 Hộp / 30 ngày` → **Hợp lệ mua online**).
  2. `Panadol Extra 500mg` | Hàm lượng: `500mg` | SL: `2 Hộp` → **Khớp DB `#2`** (`OTC`, được bán online, giới hạn `2 Hộp / 7 ngày` → **Hợp lệ vừa đúng hạn mức**).
  3. `Augmentin 625mg` | Hàm lượng: `625mg` | SL: `2 Hộp` → **Khớp DB `#6`** (`RX` — **Đã mở khóa bán trực tuyến chế độ Demo**).
  4. `Cetirizine 10mg` | Hàm lượng: `10mg` | SL: `null`, Đơn vị: `null`, Cảnh báo: `['QUANTITY_UNCERTAIN']` → **Khớp DB `#18`** (`OTC`, giới hạn `2 Hộp / 30 ngày` → Giao diện hiển thị cảnh báo yêu cầu **nhập tay số lượng**, ví dụ nhập `1`, không tự suy đoán).
- **Thông điệp thuyết trình:** Cho thấy trên **cùng một đơn thuốc**, hệ thống vừa nhận diện chính xác thuốc OTC & thuốc kê đơn Rx (được mở bán demo để tạo đơn & thanh toán trực tiếp), vừa **từ chối tự động điền số lượng** khi dòng bị khuyết SL (`QUANTITY_UNCERTAIN`).

---

### 2. `02_demo_gioi_han_mua_v5.jpg` — Demo kiểm soát giới hạn mua Rolling Window V5.0
- **Bố cục:** Đơn bảng có khung (`table_bordered`), gồm 3 dòng thuốc khớp chính xác đơn vị `Hộp`.
- **Nên dùng ở bước nào:** Demo **cơ chế giới hạn số lượng theo cửa sổ trượt (Rolling Time Window)** và chống vượt hạn mức ở Backend.
- **Kết quả AI thực tế (`YOLOv8n + VietOCR`):** Bắt đủ **3/3 dòng**:
  1. `Cetirizine 10mg` | Hàm lượng: `10mg` | SL: `3 Hộp` → **Khớp DB `#18`** (`OTC`, giới hạn tối đa **`2 Hộp / 30 ngày`** → **Bị chặn vượt giới hạn mua**, yêu cầu giảm số lượng xuống `<= 2`).
  2. `Vitamin C Stella 500mg` | Hàm lượng: `500mg` | SL: `1 Hộp` → **Khớp DB `#8`** (`OTC`, không giới hạn mua → **Hợp lệ**).
  3. `Losartan 50mg` | Hàm lượng: `50mg` | SL: `1 Hộp` → **Khớp DB `#20`** (`RX` — **Đã mở khóa bán trực tuyến chế độ Demo**).
- **Thông điệp thuyết trình:** Chứng minh chính sách giới hạn mua lấy động từ cấu hình DB (`max_purchase_quantity`, `purchase_limit_days`), không hardcode ở Frontend, và kiểm tra chặt cả khi tạo đơn từ đơn thuốc AI.

---

### 3. `03_demo_don_benh_vien_camera.jpg` — Demo đơn bệnh viện thực tế (`hospital_rx` chụp nghiêng/đổ bóng)
- **Bố cục:** Mẫu đơn bệnh viện công Việt Nam (`hospital_rx`): tiêu đề bệnh viện + mã vạch, đánh số kiểu `1/`, `2/`, `3/` kèm vòng tròn nét bút quanh `4/`, cột số lượng dạng `x 53 viên`, `x 02 hộp`, cột STT phụ bên phải, ảnh có nghiêng nhẹ, bóng sáng không đều và nhiễu hạt camera.
- **Nên dùng ở bước nào:** Demo năng lực của **model `yolov8n_medicine.pt` v3 (`mAP50 = 99.51%`)** và parser trên mẫu đơn bệnh viện phức tạp.
- **Kết quả AI thực tế (`YOLOv8n + VietOCR`):** Bắt đủ **5/5 dòng**:
  1. `Paracetamol Stella 500mg` | Hàm lượng: `500mg` | SL: `53 Viên` → Khớp tên/hàm lượng DB `#1` (`OTC`), khác đơn vị bán trong DB (`Hộp`) nên **không tự quy đổi ngầm**.
  2. `Amlodipine 5mg` | Hàm lượng: `5mg` | SL: `2 Hộp` → Khớp DB `#19` (`RX` — mở bán trực tuyến chế độ Demo).
  3. `Omeprazole 20mg` | Hàm lượng: `20mg` | SL: `2 Hộp` → Khớp DB `#23` (`RX` — mở bán trực tuyến chế độ Demo).
  4. `A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn` | SL: `1 viên` → Dòng bị nét bút khoanh tròn quanh `4/` làm dính chữ khi OCR (minh họa thực tế cơ chế rà soát thủ công `SCR-08` khi gặp nhiễu nét bút).
  5. `Loratadine 10mg` | Hàm lượng: `10mg` | SL: `2 Hộp` → **Khớp DB `#17`** (`OTC`, giới hạn `2 Hộp / 30 ngày` → **Hợp lệ vừa đúng hạn mức**).

---

### 4. `04_test_single_line_table.jpg` — Mẫu bảng ngang 1 dòng trích nguyên từ tập `test` (`test_00232.jpg`)
- **Nguồn gốc:** Lấy nguyên bản từ `ai_service/data/dataset_v1/test/images/test_00232.jpg` (chưa từng dùng để huấn luyện hay chỉnh sửa ngưỡng mô hình).
- **Nên dùng ở bước nào:** Demo đánh giá khách quan trên tập `test` độc lập với bố cục bảng 1 hàng (`STT | Tên thuốc | ĐVT | SL | Cách dùng`).
- **Kết quả AI thực tế (`YOLOv8n + VietOCR`):** Bắt đủ **5/5 dòng**:
  1. `Cetirizine 10mg` | `10mg` | `3 Hộp` → Khớp DB `#18` (`OTC`, vượt hạn mức `2 Hộp / 30 ngày`).
  2. `Canxi % Vitamin D` | `null` | `45 Viên` → Tương ứng DB `#11 Canxi + Vitamin D` (`OTC`, dấu `+` đọc thành `%`, đơn vị `Viên` khác DB `Hộp`).
  3. `Losartan 50mg` | `50mg` | `6 Vỉ` → Tương ứng DB `#20` (`RX`, đơn vị `Vỉ` khác DB `Hộp`).
  4. `Augmentin 625mg` | `625mg` | `3 Vỉ` → Tương ứng DB `#6` (`RX`, đơn vị `Vỉ` khác DB `Hộp`).
  5. `Nước mắt nhân tạo` | `null` | `3 Chai` → Tương ứng DB `#21` (`OTC`, đơn vị `Chai` khác DB `Chai 10ml`).

---

### 5. `05_test_table_bordered.jpg` — Mẫu bảng nhiều dòng trích nguyên từ tập `test` (`test_00220.jpg`)
- **Nguồn gốc:** Lấy nguyên bản từ `ai_service/data/dataset_v1/test/images/test_00220.jpg`.
- **Nên dùng ở bước nào:** Ảnh tham chiếu bổ sung từ tập `test` khi muốn minh họa đơn có **thuốc ngoài danh mục (`Hapacol 650mg` → `NOT_FOUND`)** và giới hạn thực tế của mô hình trên bảng nhiều dòng.
- **Kết quả AI thực tế (`YOLOv8n + VietOCR`):** Bắt được **5/6 dòng** trên ảnh (bỏ sót dòng 4 `Cetirizine 10mg` bị trống cột ĐVT/SL):
  1. `Salbutamol inhaler` | `1 Bình` → Tương ứng DB `#24 Salbutamol inhaler` (`RX`, đơn vị DB `Bình xịt`).
  2. `Losartan 50mg` | `50mg` | `1 Hộp` → **Khớp DB `#20`** (`RX` — mở bán trực tuyến chế độ Demo).
  3. `Hapacol 650mg` | `650mg` | `2 Vỉ` → **Không có trong danh mục (`NO_MATCH`)** (trong DB chỉ có `Paracetamol 650mg Effervescent`).
  4. `Nước mắt nhân tạo` | `1 Chai` → Tương ứng DB `#21` (`OTC`, đơn vị DB `Chai 10ml`).
  5. `Augmentin 625mg` | `625mg` | `35 Viên` → Tương ứng DB `#6` (`RX`, đơn vị DB `Hộp`).
