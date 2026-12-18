# KIẾN TRÚC & HIỆN TRẠNG HỆ THỐNG AI PHARMACY (SNAPSHOT)

> **Thời điểm tổng hợp:** 17/12/2026 (đọc trực tiếp mã nguồn và cấu trúc CSDL hiện hành, không chỉnh sửa code chức năng).
> **Lưu ý bảo mật:** Tài liệu này chỉ liệt kê tên biến môi trường, vai trò/email tài khoản mẫu và đường dẫn file; không chứa mật khẩu, JWT secret, nội dung `.env` hay thông tin cá nhân bệnh nhân.

---

## 1. Cấu trúc dự án & Môi trường chạy

### 1.1. Cây thư mục chính (2–3 cấp)

```text
flashflow/
├── app/                              # Frontend Flutter (Web & Mobile Android/iOS)
│   ├── assets/
│   │   ├── fonts/                    # BeVietnamPro (Regular, Medium, SemiBold, Bold)
│   │   └── images/                   # brand_logo.jpg, home_hero_desktop.jpg
│   ├── lib/
│   │   ├── core/                     # api/, config/, storage/, theme/, utils/
│   │   ├── features/                 # admin/, auth/, cart/, home/, medicine/, order/, prescription/, profile/
│   │   ├── shared/                   # models/, services/, widgets/
│   │   └── main.dart
│   ├── test/widget_test.dart
│   └── web/, android/, ios/, linux/
│
├── backend/                          # Core Backend REST API (Dart Frog)
│   ├── assets/medicines/             # 52 file ảnh sản phẩm tĩnh (/files/medicines/{name})
│   ├── lib/src/
│   │   ├── config/, db/, middleware/, models/
│   │   ├── repositories/             # cart_repository.dart, medicine_repository.dart
│   │   ├── services/                 # ai_service_client.dart, auth_service.dart, order_service.dart, prescription_service.dart, purchase_policy.dart
│   │   └── utils/                    # jwt.dart, medicine_matcher.dart, medicine_routes.dart, network.dart, password.dart, qr_payment_html.dart, response.dart, text_normalizer.dart, upload.dart, validator.dart
│   ├── routes/
│   │   ├── api/v1/                   # auth/, admin/, cart/, categories/, inventory/, medicines/, orders/, pharmacist/, prescriptions/, users/
│   │   ├── files/medicines/[name].dart
│   │   └── pay/qr/[code]/            # index.dart, confirm.dart
│   ├── storage/prescriptions/        # Thư mục upload ảnh đơn thuốc local (đã gitignore)
│   ├── test/                         # 10 file test + thư mục routes/
│   └── tool/                         # generate_password_hash.dart, print_database_name.dart
│
├── ai_service/                       # AI Service (Python FastAPI: YOLOv8n + VietOCR)
│   ├── app/                          # config.py, engines.py, main.py, parsing.py, pipeline.py, synthetic.py, benchmark.py, evaluate_phase5.py
│   ├── models/                       # yolov8n_medicine.pt + vietocr/{config.yml, weights.pth} (đã gitignore)
│   ├── notebooks/                    # Colab train/finetune notebooks
│   ├── tests/                        # 6 file pytest
│   ├── requirements.txt
│   └── requirements-ai.txt
│
├── db/                               # Cơ sở dữ liệu MySQL & migrations
│   ├── migrations/                   # 002_phase2.sql ... 009_demo_5_medicine_images.sql
│   ├── schema.sql
│   ├── seed.sql
│   ├── seed_passwords.sql
│   ├── setup.sh
│   └── ai_pharmacy_latest.sql        # Bản dump SQL mới nhất (đã gồm 29 thuốc & 29 ảnh)
│
├── dataIMGTest/                      # 5 ảnh đơn thuốc mẫu synthetic dùng demo + HUONG_DAN_DEMO.md
├── docs/                             # Tài liệu từng phase và screenshots kiểm thử
└── scripts/                          # Script hỗ trợ kiểm tra DB / seed / đồng bộ mô tả
```

### 1.2. Dịch vụ, cổng chạy, lệnh khởi chạy & biến môi trường

| Dịch vụ | Công nghệ | Cổng mặc định | Cổng chạy thực tế (local) | Câu lệnh khởi chạy |
|---|---|---|---|---|
| **MySQL** | MySQL InnoDB (`ai_pharmacy`) | `3306` | `3306` | Service hệ thống (`ai_pharmacy`; DB test riêng: `ai_pharmacy_test`) |
| **AI Service** | Python FastAPI + Uvicorn | `8000` | `8000` | `cd ai_service && OMP_NUM_THREADS=4 MKL_NUM_THREADS=4 AI_SERVICE_URL=http://127.0.0.1:8000 PUBLIC_BASE_URL=http://127.0.0.1:8081 .venv/bin/python -m uvicorn app.main:app --host 127.0.0.1 --port 8000` |
| **Core Backend** | Dart Frog (`build/bin/server.dart`) | `8080` | `8081` | Build trước bằng `dart_frog build`, sau đó:<br>`cd backend && MYSQL_DATABASE=ai_pharmacy PORT=8081 AI_SERVICE_URL=http://127.0.0.1:8000 dart run build/bin/server.dart` |
| **Frontend Web** | Flutter Web (`app/build/web`) | `8765` | `8765` | Build: `cd app && flutter build web --dart-define=API_BASE_URL=http://127.0.0.1:8081`<br>Serve: `python3 -m http.server 8765 --bind 127.0.0.1 --directory app/build/web` |

**Tên các biến môi trường cần thiết (chỉ liệt kê tên):**
- **Backend (`backend/lib/src/config/app_config.dart`, `middleware.dart`, `backend/.env.example`):** `PORT`, `PUBLIC_BASE_URL`, `MYSQL_HOST`, `MYSQL_PORT`, `MYSQL_USER`, `MYSQL_PASSWORD`, `MYSQL_DATABASE`, `JWT_SECRET`, `JWT_ISSUER`, `ACCESS_TOKEN_TTL_SECONDS`, `REFRESH_TOKEN_TTL_DAYS`, `AI_SERVICE_URL`, `AI_TIMEOUT_SECONDS`, `UPLOAD_DIR`, `MAX_UPLOAD_MB`, `CORS_ALLOWED_ORIGINS` *(tùy chọn)*, `V5_DB_INTEGRATION` *(khi chạy test tích hợp DB)*.
- **AI Service (`ai_service/app/config.py` + biến tối ưu CPU):** `YOLO_MODEL_PATH`, `VIETOCR_MODEL_PATH`, `ENABLE_YOLO`, `YOLO_CONFIDENCE`, `YOLO_IOU`, `MAX_IMAGE_MB`, `MAX_IMAGE_DIMENSION`, `MIN_CROP_HEIGHT`, `MAX_CONCURRENT_SCANS`, `SCAN_TIMEOUT_SECONDS`, `AI_DEBUG`, `OMP_NUM_THREADS`, `MKL_NUM_THREADS`.
- **Frontend (`app/lib/core/config/app_config.dart`):** `--dart-define=API_BASE_URL=...`

---

## 2. Tổng hợp thay đổi từ sau `CAP_NHAT_HE_THONG_16_12_2026.md` đến hiện tại

### 2.1. Trạng thái Git (`git log`, `git status`, `git diff`)

