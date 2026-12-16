# CẬP NHẬT HỆ THỐNG AI PHARMACY — 16/12/2026

Tài liệu tổng hợp toàn bộ nâng cấp trong phiên làm việc ngày **16/12/2026** (từ sau commit `1826719`, gồm commit `9ff1a35` và các bản cập nhật hoàn thiện UI/UX, AI Review, Quy cách đóng gói, Upload ảnh thuốc), kèm hướng dẫn chi tiết để thành viên trong nhóm sau khi `git pull` có thể cấu hình Database, cài package và chạy thử ngay trên máy cá nhân.

---

## 1. Tổng quan các nâng cấp đã hoàn thành (16/12/2026)

### 1.1. Thanh toán đa phương thức (VietQR qua mạng LAN & COD)
- Hỗ trợ khách hàng chọn phương thức thanh toán **`QR`** (chuyển khoản VietQR / quét mã) hoặc **`COD`** (thanh toán khi nhận hàng) ngay tại **Giỏ hàng (`CartScreen`)** và màn hình chi tiết **Đơn nháp (`OrderDetailScreen`)**.
- **Luồng QR qua điện thoại thật:**
  - Backend tự động dò địa chỉ IPv4 mạng LAN nội bộ (`192.168.x.x`, `10.x.x.x`, `172.16-31.x.x`, bỏ qua `127.0.0.1` và các interface ảo như `docker`/`br-`/`veth`; hỗ trợ ghi đè bằng biến môi trường `PUBLIC_BASE_URL`).
  - Sinh `qr_payment_url` dạng `http://<LAN_IP>:8081/pay/qr/<transaction_code>` và render mã QR trực tiếp bằng `qr_flutter`.
  - Camera điện thoại quét mã QR sẽ mở trang HTML di động công khai (`GET /pay/qr/{code}` + `POST /pay/qr/{code}/confirm` — không yêu cầu JWT). Khi bấm xác nhận trên điện thoại, giao diện Web tự polling mỗi **2 giây**, tự đóng popup QR và cập nhật trạng thái đơn sang **`Chờ xác nhận` (`PENDING_CONFIRMATION`)** kèm nút xác nhận dự phòng ngay trên hộp thoại demo.
- **Luồng COD:** Kiểm tra tồn kho + chính sách mua trong transaction (`SELECT ... FOR UPDATE`), trừ tồn kho ngay lúc đặt (`PENDING_CONFIRMATION`), tự hoàn kho nếu khách/admin hủy ở `PENDING_CONFIRMATION`, và tự chốt thanh toán `SUCCESS` khi Admin xác nhận đã giao (`DELIVERED`).

### 1.2. Theo dõi đơn hàng 4 bước kiểu Shopee & Báo cáo sự cố (`!`)
- Chuẩn hóa vòng đời đơn hàng theo 4 bước trực quan (`ShopeeOrderStepper`):
  - **`Chờ xác nhận` (`PENDING_CONFIRMATION`)** → **`Chờ lấy hàng` (`PREPARING`)** → **`Chờ giao hàng` (`SHIPPING`)** → **`Đã giao` (`DELIVERED`)**.
- Khi đơn ở trạng thái **`Đã giao` (`DELIVERED`)**, khách hàng có nút **`!` (`Báo cáo sự cố`)** để gửi phản ánh thất thoát / chưa nhận được hàng / hư hỏng bao bì (`POST /api/v1/orders/{id}/report-issue`).
- Phía Admin tab **Đơn hàng** ưu tiên đẩy các đơn `SỰ CỐ MỞ (!)` lên đầu danh sách kèm khung cảnh báo đỏ, bộ lọc `Sự cố mở (!)`, nút xác nhận xử lý sự cố (`PATCH /api/v1/admin/orders/{id}/resolve-issue`) và nút chuyển trạng thái tuần tự theo 4 bước.

### 1.3. Quản lý địa chỉ mặc định & Thông tin người nhận từng đơn
- **Hồ sơ liên hệ mặc định (`users`):** Ở trang **Tài khoản (`ProfileScreen`)**, khách hàng có nút **Chỉnh sửa** để cập nhật `Họ và tên`, `Số điện thoại` và `Địa chỉ mặc định` qua `PATCH /api/v1/auth/me` (hoặc `/api/v1/users/me`).
- **Thông tin người nhận theo từng đơn (`orders`):** Lưu tách biệt `recipient_name`, `recipient_phone`, `shipping_address` trên bảng `orders`. Khách hàng có thể bấm **Thay đổi** tại Giỏ hàng hoặc trên Đơn nháp (`PATCH /api/v1/orders/{id}/recipient`) mà **không ghi đè** thông tin gốc trong `users`. Toàn bộ danh sách đơn khách hàng và Admin đều hiển thị rõ thông tin người nhận riêng này.