- **Lịch sử commit gần nhất:**
  - `ca96c72` *(16/12/2026 23:54, `HEAD -> main`, `origin/main`)*: `chore: cap nhat database sql moi nhat` (cập nhật `db/ai_pharmacy_latest.sql`).
  - `605586c` *(16/12/2026 23:47)*: `feat: hoan thien thanh toan QR/COD, quy doi don vi AI, upload anh thuoc va nang cap UI` (kèm file `CAP_NHAT_HE_THONG_16_12_2026.md`).
  - `9ff1a35` *(16/12/2026 21:15)*: `Chot chuc nang hoan chinh truoc khi doi UI`.
- **Thay đổi chưa commit trong working tree (`git status`):** gồm **24 file đã sửa (`M`)** và **11 file mới (`??`)** phát sinh trong ngày 17/12/2026:
  - **AI Service:** sửa `app/engines.py`, `app/parsing.py`, `app/pipeline.py`, `tests/test_contract_v2.py`, `tests/test_phase5_pipeline.py`.
  - **Core Backend:** sửa `lib/src/models/models.dart`, `medicine_repository.dart`, `prescription_service.dart`, `medicine_matcher.dart`, `medicine_routes.dart`, `routes/api/v1/admin/inventory/index.dart`, `test/medicine_matcher_test.dart`, `test/prescription_matching_integration_test.dart`; thêm mới `lib/src/utils/text_normalizer.dart`, `routes/api/v1/medicines/suggestions.dart`, `test/medicine_search_test.dart`, và 5 ảnh thuốc mới trong `backend/assets/medicines/`.
  - **Frontend (`app/`):** sửa `home_screen.dart`, `admin_screen.dart`, `medicine_provider.dart`, `prescription_provider.dart`, `prescription_history_screen.dart`, `review_screen.dart`, `models.dart`, `api_services.dart`, `widget_test.dart`; thêm mới `shared/widgets/medicine_search_bar.dart`.
  - **Database:** sửa `db/ai_pharmacy_latest.sql`, `db/seed.sql`; thêm mới `db/migrations/008_demo_5_medicines.sql`, `db/migrations/009_demo_5_medicine_images.sql`.

### 2.2. Xác nhận mức độ hoàn thiện từng hạng mục

| Hạng mục kiểm tra | Trạng thái | Chi tiết xác nhận từ mã nguồn hiện tại |
|---|---|---|
| **Giao diện Xanh Xám Lạnh + `#1D4ED8`** | **HOÀN TẤT** | Đã triển khai từ `605586c` trong `app/lib/core/theme/app_theme.dart` (`primary = #2563EB`, `primaryDark = #1D4ED8`, `pageGradient = [#D6E3F8, #CCE0F7, #D1ECEA]`). |
| **Footer 4 cột bản Web** | **HOÀN TẤT** | `WebAppFooter` (`app/lib/shared/widgets/common_widgets.dart`) hiển thị khi `(kIsWeb || forceShowForTest) && width >= 900`, gắn trên `HomeScreen`, `MedicineDetailScreen`, `ProfileScreen`. |
| **Ảnh đơn gốc 2 cột trên `ReviewScreen`** | **HOÀN TẤT** | `review_screen.dart` chia 2 cột `38:62` khi màn hình rộng (`>= 960px`), kèm modal phóng to `InteractiveViewer`. |
| **Modal sửa thông tin liên hệ** | **HOÀN TẤT** | `_EditProfileDialog` (`maxWidth: 460`, bo góc `24`) tại `app/lib/features/profile/profile_screen.dart` gọi `PATCH /api/v1/auth/me`. |
| **Ẩn nhãn `(Demo)`** | **LÀM MỘT PHẦN** | Đã bỏ nhãn `(Demo)` trên `ReviewScreen` và `CartScreen`; tuy nhiên **vẫn còn giữ** ở nút dự phòng trong popup QR (`app/lib/features/order/widgets/payment_widgets.dart:431`: `'Xác nhận đã chuyển khoản (Demo)'`). |
| **Sửa cắt chữ chip `"Còn hàng"`** | **HOÀN TẤT** | Đã cập nhật trong working tree chưa commit tại `home_screen.dart` (dùng `Wrap(spacing: 10, runSpacing: 10)` khi `width >= 768`, giữ cuộn ngang khi `< 768`). |
| **Quy cách đóng gói 24 thuốc cũ + 5 thuốc mới** | **HOÀN TẤT** | 24 thuốc cũ đã có trong `007_packaging_spec_conversion.sql`; 5 thuốc mới (`NITIDINE 150mg`, `Calcolife 65mg/ml; 10ml`, `Neosamin forte 500mg; 20mg`, `Eu-dexfen 25mg Oral Solution`, `VertiCare 500mg`) đã bổ sung đầy đủ `packaging_spec`, `units_per_pack`, `blisters_per_pack` ở `008_demo_5_medicines.sql`, `db/seed.sql`, DB `ai_pharmacy` và `db/ai_pharmacy_latest.sql`. |
| **Upload ảnh thuốc, thumbnail & ảnh 5 thuốc mới** | **HOÀN TẤT** | Có `POST /api/v1/admin/medicines/upload-image`, modal Thêm/Sửa thuốc `_MedicineFormDialog` có chọn/upload/xóa ảnh, `MedicineThumbnail` hiển thị ở Quản lý thuốc, Tồn kho, Đơn hàng Admin/Khách, Giỏ hàng và thanh Gợi ý. Cả 5 thuốc mới đã có ảnh local `600×600` (`backend/assets/medicines/{nitidine-150mg.jpg, calcolife-65mg-ml.jpg, neosamin-forte.jpg, eu-dexfen-25mg.jpg, verticare-500mg.png}`) + `009_demo_5_medicine_images.sql` (nâng lên `29/29` thuốc có ảnh). |
| **Gợi ý tìm kiếm tức thì không dấu (Khách & Admin)** | **HOÀN TẤT** | Đã hoàn tất trong working tree (chưa commit): `text_normalizer.dart`, xếp hạng ưu tiên ở `MedicineRepository`, `GET /api/v1/medicines/suggestions`, Admin tìm được cả thuốc `is_active = 0`, và widget `MedicineSearchBarWithSuggestions` (debounce `250ms`, tối thiểu `2` ký tự, `maxSuggestions = 6`). |
| **Nâng cấp AI/OCR & fuzzy matching** | **HOÀN TẤT** | Đã hoàn tất trong working tree (chưa commit): chuẩn hóa sáng CLAHE khi ảnh tối, chặn ảo giác lặp `0` (`_HALLUCINATION_RE`/`sanitize_ocr_text`), section anchoring `Thuốc điều trị:` → chân trang + blacklist hành chính ở cả `parsing.py` & `prescription_service.dart`, khử box/dòng trùng (`_areDuplicateScanEntries`), fuzzy matching hoạt chất `generic_name` (đồng nghĩa Việt–Anh + Levenshtein `>= 0.70`). |
| **Trạng thái `db/ai_pharmacy_latest.sql`** | **ĐÃ CHỨA ĐỦ 29 THUỐC & 5 ẢNH MỚI (chưa commit)** | File `db/ai_pharmacy_latest.sql` (đang ở trạng thái `M` chưa commit) đã chứa đủ **29 bản ghi `medicines`** và **29 `image_url`** (gồm cả 5 thuốc & 5 ảnh mới). Lưu ý: dump lưu `prescriptions=18, orders=9`, trong khi DB live tại thời điểm kiểm tra cuối có `prescriptions=24, orders=10` do phát sinh test sau lần dump; và `seed.sql` đánh ID 5 thuốc mới là `25..29`, còn DB live / `ai_pharmacy_latest.sql` là `26..30`. Nên commit (hoặc export lại nếu muốn đồng bộ số đơn/quét mới nhất). |

---

## 3. Cơ sở dữ liệu thực tế (`db/schema.sql`, `db/migrations/`, `db/ai_pharmacy_latest.sql` & DB `ai_pharmacy`)

### 3.1. Danh sách 14 bảng, khóa chính/ngoại & cột trọng tâm

| Bảng | Khóa chính | Khóa ngoại | Cột quan trọng & Ghi chú |
|---|---|---|---|
| `roles` | `id` | — | `name` (`UNIQUE`: `USER`, `ADMIN`, `PHARMACIST`), `description` |
| `users` | `id` | `role_id` → `roles(id)` | `full_name`, `email` (`UNIQUE`), `password_hash`, `phone`, `address`, `is_active`, `created_at`, `updated_at` |
| `refresh_tokens` | `id` (`BIGINT`) | `user_id` → `users(id)` (`CASCADE`) | `token_hash` (`UNIQUE` SHA-256), `expires_at`, `revoked_at` |
| `medicine_categories` | `id` | — | `name` (`UNIQUE`), `description` |
| `medicines` | `id` | `category_id` → `medicine_categories(id)`, `classified_by` → `users(id)`, `policy_updated_by` → `users(id)` | `name`, `generic_name`, `brand_name`, `dosage`, `dosage_form`, `unit`, `packaging_spec`, `units_per_pack`, `blisters_per_pack`, `description`, `price`, `image_url`, `search_key`, `is_active`, `sale_classification` (`OTC`/`RX`/`UNKNOWN`), `classification_source`, `online_sale_allowed`, `purchase_limit_enabled`, `max_purchase_quantity`, `purchase_limit_days`, `restriction_reason` |
| `inventory` | `id` | `medicine_id` (`UNIQUE`) → `medicines(id)` | `quantity`, `updated_at` |
| `prescriptions` | `id` | `user_id` → `users(id)`, `reviewed_by` → `users(id)` | `image_url`, `status`, `error_message`, `review_status`, `content_version`, `reviewed_version`, `review_reason`, `ai_schema_version`, `ai_engine`, `ai_warnings` (`JSON`) |
| `prescription_items` | `id` | `prescription_id` → `prescriptions(id)` (`CASCADE`), `medicine_id` → `medicines(id)` (`SET NULL`) | `detected_name`, `detected_quantity` (`NULL` allowed), `confirmed_quantity`, `status`, `match_score`, `match_status`, `detected_strength`, `detected_unit`, `detected_form`, `raw_text`, `bbox_json` (`JSON`), `warnings_json` (`JSON`) |
| `prescription_review_audit` | `id` (`BIGINT`) | `prescription_id` → `prescriptions(id)`, `actor_user_id` → `users(id)` | `content_version`, `actor_role`, `decision`, `reason` |
| `carts` | `id` | `user_id` (`UNIQUE`) → `users(id)` (`CASCADE`) | Giỏ hàng 1-1 theo khách hàng |
| `cart_items` | `id` | `cart_id` → `carts(id)` (`CASCADE`), `medicine_id` → `medicines(id)` | `quantity`; `UNIQUE KEY uq_cart_medicine (cart_id, medicine_id)` |
| `orders` | `id` | `user_id` → `users(id)`, `prescription_id` (`UNIQUE`) → `prescriptions(id)` (`SET NULL`) | `status`, `total_amount`, `recipient_name`, `recipient_phone`, `shipping_address`, `issue_status`, `issue_report_text`, `issue_reported_at` |
| `order_items` | `id` | `order_id` → `orders(id)` (`CASCADE`), `medicine_id` → `medicines(id)` | `medicine_name`, `quantity`, `unit_price`, `total_price`, `unit_snapshot`, `classification_snapshot` |
| `payments` | `id` | `order_id` → `orders(id)` | `method` (`QR`, `COD`, `MOCK`), `amount`, `status`, `transaction_code` |

### 3.2. Trigger, Index đáng chú ý & Số liệu bản ghi

- **Triggers (2 triggers trên `medicines`):** `normalize_medicine_search_key` (`BEFORE INSERT`) và `normalize_medicine_search_key_update` (`BEFORE UPDATE`) tự động cập nhật `NEW.search_key = LOWER(TRIM(NEW.name))`.
- **Index đáng chú ý:**
  - `medicines`: `idx_medicines_category`, `idx_medicines_search_key`, `FULLTEXT KEY ft_medicines_name (name, generic_name, brand_name)`.
  - `orders` & `order_items`: `uq_orders_prescription (prescription_id)`, `idx_orders_user_status_created (user_id, status, created_at)`, `idx_orders_issue_status (issue_status)`, `idx_order_items_medicine_order (medicine_id, order_id)`.
  - `payments`: `idx_payments_order (order_id)`, `idx_payments_tx_code (transaction_code)`.
  - `prescription_review_audit`: `idx_review_audit_prescription (prescription_id, created_at)`.
- **Số liệu bản ghi thực tế (`ai_pharmacy`):**
  - `roles`: **3** · `users`: **3** · `medicine_categories`: **8** · `medicines`: **29** (17 `OTC` với `online_sale_allowed=1`, 12 `RX` với `online_sale_allowed=0`; 8 thuốc bật `purchase_limit_enabled=1`) · `inventory`: **29** · `carts`: **1** (`cart_items`: **0**).
  - Giao dịch trên DB live tại lần kiểm tra trước đó: `prescriptions`: **24**, `prescription_items`: **120**, `orders`: **10**, `order_items`: **18**, `payments`: **10**, `refresh_tokens`: **67** *(bản dump `db/ai_pharmacy_latest.sql` ghi nhận `prescriptions`: 18, `prescription_items`: 84, `orders`: 9, `order_items`: 17, `payments`: 8)*.
- **Giá trị Enum chính đang dùng (`backend/lib/src/models/enums.dart` & `db/schema.sql`):**
  - `orders.status`: `DRAFT`, `PENDING_PAYMENT`, `PENDING_CONFIRMATION`, `PREPARING`, `SHIPPING`, `DELIVERED`, `CANCELLED` *(Backend `OrderStatus.fromValue` ánh xạ thêm legacy `PAID`→`PENDING_CONFIRMATION`, `PROCESSING`→`PREPARING`, `COMPLETED`→`DELIVERED`)*.
  - `orders.issue_status`: `NONE`, `OPEN`, `RESOLVED`.
  - `payments.status`: `PENDING`, `SUCCESS`, `FAILED`.
  - `prescriptions.status`: `UPLOADED`, `PROCESSING`, `PROCESSED`, `CONFIRMED`, `FAILED`.
  - `prescription_items.status`: `MATCHED`, `PARTIAL_MATCH`, `NOT_FOUND`, `CONFIRMED`, `REJECTED` (`match_status`: `MATCHED`, `PARTIAL_MATCH`, `NOT_FOUND`).
  - `medicines.sale_classification`: `UNKNOWN`, `OTC`, `RX`.
  - `prescriptions.review_status`: `NOT_REQUIRED`, `PENDING_REVIEW`, `APPROVED`, `REJECTED`, `NEEDS_CLARIFICATION`.