### 1.4. Nâng cấp AI Review, Quy cách đóng gói & Quy đổi đơn vị tự động
- **Tìm kiếm chống nhiễu OCR & Gợi ý theo hoạt chất (`MedicineMatcher` + `PrescriptionService`):**
  - Tách từ khóa có nghĩa sau khi chuẩn hóa ký tự nhiễu OCR (ví dụ `Canxi % Vitamin D` không còn bị rớt câu `LIKE` ở SQL).
  - Xếp hạng và gắn nhãn minh bạch thuốc thay thế để người dùng tự chọn (giữ nguyên nguyên tắc Human-in-the-loop): **`Cùng hoạt chất` (`SAME_INGREDIENT`)** và **`Tương tự thành phần (Trùng X/Y hoạt chất)` (`PARTIAL_INGREDIENT`)**.
- **Quy cách đóng gói & Tự động quy đổi `ceil`:**
  - Bổ sung 3 cột trên bảng `medicines`: `packaging_spec`, `units_per_pack`, `blisters_per_pack` cho toàn bộ 24 thuốc hiện có (migration `007`).
  - Khi phát hiện lệch đơn vị (`unit_mismatch == true`, ví dụ đơn kê `Viên`/`Gói`/`Vỉ` trong khi kho bán theo `Hộp`), hệ thống tự động tính `suggested_converted_quantity` theo quy tắc làm tròn lên (`ceil`):
    - `Viên` / `Gói` với `units_per_pack > 0` → `max(1, ceil(detected_quantity / units_per_pack))`.
    - `Vỉ` với `blisters_per_pack > 0` → `max(1, ceil(detected_quantity / blisters_per_pack))`.
    - Thiếu số lượng (`detected_quantity == null`) vẫn khóa an toàn (`QUANTITY_UNCERTAIN`).
  - Trên `ReviewScreen`, khi chọn thuốc gợi ý bị lệch đơn vị, số lượng được tự điền sẵn theo đề xuất kèm banner giải thích (ví dụ: `Đã quy đổi tự động: 53 Viên ÷ 100 viên/Hộp (Hộp 10 vỉ x 10 viên) → Đề xuất 1 Hộp`) và vẫn chỉnh tay qua `+/-`.
- **Đối chiếu ảnh đơn gốc trên `ReviewScreen`:** Bố cục 2 cột trên Web rộng (`>= 960px`, cột trái ảnh đơn gốc ghim sẵn, bấm phóng to bằng `InteractiveViewer`) và thu gọn tiện lợi trên Mobile.

### 1.5. Upload ảnh sản phẩm & Hiển thị ảnh thực tế xuyên suốt
- **API Upload & Lưu ảnh:** Tạo `POST /api/v1/admin/medicines/upload-image` kiểm tra định dạng (`.jpg`, `.jpeg`, `.png`, `.webp`) + magic bytes, lưu file trực tiếp vào `backend/assets/medicines/` (phục vụ công khai qua `/files/medicines/{name}`).
- **Tạo/Sửa/Xóa ảnh:** Hỗ trợ `image_url` trên `POST /api/v1/admin/medicines`, `PATCH /api/v1/admin/medicines/{id}` (kèm `clearImageUrl` khi đặt lại ảnh mặc định).
- **Trả kèm `image_url` trong Tồn kho & Đơn hàng:** Bổ sung `GET /api/v1/admin/inventory` (`JOIN medicines` trả `m.image_url`) và cập nhật `OrderService._itemsOf` (`LEFT JOIN medicines`) để mọi đơn hàng của Khách hàng (`GET /api/v1/orders`, `/orders/{id}`) lẫn Admin (`GET /api/v1/admin/orders`) đều có ảnh sản phẩm.
- **UI đồng bộ (`MedicineThumbnail` & `OrderItemProductRow`):** Chuẩn hóa khung ảnh sản phẩm dùng chung (hiển thị ảnh thật nền `#F1F6FF` hoặc fallback icon y tế nền `#EFF6FF`), hiển thị đồng bộ ở **Quản lý thuốc** (`56×56px`), **Tồn kho** (`48×48px`), **Đơn hàng Admin** (`48×48px`), **Chi tiết đơn hàng Khách hàng** (`48×48px`) và **Modal Thêm/Sửa thuốc** (khung xem trước `96×96px`, nút **Chọn ảnh sản phẩm** & **Dùng ảnh mặc định**).