---

## 4. Danh sách API & Phân quyền (`backend/` & `ai_service/`)

### 4.1. Bảng endpoint toàn hệ thống (`backend/routes/`)

| Method | Endpoint | Quyền | Mục đích ngắn gọn | File xử lý (`backend/routes/...`) |
|---|---|---|---|---|
| `GET` | `/` | Public | Thông tin tổng quan API và endpoint | `index.dart` |
| `GET` | `/health` | Public | Kiểm tra trạng thái Backend, MySQL (`SELECT DATABASE()`) & AI Service | `health.dart` |
| `GET` | `/files/medicines/{name}` | Public | Phục vụ file ảnh tĩnh sản phẩm thuốc từ `assets/medicines/` | `files/medicines/[name].dart` |
| `GET` | `/pay/qr/{code}` | Public | Trang HTML thanh toán QR công khai trên điện thoại | `pay/qr/[code]/index.dart` |
| `GET, POST` | `/pay/qr/{code}/confirm` | Public | Xác nhận thanh toán QR từ điện thoại (idempotent) | `pay/qr/[code]/confirm.dart` |
| `POST` | `/api/v1/auth/register` | Public | Đăng ký tài khoản `USER` mới | `api/v1/auth/register.dart` |
| `POST` | `/api/v1/auth/login` | Public | Đăng nhập, cấp access token (JWT) & refresh token | `api/v1/auth/login.dart` |
| `POST` | `/api/v1/auth/refresh` | Public | Đổi refresh token lấy access token mới | `api/v1/auth/refresh.dart` |
| `POST` | `/api/v1/auth/logout` | Auth | Thu hồi refresh token hiện tại | `api/v1/auth/logout.dart` |
| `GET, PATCH` | `/api/v1/auth/me` *(và alias `/api/v1/users/me`)* | Auth | Xem / cập nhật hồ sơ liên hệ mặc định (`full_name`, `phone`, `address`) | `api/v1/auth/me.dart`, `api/v1/users/me.dart` |
| `GET` | `/api/v1/medicines` | Public | Danh sách, tìm kiếm & lọc thuốc đang bán (`is_active = 1`) | `api/v1/medicines/index.dart` |
| `POST` | `/api/v1/medicines` | ADMIN | Tạo thuốc mới *(chia sẻ handler với `/admin/medicines`)* | `api/v1/medicines/index.dart` |
| `GET` | `/api/v1/medicines/suggestions` | Public | Gợi ý tìm kiếm tức thì (`?q=...&limit=6`) cho khách (`is_active = 1`) | `api/v1/medicines/suggestions.dart` |
| `GET` | `/api/v1/medicines/{id}` | Public | Xem chi tiết thuốc đang bán (`is_active = 1`) | `api/v1/medicines/[id]/index.dart` |
| `PUT, PATCH, DELETE` | `/api/v1/medicines/{id}` | ADMIN | Cập nhật hoặc ngừng bán/xóa thuốc | `api/v1/medicines/[id]/index.dart` |
| `GET` | `/api/v1/medicines/{id}/eligibility` | USER | Kiểm tra điều kiện mua & hạn mức rolling-window tham khảo | `api/v1/medicines/[id]/eligibility.dart` |
| `GET` | `/api/v1/categories` | Public | Danh sách danh mục thuốc | `api/v1/categories/index.dart` |
| `POST` | `/api/v1/categories` | ADMIN | Tạo danh mục mới | `api/v1/categories/index.dart` |
| `GET` | `/api/v1/categories/{id}` | Public | Chi tiết danh mục | `api/v1/categories/[id]/index.dart` |
| `PUT, DELETE` | `/api/v1/categories/{id}` | ADMIN | Cập nhật / xóa danh mục (chặn 409 nếu còn thuốc) | `api/v1/categories/[id]/index.dart` |
| `GET` | `/api/v1/inventory/{medicineId}` | Public | Xem tồn kho của 1 thuốc | `api/v1/inventory/[medicineId]/index.dart` |
| `PUT` | `/api/v1/inventory/{medicineId}` | ADMIN | Cập nhật số lượng tồn kho | `api/v1/inventory/[medicineId]/index.dart` |
| `GET, POST, DELETE` | `/api/v1/cart` | USER | Xem giỏ hàng, thêm item, xóa toàn bộ giỏ | `api/v1/cart/index.dart` |
| `POST` | `/api/v1/cart/items` | USER | Thêm thuốc vào giỏ hàng | `api/v1/cart/items/index.dart` |
| `PUT, DELETE` | `/api/v1/cart/items/{id}` | USER | Đổi số lượng hoặc xóa item khỏi giỏ | `api/v1/cart/items/[id].dart` |
| `GET, POST` | `/api/v1/orders` | USER | Danh sách đơn của tôi / tạo đơn từ giỏ (`QR` hoặc `COD`) | `api/v1/orders/index.dart` |
| `GET, PUT, DELETE` | `/api/v1/orders/{id}` | Auth | Xem đơn (`ADMIN` mọi đơn, `USER` đơn mình); `PUT` Admin đổi trạng thái hoặc User hủy; `DELETE` hủy đơn | `api/v1/orders/[id]/index.dart` |
| `POST` | `/api/v1/orders/{id}/checkout` | USER | Chốt phương thức `QR`/`COD` & người nhận cho đơn `DRAFT`/`PENDING_PAYMENT` | `api/v1/orders/[id]/checkout.dart` |
| `POST` | `/api/v1/orders/{id}/pay` | USER | Thanh toán trực tiếp/dự phòng qua API (`QR` hoặc `MOCK`) | `api/v1/orders/[id]/pay.dart` |
| `PATCH` | `/api/v1/orders/{id}/recipient` | USER | Cập nhật `recipient_name`, `recipient_phone`, `shipping_address` cho đơn `DRAFT` | `api/v1/orders/[id]/recipient.dart` |
| `POST` | `/api/v1/orders/{id}/report-issue` | USER | Gửi khiếu nại sự cố (`!`) khi đơn ở `DELIVERED` | `api/v1/orders/[id]/report-issue.dart` |
| `GET, POST` | `/api/v1/prescriptions` | USER | Danh sách đơn thuốc đã quét / Upload ảnh quét AI mới | `api/v1/prescriptions/index.dart` |
| `GET` | `/api/v1/prescriptions/{id}` | Auth | Kết quả scan, matching & gợi ý hoạt chất/quy đổi | `api/v1/prescriptions/[id]/index.dart` |
| `DELETE` | `/api/v1/prescriptions/{id}` | Auth | Trả `409 PRESCRIPTION_RETENTION_POLICY_REQUIRED` (khóa xóa lịch sử) | `api/v1/prescriptions/[id]/index.dart` |
| `GET` | `/api/v1/prescriptions/{id}/image` | Auth | Trả file ảnh đơn thuốc gốc (chặn `ADMIN`; chỉ `USER` chủ đơn hoặc `PHARMACIST`) | `api/v1/prescriptions/[id]/image.dart` |
| `POST` | `/api/v1/prescriptions/{id}/confirm` | USER | Xác nhận lựa chọn thuốc & số lượng trên Review (`Human-in-the-loop`) | `api/v1/prescriptions/[id]/confirm.dart` |
| `POST` | `/api/v1/prescriptions/{id}/create-order` | USER | Tạo đơn nháp `DRAFT` từ đơn thuốc đã xác nhận | `api/v1/prescriptions/[id]/create-order.dart` |
| `GET, POST` | `/api/v1/admin/medicines` | ADMIN | Quản trị danh sách (gồm cả `is_active = 0`) & tạo thuốc mới | `api/v1/admin/medicines/index.dart` |
| `GET, PUT, PATCH, DELETE` | `/api/v1/admin/medicines/{id}` | ADMIN | Chi tiết / sửa / ngừng bán hoặc xóa thuốc | `api/v1/admin/medicines/[id]/index.dart` |
| `POST` | `/api/v1/admin/medicines/upload-image` | ADMIN | Upload ảnh `.jpg`/`.jpeg`/`.png`/`.webp` vào `assets/medicines/` | `api/v1/admin/medicines/upload-image.dart` |
| `GET` | `/api/v1/admin/inventory` | ADMIN | Danh sách tồn kho (gồm thuốc ẩn & `image_url`, hỗ trợ tìm kiếm không dấu) | `api/v1/admin/inventory/index.dart` |
| `GET` | `/api/v1/admin/orders` | ADMIN | Toàn bộ đơn hàng (lọc `status`, `issue_status`, ưu tiên `issue_status='OPEN'` lên đầu) | `api/v1/admin/orders/index.dart` |
| `PUT` | `/api/v1/admin/orders/{id}/status` | ADMIN | Chuyển bước đơn hàng (`PENDING_CONFIRMATION → PREPARING → SHIPPING → DELIVERED`) | `api/v1/admin/orders/[id]/status.dart` |
| `PATCH` | `/api/v1/admin/orders/{id}/resolve-issue` | ADMIN | Đánh dấu sự cố từ `OPEN` → `RESOLVED` | `api/v1/admin/orders/[id]/resolve-issue.dart` |
| `GET` | `/api/v1/admin/prescriptions` | ADMIN | Xem danh sách kết quả & lỗi scan AI *(không xem ảnh gốc)* | `api/v1/admin/prescriptions/index.dart` |
| `GET` | `/api/v1/pharmacist/prescriptions` | PHARMACIST | Hàng đợi đơn chờ kiểm tra | `api/v1/pharmacist/prescriptions/index.dart` |
| `POST` | `/api/v1/pharmacist/prescriptions/{id}/review` | Deprecated | Luôn trả `410 REVIEW_WORKFLOW_RETIRED` (đã ngừng luồng dược sĩ duyệt cũ) | `api/v1/pharmacist/prescriptions/[id]/review.dart` |

*AI Service nội bộ (`ai_service/app/main.py`):* `GET /health`, `GET /v1/models`, `POST /ai/prescription/scan` (chỉ gọi nội bộ từ Backend, Frontend không gọi trực tiếp).

### 4.2. Cơ chế JWT, phân quyền & phục vụ file tĩnh

- **Xác thực JWT (`backend/lib/src/utils/jwt.dart`):** Ký/verify bằng `HS256` (`HMAC-SHA256` của package `crypto`), bắt buộc `alg == 'HS256'`, kiểm tra `iss` (`JWT_ISSUER`), `exp` (thời hạn token), `sub` (`userId` > 0) và `role`. Refresh token được lưu bản băm SHA-256 trong `refresh_tokens`.
- **Kiểm tra quyền (`backend/lib/src/middleware/context.dart`):**
  - `requireAuth()`: đọc `Authorization: Bearer <token>`, verify JWT và kiểm tra tài khoản trong DB còn `is_active = 1`.
  - `requireAdmin()`: kiểm tra `UserRole.fromValue(claims.role).canManage` (chỉ `ADMIN == true`).
  - `requireCustomer()`: chỉ cho phép role `USER`; `requirePharmacist()`: chỉ cho phép role `PHARMACIST`.
- **Phục vụ file tĩnh:**
  - Ảnh sản phẩm `GET /files/medicines/{name}` (`routes/files/medicines/[name].dart`): công khai, lọc tên file theo regex `^[a-zA-Z0-9._-]+$` và `path.isWithin`, đọc từ `backend/assets/medicines/`, cache 24h (`max-age=86400`).
  - Ảnh đơn thuốc gốc `GET /api/v1/prescriptions/{id}/image` (`routes/api/v1/prescriptions/[id]/image.dart`): riêng tư (`Cache-Control: private, no-store`), chặn `ADMIN` (`403`), chỉ cho `PHARMACIST` hoặc `USER` chủ đơn; đọc từ `config.uploadDir` (`storage/prescriptions/`).

---

## 5. Chi tiết logic các luồng cốt lõi

### 5.1. Luồng AI & OCR (`ai_service/` & `PrescriptionService`)

1. **Upload & lưu ảnh (`routes/api/v1/prescriptions/index.dart`):** Nhận multipart `image`, lưu xuống `storage/prescriptions/`, tạo bản ghi `prescriptions`, gọi `POST /ai/prescription/scan` với `MAX_IMAGE_MB = 8`, `MAX_CONCURRENT_SCANS = 2`, `SCAN_TIMEOUT_SECONDS = 30`.
2. **Tiền xử lý & Phát hiện vùng (`ai_service/app/engines.py`):**
   - `load_image`: đọc ảnh đầy đủ độ phân giải, xoay đúng chiều EXIF (`ImageOps.exif_transpose`), chuyển `RGB`.
   - `auto_crop_document`: chỉ kích hoạt khi vùng giấy/chữ chiếm `12%–80%` ảnh (không ảnh hưởng ảnh scan tràn viền), dùng `MORPH_BLACKHAT` + gradient ngang `Sobel` để cắt sát tờ đơn và `_expand_paper_margin` đệm lề.
   - `_normalize_document_for_yolo`: chỉ chạy CLAHE nhẹ (`clipLimit=1.3`) khi độ sáng trung vị `gray < 105`.
   - **YOLOv8n (`ai_service/models/yolov8n_medicine.pt`):** chạy `predict` với **`conf = 0.15`**, **`iou = 0.45`**, loại bỏ box quá thấp (`< MIN_CROP_HEIGHT = 12px`) và box con lồng nhau (`intersection / min_area >= 0.65` hoặc trùng chiều ngang/dọc `>= 0.70 / 0.72`). Sau đó `deskew_for_boxes` nắn nghiêng (`±5°`) trên vùng chứa box.
3. **Tách dòng & VietOCR (`engines.py`, `pipeline.py`):**
   - Mỗi box crop qua `segment_row_lines`: ước lượng nền cục bộ bằng `MORPH_CLOSE (25×15)`, tách cột theo trục X trước rồi tách dòng theo trục Y (bỏ đường kẻ bảng mảnh), sau đó `split_wide_ocr_span`.
   - Gom tất cả mảnh chữ toàn ảnh thành từng bucket tỷ lệ khung hình gần nhau (`<= 8` mảnh/lượt) đưa vào **`VietOCR`** (`ai_service/models/vietocr/{config.yml, weights.pth}`, `image_max_width >= 1024`, chạy CPU). Nếu thiếu VietOCR tự fallback sang RapidOCR / EasyOCR.