### 1.6. Nâng cấp Giao diện (UI/UX) tổng thể (`Modern Soft Medical Blue`)
- Áp dụng nền chuyển sắc Xanh Xám Lạnh - Xanh Ngọc (`MedicalPageBackground`) kết hợp thẻ trắng nổi khối (`#FFFFFF`), chuẩn hóa màu chủ đạo **Xanh Dương Y Tế (`#1D4ED8` / `#2563EB`)**.
- Tăng cỡ chữ tổng thể trên toàn hệ thống giúp đọc rõ nét trên màn hình Web và máy chiếu; thiết kế lại hộp thoại Chỉnh sửa thông tin liên hệ và Modal Thêm/Sửa thuốc (`#1D4ED8`, không sát mép label), loại bỏ các dòng chữ ghi chú mang tính demo.
- Nâng cấp màn hình **Quét đơn AI (`ScanPrescriptionScreen`)** với khung ngắm 4 góc định vị, tia quét laser xanh dương và vòng tròn tiến trình `%` mượt mà trong lúc chờ `YOLOv8n + VietOCR`.
- Bổ sung **Chân trang 4 cột (`WebAppFooter`)** riêng cho Flutter Web màn hình rộng (`>= 900px`) trên Trang chủ, Chi tiết thuốc và Tài khoản (tự ẩn trên Mobile và màn hình quy trình tập trung như Review/Giỏ hàng).

---

## 2. Bản đồ các file chính đã thay đổi theo từng tầng

### 2.1. Tầng Database (`db/`)
| File | Vai trò |
|---|---|
| `db/schema.sql` | Schema tổng hợp chuẩn mới (bổ sung cột trên `medicines` và `orders`, index `idx_payments_tx_code`) |
| `db/migrations/005_qr_cod_shopee_orders.sql` | Chuyển trạng thái đơn sang luồng 4 bước (`PENDING_CONFIRMATION`, `PREPARING`, `SHIPPING`, `DELIVERED`), thêm trường sự cố `!` |
| `db/migrations/006_recipient_contact_fields.sql` | Thêm `recipient_name`, `recipient_phone` trên `orders` và backfill từ `users` |
| `db/migrations/007_packaging_spec_conversion.sql` | Thêm `packaging_spec`, `units_per_pack`, `blisters_per_pack` cho `medicines` và cập nhật đủ 24 thuốc |

### 2.2. Tầng Core Backend (`backend/`)
| Nhóm | Các file mới / đã chỉnh sửa |
|---|---|
| Entry & Cấu hình | `backend/main.dart`, `backend/lib/src/config/app_config.dart`, `backend/lib/src/middleware/context.dart` |
| Models & Repository | `backend/lib/src/models/enums.dart`, `backend/lib/src/models/models.dart`, `backend/lib/src/repositories/medicine_repository.dart` |
| Services | `backend/lib/src/services/auth_service.dart`, `backend/lib/src/services/order_service.dart`, `backend/lib/src/services/prescription_service.dart`, `backend/lib/src/services/purchase_policy.dart` |
| Utils & Helpers | `backend/lib/src/utils/network.dart`, `backend/lib/src/utils/qr_payment_html.dart`, `backend/lib/src/utils/medicine_matcher.dart`, `backend/lib/src/utils/upload.dart`, `backend/lib/src/utils/medicine_routes.dart`, `backend/lib/src/utils/validator.dart` |
| Routes thanh toán & đơn | `backend/routes/pay/qr/[code]/index.dart`, `confirm.dart`, `backend/routes/api/v1/orders/index.dart`, `[id]/checkout.dart`, `[id]/pay.dart`, `[id]/recipient.dart`, `[id]/report-issue.dart`, `backend/routes/api/v1/prescriptions/[id]/create-order.dart` |
| Routes Admin, Thuốc & User | `backend/routes/api/v1/admin/orders/index.dart`, `admin/orders/[id]/resolve-issue.dart`, `admin/medicines/upload-image.dart`, `admin/medicines/index.dart`, `admin/medicines/[id]/index.dart`, `admin/inventory/index.dart`, `inventory/[medicineId]/index.dart`, `medicines/index.dart`, `medicines/[id]/index.dart`, `auth/me.dart`, `users/me.dart` |
| Assets & Tests | `backend/assets/medicines/` (47 ảnh sẵn có), `backend/test/network_and_qr_test.dart`, `v51_qr_cod_shopee_integration_test.dart`, `medicine_matcher_test.dart`, `prescription_matching_integration_test.dart`, `medicine_images_integration_test.dart` |