4. **Hậu xử lý, Lọc hành chính & Parsing (`ai_service/app/parsing.py`):**
   - Chặn ảo giác OCR (`sanitize_ocr_text`, `_is_ocr_hallucination`): loại token lặp `0` (`0{5,}`, chuỗi `0{4,}`), ký tự lặp `>= 7` lần, dãy `>= 9` chữ số không gắn đơn vị liều.
   - **Section Anchoring (`filter_section_boxes`, `filter_section_lines`):** bỏ mọi box phía trên mốc tiêu đề `Thuốc điều trị` (`_SECTION_START_ANCHOR_RE`) và bỏ phần từ chân trang (`lời dặn`, `khám lại`, `bác sĩ / y sĩ`, `tổng đài`, `vì sự an toàn`) trở xuống.
   - **Blacklist hành chính (`is_non_medicine_line`, `_ADMIN_BLACKLIST_RE`):** loại bỏ `dia chi`, `chan doan`, `ho ten`, `benh nhan`, `cmnd`, `cccd`, `can cuoc`, `dien thoai`, `gioi tinh`, `can nang`, `mau so`, `ma don`, `so phieu`, `benh vien`, `tuoi ...`, v.v.
   - **Parse mục thuốc (`parse_medicine_row`):** bỏ mảnh hướng dẫn bị cắt dính từ dòng trên nếu dòng sau bắt đầu bằng STT (`1/`, `2/`, `Q/`, `G'`), cắt đuôi hướng dẫn (`_strip_usage_tail`), tách hàm lượng dính chữ, tách SL + đơn vị (`x 10 ống`, `SL: 20`, `20 viên`...). Nếu thiếu số lượng cấp phát thì giữ **`quantity = null`, `unit = null`**, gắn cảnh báo **`QUANTITY_UNCERTAIN`** (tuyệt đối không đoán).
5. **Lọc lại, Khử trùng & Đối chiếu kho ở Backend (`prescription_service.dart`, `medicine_matcher.dart`):**
   - Backend chạy lại `filterNonMedicineDetections` (lọc lần 2 cùng quy tắc section anchoring + blacklist) và `_areDuplicateScanEntries` (gộp dòng trùng cùng STT, cùng `medicineId` khớp, hoặc chồng lấp dọc `bbox` + độ tương đồng tên), giữ bản ghi có `_scoreScanEntryRichness` cao nhất.
   - **Matching (`rankCandidates`):**
     - Khi danh mục `<= 500` thuốc `is_active = 1`, nạp toàn bộ danh sách để chấm điểm (tránh rớt ứng viên khi OCR nhiễu `+` → `%`); nếu > 500 mới lọc SQL theo từ khóa (`extractSearchKeywords` / `expandSearchTerms`).
     - Điểm tên trực tiếp (`score`): `1.0` nếu trùng khít sau chuẩn hóa; `0.93` nếu chuỗi này chứa chuỗi kia; ngược lại `0.5*Jaccard + 0.3*Bigram + 0.2*Levenshtein`. Trọng số kết hợp: `0.35*generic + 0.30*name + 0.20*dosage + 0.15*brand` (nếu `nameScore >= 0.85` và lớn hơn điểm có trọng số thì giữ `nameScore`). Lệch hàm lượng hạ tối đa về `0.78`, lệch dạng bào chế hạ về `0.84`.
     - **Ngưỡng phân loại:**
       - `score >= 0.90` (`kMatchedThreshold`) và **không** lệch đơn vị → **`MATCHED`** (gán `medicine_id`).
       - `0.70 <= score < 0.90` (`kPartialMatchThreshold`), hoặc `score >= 0.90` nhưng **lệch đơn vị (`unitMismatch = true`)** → **`PARTIAL_MATCH`** (`medicine_id = NULL` nếu lệch đơn vị để user xác nhận tay trong `suggestions`).
       - `score < 0.70` → **`NOT_FOUND`**. Nếu `extractIngredients` + `compareIngredients` (đồng nghĩa Việt–Anh + Levenshtein `>= 0.70` cho token hoạt chất `>= 7` ký tự) tìm thấy thuốc trùng/tương đồng hoạt chất, hệ thống giữ trạng thái `NOT_FOUND` nhưng trả mảng `alternatives` gắn **`SAME_INGREDIENT`** (*"Cùng hoạt chất"*) hoặc **`PARTIAL_INGREDIENT`** (*"Tương tự thành phần (Trùng X/Y hoạt chất)"*) kèm `kIngredientSafetyNotice`.
   - **Quy đổi đơn vị `ceil` (`computeSuggestedConvertedQuantity`):** khi đơn kê khác nhóm đơn vị bán (VD: `Viên`/`Gói`/`Ống` so với `Hộp`/`Tuýp`), Backend tính:
     - `Viên`, `Gói`, `Ống` → `(detectedQuantity / units_per_pack).ceil()` (tối thiểu `1`).
     - `Vỉ` → `(detectedQuantity / blisters_per_pack).ceil()` (tối thiểu `1`).
     - Thiếu hệ số quy cách → mặc định đề xuất `1`.

### 5.2. Luồng mua hàng, đơn hàng 4 bước & báo cáo sự cố

- **Tạo đơn & Thanh toán:**
  - Từ giỏ (`POST /api/v1/orders`) hoặc từ đơn thuốc AI (`confirm` → `create-order` tạo `DRAFT` → `checkout` chọn `QR` / `COD`):
  - **Nhánh `COD`:** Kiểm tra tồn kho & `PurchasePolicy.ensure` trong transaction (`FOR UPDATE`), **trừ `inventory.quantity` ngay lúc đặt**, tạo `payments (method='COD', status='PENDING')`, đặt `orders.status = PENDING_CONFIRMATION`. Nếu hủy đơn khi còn ở `PENDING_CONFIRMATION` → **cộng hoàn tồn kho** và đổi `payments.status = FAILED`. Khi Admin chuyển tới **`DELIVERED`** → tự động chốt `payments.status = 'SUCCESS'`.
  - **Nhánh `QR`:** Tạo đơn ở `PENDING_PAYMENT` (**chưa** trừ kho), tạo/tái sử dụng `payments (method='QR', status='PENDING')`. Chỉ khi khách xác nhận QR trên điện thoại hoặc nút dự phòng → `_completePendingPaymentInTx` mới kiểm tra lại giá/tồn kho/policy, **trừ `inventory.quantity`**, cập nhật `payments.status = 'SUCCESS'` và chuyển đơn sang `PENDING_CONFIRMATION`.
- **Chuyển trạng thái 4 bước kiểu Shopee (`OrderService.updateStatus`):**
  `PENDING_CONFIRMATION` *(Chờ xác nhận)* → `PREPARING` *(Chờ lấy hàng)* → `SHIPPING` *(Chờ giao hàng)* → `DELIVERED` *(Đã giao)*. Chỉ đi tuần tự từng bước qua `PUT /api/v1/admin/orders/{id}/status`.
- **Báo cáo sự cố (`!`):**
  - Khách bấm icon `!` trên đơn **`DELIVERED`** (`POST /api/v1/orders/{id}/report-issue`) → `issue_status = 'OPEN'`, lưu `issue_report_text` và `issue_reported_at`.
  - Admin xem cảnh báo đỏ (đơn `OPEN` được sort lên đầu danh sách `admin/orders`), xử lý xong bấm `PATCH /api/v1/admin/orders/{id}/resolve-issue` → `issue_status = 'RESOLVED'`.
- **Thông tin người nhận từng đơn (`orders.recipient_name`, `recipient_phone`, `shipping_address`):**
  - Khi tạo/checkout đơn, nếu người dùng không truyền hoặc để trống trường nào thì `_resolveRecipient` tự fallback sang hồ sơ mặc định trong `users`. Chỉnh sửa người nhận ở Giỏ hàng / `PATCH /api/v1/orders/{id}/recipient` (cho đơn `DRAFT`) chỉ lưu lên bảng `orders`, **không** làm thay đổi địa chỉ mặc định của tài khoản trong `users`.

### 5.3. Luồng tạo mã QR & thanh toán di động LAN

- **Dò IP LAN (`backend/lib/src/utils/network.dart`):** `resolveQrBaseUrl` ưu tiên `PUBLIC_BASE_URL` nếu không phải loopback (`localhost`/`127.0.0.1`); nếu trống hoặc là loopback thì gọi `detectLanIpv4()` quét các card mạng IPv4 khả dụng, bỏ adapter ảo (`docker`, `br-`, `veth`, `virbr`, `vmnet`, `vbox`, `tun`, `tap`, `lo`), ưu tiên Wi-Fi (`wl*`, `wifi*`, `wlan*`) hơn Ethernet và ưu tiên dải `192.168.x.x` > `10.x.x.x` > `172.16-31.x.x`.
- **Format mã & URL:** `transaction_code` tạo theo dạng `<METHOD><orderId>_<epochMs><rand4digits>` (VD: `QR12_...` hoặc `COD12_...`). URL nhúng vào mã QR: `http://<LAN_IP>:<PORT>/pay/qr/<transaction_code>` (`buildQrPaymentUrl`).
- **Polling & Xác nhận dự phòng (`app/lib/features/order/widgets/payment_widgets.dart`):** `_QrPaymentDialog` dựng mã QR bằng `qr_flutter` và chạy `Timer.periodic(const Duration(seconds: 2))` gọi `GET /api/v1/orders/{id}` kiểm tra trạng thái để tự đóng dialog khi điện thoại bấm xác nhận `POST /pay/qr/{code}/confirm`. Trên Web/desktop có nút dự phòng **"Xác nhận đã chuyển khoản (Demo)"** gọi `POST /api/v1/orders/{id}/pay` (`method: 'QR'`).
- **Khác biệt `adb reverse` USB vs chung Wi-Fi:**
  - Nếu dùng app Flutter trên Android cắm dây USB qua `adb reverse tcp:8081 tcp:8081` với `--dart-define=API_BASE_URL=http://127.0.0.1:8081`, app giao tiếp Backend bình thường; **nhưng** mã QR mặc định Backend sinh ra mang `http://<LAN_IP>:8081/pay/qr/...` — nếu điện thoại không kết nối cùng mạng Wi-Fi/Hotspot với máy tính, camera điện thoại mở URL `<LAN_IP>` sẽ không truy cập được.
  - Khi máy tính và điện thoại dùng **chung Wi-Fi** (hoặc bắt **Wi-Fi hotspot phát từ điện thoại**), `detectLanIpv4()` lấy đúng IP Wi-Fi của máy tính nên camera điện thoại quét QR mở thẳng trang `/pay/qr/{code}` qua LAN; nếu truy cập cả app Flutter từ điện thoại qua Wi-Fi cũng cần build với `API_BASE_URL=http://<LAN_IP>:8081`.

### 5.4. Bản đồ file chính để khoanh vùng nhanh khi có lỗi

| Nhóm lỗi thường gặp | File cần mở kiểm tra theo lớp |
|---|---|
| **AI đọc sót, cắt nhầm tiêu đề hoặc dính chữ hướng dẫn** | `ai_service/app/engines.py` (`auto_crop_document`, `detect_rows`, `segment_row_lines`, `VietOcrEngine`) · `ai_service/app/parsing.py` (`filter_section_boxes`, `_ADMIN_BLACKLIST_RE`, `sanitize_ocr_text`, `parse_medicine_row`) · `ai_service/app/pipeline.py` · `backend/lib/src/services/prescription_service.dart` (`filterNonMedicineDetections`, `_areDuplicateScanEntries`) |
| **Sai khớp thuốc, gợi ý hoạt chất hoặc sai quy đổi sang Hộp** | `backend/lib/src/utils/medicine_matcher.dart` (`score`, `extractIngredients`, `compareIngredients`, `computeSuggestedConvertedQuantity`) · `backend/lib/src/services/prescription_service.dart` (`_loadCandidates`, `rankCandidates`, `_itemsOf`) · `app/lib/features/prescription/providers/prescription_provider.dart` (`_buildConversionNotice`) · `app/lib/features/prescription/screens/review_screen.dart` |
| **Lỗi ảnh sản phẩm / upload ảnh Admin** | `backend/routes/files/medicines/[name].dart` · `backend/routes/api/v1/admin/medicines/upload-image.dart` · `backend/lib/src/utils/upload.dart` · `app/lib/core/config/app_config.dart` (`resolveImageUrl`) · `app/lib/shared/widgets/common_widgets.dart` (`MedicineThumbnail`) · `app/lib/features/admin/admin_screen.dart` (`_MedicineFormDialog`) |
| **Lỗi mã QR thanh toán LAN hoặc không tự đóng dialog** | `backend/lib/src/utils/network.dart` (`detectLanIpv4`, `resolveQrBaseUrl`) · `backend/routes/pay/qr/[code]/index.dart` & `confirm.dart` · `backend/lib/src/utils/qr_payment_html.dart` · `backend/lib/src/services/order_service.dart` (`checkoutDraft`, `payQrByCode`) · `app/lib/features/order/widgets/payment_widgets.dart` (`_QrPaymentDialog`) |
| **Lỗi tìm kiếm / gợi ý không dấu** | `backend/lib/src/utils/text_normalizer.dart` · `backend/lib/src/repositories/medicine_repository.dart` (`_buildSearchFilterAndOrder`, `list`, `listInventory`) · `backend/routes/api/v1/medicines/suggestions.dart` · `app/lib/shared/widgets/medicine_search_bar.dart` |
| **Lệch schema / thiếu dữ liệu DB** | `db/schema.sql` · `db/migrations/002..009` · `db/seed.sql` · `db/ai_pharmacy_latest.sql` · `backend/lib/src/config/app_config.dart` |

---

## 6. Kịch bản demo, Giới hạn kỹ thuật & Tài khoản test

### 6.1. Các điểm đang mô phỏng / giới hạn kỹ thuật hiện hành

- **Chế độ bán thuốc Demo cho phép mua cả thuốc kê đơn (`Rx`):**
  - Ở Backend `PurchasePolicy.ensure` (`backend/lib/src/services/purchase_policy.dart:127`), hệ thống bỏ qua bước chặn `sale_classification` (`OTC`/`RX`/`UNKNOWN`) — chỉ cần thuốc `is_active = 1`, còn đủ `inventory.quantity` và không vượt giới hạn mua chu kỳ (`purchase_limit_enabled`) là cho phép đặt mua trực tuyến.
  - Ở Flutter `app/lib/shared/models/models.dart:11-15`, `_canPurchaseClassificationOnline` trả về `stock > 0` cho mọi phân loại. Lưu ý: quy tắc ở route tạo/sửa thuốc `medicine_routes.dart` (`online_sale_allowed = true` chỉ hợp lệ khi `OTC`) và nhãn cảnh báo `Rx` trên UI vẫn được giữ nguyên.