### 2.3. Tầng Frontend (`app/`)
| Nhóm | Các file mới / đã chỉnh sửa |
|---|---|
| Cấu hình & Theme | `app/pubspec.yaml` (thêm `qr_flutter: ^4.1.0`), `app/lib/core/theme/app_theme.dart`, `app/lib/core/api/api_client.dart`, `app/lib/main.dart` |
| Models, API & Shared UI | `app/lib/shared/models/models.dart`, `app/lib/shared/services/api_services.dart`, `app/lib/shared/widgets/common_widgets.dart`, `app/lib/shared/widgets/customer_shell.dart` |
| Auth & Profile | `app/lib/features/auth/providers/auth_provider.dart`, `app/lib/features/auth/screens/auth_layout.dart`, `app/lib/features/profile/profile_screen.dart` |
| Trang chủ & Chi tiết thuốc | `app/lib/features/home/screens/home_screen.dart`, `app/lib/features/medicine/screens/medicine_detail_screen.dart` |
| Đơn thuốc AI & Review | `app/lib/features/prescription/providers/prescription_provider.dart`, `app/lib/features/prescription/screens/scan_screen.dart`, `review_screen.dart`, `prescription_history_screen.dart` |
| Giỏ hàng & Đơn hàng | `app/lib/features/cart/screens/cart_screen.dart`, `app/lib/features/order/providers/order_provider.dart`, `orders_screen.dart`, `order_detail_screen.dart`, `app/lib/features/order/widgets/payment_widgets.dart` |
| Quản trị & Test | `app/lib/features/admin/admin_screen.dart`, `app/test/widget_test.dart`, `LUONG_CHUC_NANG_CHI_TIET.md` |

---

## 3. Hướng dẫn bắt buộc cho thành viên sau khi `git pull`

> **Lưu ý quan trọng:** Do database có thêm nhiều cột mới và Flutter có thêm thư viện `qr_flutter`, bạn **phải** chạy đủ 2 bước cập nhật bên dưới trước khi chạy app để tránh lỗi SQL (`Unknown column ...`) hoặc lỗi build thiếu package.

### Bước 1 — Cập nhật Cơ sở dữ liệu MySQL (`ai_pharmacy`)

**Trường hợp A — Đã có sẵn database `ai_pharmacy` cũ (khuyến nghị để không mất dữ liệu cũ):**
Chạy lần lượt 3 file migration mới vào đúng database `ai_pharmacy`:

```bash
mysql -u aipharmacy -p ai_pharmacy < db/migrations/005_qr_cod_shopee_orders.sql
mysql -u aipharmacy -p ai_pharmacy < db/migrations/006_recipient_contact_fields.sql
mysql -u aipharmacy -p ai_pharmacy < db/migrations/007_packaging_spec_conversion.sql
```

*(Nếu đang dùng `ai_pharmacy_test`, chạy tương tự vào `ai_pharmacy_test`. Các cột mới được thêm gồm: `orders.recipient_name`, `orders.recipient_phone`, `orders.issue_status`, `orders.issue_report_text`, `orders.issue_reported_at` và `medicines.packaging_spec`, `medicines.units_per_pack`, `medicines.blisters_per_pack`).*

**Trường hợp B — Tạo mới database từ đầu hoàn toàn:**
```bash
mysql -u aipharmacy -p ai_pharmacy < db/schema.sql
mysql -u aipharmacy -p ai_pharmacy < db/seed.sql
mysql -u aipharmacy -p ai_pharmacy < db/migrations/004_v5_catalog_policies_and_images.sql
mysql -u aipharmacy -p ai_pharmacy < db/migrations/007_packaging_spec_conversion.sql
```

### Bước 2 — Cài đặt package mới