- **Thanh toán QR / COD giả lập:** Cổng `/pay/qr/{code}` là trang HTML nội bộ xác nhận giả lập qua mạng LAN, không kết nối ngân hàng hay ví điện tử thật; nút dự phòng trên Web (`'Xác nhận đã chuyển khoản (Demo)'`) vẫn giữ chữ `(Demo)` để demo khi không tiện quét bằng điện thoại.
- **Dữ liệu danh mục & AI:** Danh mục gồm 29 thuốc mẫu/bổ sung demo; ảnh một số thuốc được chuẩn hóa local (trong đó ID 13 `Paracetamol Sirup 60ml` dùng ảnh vector dự phòng `med_13_paracetamol_sirup.png`, ID 30 `VertiCare 500mg` là ảnh studio minh họa). AI chạy VietOCR trên CPU (~5–27s tùy độ phức tạp/kích thước ảnh). Lưu ý: file `dataIMGTest/HUONG_DAN_DEMO.md` (viết ngày 12/12) còn mô tả quy tắc chặn `Rx` cũ trước khi bật chế độ mở bán demo và chưa cập nhật bộ 5 thuốc mới ngày 17/12.

### 6.2. Tài khoản mẫu (không ghi mật khẩu)

- File seed định nghĩa tài khoản và mật khẩu thử nghiệm: [db/seed.sql](file:///home/dat/Documents/TestDANC/flashflow/db/seed.sql), [db/seed_passwords.sql](file:///home/dat/Documents/TestDANC/flashflow/db/seed_passwords.sql), [db/setup.sh](file:///home/dat/Documents/TestDANC/flashflow/db/setup.sh).
- 3 tài khoản mặc định:
  - `admin@aipharmacy.vn` — vai trò **`ADMIN`** (quản trị thuốc, upload ảnh, danh mục, tồn kho, xử lý đơn hàng & sự cố).
  - `user@aipharmacy.vn` — vai trò **`USER`** (khách hàng demo mua hàng, quét đơn thuốc AI, QR/COD, báo cáo sự cố).
  - `pharmacist@aipharmacy.vn` — vai trò **`PHARMACIST`** (quyền xem ảnh đơn thuốc gốc & hàng đợi cũ; luồng duyệt lâm sàng đã `410 RETIRED` theo V5).

### 6.3. Kết quả kiểm thử tự động gần nhất

| Bộ kiểm thử | Phạm vi & điều kiện chạy | Kết quả ghi nhận | Nguồn xác minh |
|---|---|---|---|
| **AI Service (`pytest`)** | `.venv/bin/python -m pytest tests -q -o addopts=''` *(chạy trực tiếp lúc 16:29 ngày 17/12/2026)* | **77 passed, 5 warnings** (`43.93s`) | Chạy trực tiếp trong phiên (`task-5907`) |
| **Core Backend (`dart analyze` + `dart test`)** | `dart analyze lib test routes` & `MYSQL_DATABASE=ai_pharmacy_test V5_DB_INTEGRATION=1 dart test -r expanded` *(chạy lúc 13:08 ngày 17/12/2026 sau các sửa đổi code cuối; sau đó chỉ thêm 5 file ảnh & SQL seed lúc 13:21)* | `dart analyze`: **193 lint info** (0 lỗi build) · `dart test`: **73 passed** (`0` skipped) · `dart_frog build`: thành công | Nhật ký chạy thật `task-5542.log` *(không chạy lại trực tiếp ở bước snapshot do SDK `/home/dat/flutter` nằm ngoài sandbox)* |
| **Frontend (`flutter analyze` + `flutter test`)** | `flutter analyze` & `flutter test -r expanded` *(chạy lúc 13:08 ngày 17/12/2026 trên widget/unit test với mock API client; sau đó đã `flutter build web` sạch lúc 13:09–13:10 tại `task-5564`)* | `flutter analyze`: **No issues found!** (`5.9s`) · `flutter test`: **58 passed** (`widget_test.dart`) · Web build: thành công | Nhật ký chạy thật `task-5543.log` & `task-5564` *(chưa chạy lại trực tiếp sau bước snapshot vì Flutter SDK ngoài sandbox)* |

---

## 7. Kiểm tra an toàn trước khi đẩy GitHub

| Hạng mục kiểm tra | Trạng thái git / gitignore | Đánh giá & hành động khuyến nghị trước khi `git push` |
|---|---|---|
| **Ảnh đơn thuốc upload thực tế (`backend/storage/prescriptions/`)** | **70 file** nằm trong thư mục local `backend/storage/prescriptions/` (trong đó có các ảnh chụp đơn bệnh viện thực tế dạng `1797...jpg` chứa họ tên/địa chỉ bệnh nhân). Đã bị chặn bởi `.gitignore` (`backend/storage/`). | **An toàn khi `git push`** nhờ `.gitignore`, tuyệt đối **không** dùng `git add -f` lên `backend/storage/` và nên xóa/ẩn ảnh thật nếu bàn giao bản nén ZIP cả thư mục nguồn. |
| **Bộ ảnh demo (`dataIMGTest/`)** | Đang được theo dõi trên Git (6 file: `01..05_*.jpg`, `HUONG_DAN_DEMO.md`). Đã kiểm tra trực quan toàn bộ 5 ảnh: tất cả đều là đơn thuốc **giả lập tổng hợp (synthetic)** từ `synthetic.py`, tên bệnh nhân/bác sĩ là tên mẫu giả định. | Có thể giữ trên Git để demo, **không** chép ảnh đơn bệnh viện thật vào `dataIMGTest/`. |
| **File cấu hình `.env` & biến bí mật** | `backend/.env` tồn tại local (`-rw-------`), **đã bị `.gitignore` chặn**. Chỉ `backend/.env.example` (giá trị mẫu placeholder) được theo dõi trên Git. Quét toàn bộ file theo dõi không thấy private key, JWT token hay API key lộ. | **An toàn**, giữ nguyên `backend/.env` ngoài Git. |
| **File SQL seed chứa hash mật khẩu test** | `db/seed.sql`, `db/seed_passwords.sql`, `db/setup.sh`, `db/ai_pharmacy_latest.sql` được theo dõi/cập nhật trong repo có chứa PBKDF2 hash của tài khoản test nội bộ (phục vụ dựng môi trường dev). | Chấp nhận cho môi trường đồ án local; bắt buộc đổi toàn bộ mật khẩu tài khoản mặc định trước khi triển khai thực tế (`db/seed_passwords.sql` đã ghi cảnh báo). |
| **File rác debug OCR / session / log / build / model nặng** | - Không phát hiện file ảnh hay log rác `*debug_ocr*` / `*ocr_crop*` còn sót.<br>- `ai_service/:memory:.ses` (file session tạm `*.ses`), `ai_service/models/`, `ai_service/data/`, `.logs/`, `.run/`, `.local/` đều đã được `.gitignore` bỏ qua.<br>- `ai_service/runs/detect/val`..`val-6` chỉ là các thư mục rỗng.<br>- `backend/assets/medicines/` có 52 file ảnh sản phẩm sạch (`<= 283 KB/file`), gồm cả 24 file `med_*.png` cũ, 23 file `real_*.jpg` và 5 file ảnh mới chưa commit. | **Sạch sẽ** để chuẩn bị commit. Trước khi `git add`, kiểm tra lại thay đổi chưa commit (`24 M + 11 ??`), đặc biệt đối chiếu xem có cần commit nguyên bản `db/ai_pharmacy_latest.sql` hiện tại hay xuất lại bản sạch không có dữ liệu đơn quét thử. |