```bash
cd backend && dart pub get
cd ../app && flutter pub get
```

### Bước 3 — Khởi chạy hệ thống & Test quét QR bằng điện thoại

1. **Kết nối cùng mạng:** Đảm bảo máy tính chạy backend và điện thoại dùng để quét QR đang bắt **cùng một mạng Wi-Fi** (hoặc máy tính bắt Hotspot phát từ chính điện thoại đó).
2. **Kiểm tra cấu hình `backend/.env`** (đảm bảo `MYSQL_DATABASE=ai_pharmacy`, `PORT=8081`, `JWT_SECRET` hợp lệ; **không** đặt `PUBLIC_BASE_URL=http://127.0.0.1:8081` nếu muốn máy tự dò IP mạng LAN cho điện thoại truy cập).
3. **Khởi động AI Service (cổng `8000`):**
   ```bash
   cd ai_service
   ./.venv/bin/python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
   ```
4. **Build & chạy Core Backend lắng nghe `0.0.0.0:8081`:**
   - Cách chạy production build ổn định nhất (khuyến nghị):
     ```bash
     cd backend
     dart_frog build
     MYSQL_DATABASE=ai_pharmacy PORT=8081 AI_SERVICE_URL=http://127.0.0.1:8000 dart run build/bin/server.dart
     ```
     *(File `backend/main.dart` đã cấu hình tự động bind `0.0.0.0` kể cả khi truyền host loopback, giúp mọi thiết bị cùng Wi-Fi truy cập được).*
   - Hoặc nếu chạy chế độ dev hot-reload:
     ```bash
     cd backend
     MYSQL_DATABASE=ai_pharmacy PORT=8081 AI_SERVICE_URL=http://127.0.0.1:8000 dart_frog dev --port 8081 --hostname 0.0.0.0
     ```
   - *(Lưu ý trên Ubuntu/Linux: nếu bật tường lửa `ufw`, mở cổng `8081` bằng `sudo ufw allow 8081/tcp` để điện thoại không bị timeout khi mở link `http://<LAN_IP>:8081/pay/qr/...`).*
5. **Chạy Flutter Web (cổng `8765`):**
   ```bash
   cd app
   flutter build web --dart-define=API_BASE_URL=http://127.0.0.1:8081
   python3 -m http.server 8765 --bind 127.0.0.1 --directory build/web
   ```
   Hoặc chạy trực tiếp bằng Flutter Web debug:
   ```bash
   cd app
   flutter run -d chrome --web-port=8765 --dart-define=API_BASE_URL=http://127.0.0.1:8081
   ```
6. **Tài khoản demo mặc định (`ai_pharmacy`):**
   - Khách hàng: `user@aipharmacy.vn` / `Password123`
   - Quản trị (Admin): `admin@aipharmacy.vn` / `Password123`

---

## 4. Trạng thái kiểm thử mới nhất (sau khi hoàn thiện toàn bộ nâng cấp)

| Hạng mục kiểm thử | Lệnh thực hiện | Kết quả |
|---|---|---|
| Backend Static Analysis | `cd backend && dart analyze` | **0 errors, 0 warnings** (chỉ còn 168 info lints toàn repo) |
| Backend Unit + DB Integration Tests | `cd backend && MYSQL_DATABASE=ai_pharmacy_test V5_DB_INTEGRATION=1 dart test -r expanded` | **65 / 65 PASS** (gồm QR/COD, LAN IP, matcher, quy đổi `ceil`, upload ảnh thuốc, `JOIN inventory` & `order_items.image_url`) |
| Flutter Static Analysis | `cd app && flutter analyze` | **No issues found!** |
| Flutter Widget & UI Tests | `cd app && flutter test` | **52 / 52 PASS** (gồm Shopee stepper, QR polling/COD, sự cố `!`, hồ sơ/địa chỉ nhận hàng, quy đổi Review, `WebAppFooter`, upload & thumbnail đồng bộ Admin/Khách hàng) |
| Live HTTP Smoke Check (`ai_pharmacy`) | Kiểm tra trực tiếp trên `8000`, `8081`, `8765` | `GET /health` `200 OK`, `GET /api/v1/admin/inventory` `200 OK` (24 sản phẩm kèm `image_url`), `GET /api/v1/admin/orders` `200 OK`, `POST /api/v1/admin/medicines/upload-image` `201 Created` & tải lại `/files/medicines/...` `200 OK` |
