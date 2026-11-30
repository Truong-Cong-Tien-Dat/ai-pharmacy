# AI Pharmacy

Ứng dụng bán thuốc đa nền tảng (Android / iOS / Web) tích hợp **AI nhận diện đơn thuốc**.

Người dùng chụp hoặc tải ảnh đơn thuốc → AI đọc tên thuốc và số lượng → backend đối chiếu
với kho thuốc → người dùng kiểm tra, chỉnh sửa → tạo đơn hàng → thanh toán.

> Nguyên tắc cốt lõi của hệ thống (mục 63 tài liệu kiến trúc):
> **AI chỉ đọc đơn thuốc. Backend quyết định thuốc bán. Người dùng xác nhận cuối cùng.**

---

## 1. Kiến trúc

```
┌──────────────────────────────┐
│  Flutter (Android/iOS/Web)   │
│  - Xác thựp                   │
│  - Danh mục, tìm kiếm thuốc   │
│  - Giỏ hàng, đơn hàng         │
│  - Quét & xác nhận đơn thuốc  │
└──────────────┬───────────────┘
               │ REST API
               ▼
┌──────────────────────────────┐
│  Core Backend (Dart Frog)    │
│  - Auth (JWT)                │
│  - Medicine / Inventory       │
│  - Cart / Order / Payment     │
│  - Prescription              │
│  - Medicine Matching          │  ← backend tự chấm điểm
└──────┬────────────────┬──────┘
       │                │
       ▼                ▼
┌──────────────┐  ┌─────────────────────┐
│    MySQL     │  │ AI Service          │
│  10 bảng     │  │ Python + FastAPI    │
│              │  │ YOLOv8 → VietOCR    │
└──────────────┘  └─────────────────────┘
```

Frontend **không** kết nối MySQL. AI service luôn nằm sau backend.

---

## 2. Cấu trúc thư mục

```
.
├── db/                     # Database
│   ├── schema.sql          # 10 bảng (mục 15-28)
│   ├── seed.sql            # Dữ liệu mẫu: 24 thuốc, 8 danh mục
│   ├── seed_passwords.sql  # Hash mật khẩu (sinh tự động)
│   └── setup.sh            # Script tạo DB + user + nạp dữ liệu
│
├── backend/                # Core Backend — Dart Frog
│   ├── main.dart           # build() + middleware
│   ├── lib/src/
│   │   ├── config/         # Đọc .env
│   │   ├── db/             # Connection + transaction
│   │   ├── models/         # Model & enum
│   │   ├── repositories/   # Truy vấn DB
│   │   ├── services/       # Nghiệp vụ
│   │   ├── middleware/     # Inject dependency + auth
│   │   └── utils/          # Password, JWT, matching, upload
│   ├── routes/api/v1/      # REST endpoints
│   └── tool/               # Sinh hash mật khẩu
│
├── ai_service/             # AI Microservice — Python FastAPI
│   ├── app/
│   │   ├── main.py         # Endpoint /ai/prescription/scan
│   │   ├── pipeline.py     # YOLO → OCR → JSON
│   │   ├── engines.py      # YoloDetector, VietOcr, EasyOcr
│   │   ├── parsing.py      # Tách tên thuốc + số lượng
│   │   └── synthetic.py    # Sinh dataset đơn thuốc giả
│   └── tests/
│
└── app/                    # Flutter app
    └── lib/
        ├── core/           # api, config, storage, theme, utils
        ├── features/       # auth, home, medicine, cart, order,
        │                   # prescription, profile, admin
        └── shared/         # models, services, widgets
```

---

## 3. Yêu cầu hệ thống

| Thành phần | Phiên bản | Ghi chú |
|---|---|---|
| Flutter | 3.35+ | Dart 3.13+ |
| Dart | 3.13+ | Đi kèm Flutter |
| MySQL | 8.0+ | Hoặc MariaDB 10.6+. Driver: `mysql_dart` — xem ghi chú bên dưới |
| Python | 3.10+ | Cho AI service |

Kiểm tra nhanh:

```bash
flutter --version
dart --version
mysql --version
python3 --version
```

### Về driver MySQL

Backend dùng gói `mysql_dart`, **không** dùng `mysql1`. Với MySQL 8.0.46,
`mysql1` trả về **số dòng sai** — kết quả của câu trước lấn sang câu sau (một
`COUNT(*)` trả 0 dòng), và prepared statement ném `RangeError` trong
`PrepareOkPacket`, làm `POST /orders` sập. Cả hai đều tái hiện được với
`./scripts/repro_orders.sh`.

Nếu sau này đổi driver, hãy kiểm tra lại bằng `./scripts/smoke_test.sh` — nó
bắt được loại lỗi "sai số dòng" này vì đối chiếu giá trị thật chứ không chỉ mã
HTTP.
```

---

## 4. Cài đặt

### Bước 1 — Database

Script tự tạo database, user riêng cho ứng dụng và nạp dữ liệu mẫu:

```bash
sudo ./db/setup.sh
```

Nhập `sudo` vì cần quyền tạo database và user. Nếu MySQL root có mật khẩu:

```bash
MYSQL_ROOT_PASSWORD=mat_khau_root sudo -E ./db/setup.sh
```

**Script xoá và tạo lại database mỗi lần chạy.** Đây là hành vi cố ý: giữ
dữ liệu cũ khiến `seed.sql` không còn là nguồn sự thật duy nhất — id trùng
bản ghi cũ sẽ bị `ON DUPLICATE KEY UPDATE` ghi đè, làm lệch dữ liệu và hỏng
khóa ngoại. Nhờ xoá sạch, mỗi lần chạy cho kết quả giống hệt nhau.

Nếu cần giữ dữ liệu (chỉ tạo bảng còn thiếu):

```bash
sudo -E KEEP_DATA=1 ./db/setup.sh
```

**Mật khẩu cho user ứng dụng** (`aipharmacy`) được sinh ngẫu nhiên: 20 ký tự gồm
chữ hoa + chữ thường + số + ký tự đặc biệt, đáp ứng chính sách
`validate_password` của MySQL. Script in ra mật khẩu và ghi vào
`backend/.env`.

Nếu muốn tự chọn:

```bash
sudo -E APP_DB_PASSWORD='MatKhauCuaBan_2026!' ./db/setup.sh
```

Mật khẩu tự chọn phải có ít nhất 12 ký tự, đủ 4 loại ký tự, và không chứa
từ bị cấm (`password`, `admin`, `root`, `mysql`, `aipharmacy`).

Tài khoản demo (mật khẩu: `Password123`):

| Tài khoản | Vai trò |
|---|---|
| `admin@aipharmacy.vn` | Quản trị viên |
| `pharmacist@aipharmacy.vn` | Dược sĩ |
| `user@aipharmacy.vn` | Khách hàng |

Script kiểm tra lại bằng chính user ứng dụng để chắc chắn đăng nhập được và
thấy database — báo ngay nếu cấp quyền sai.

### Bước 2 — AI Service

```bash
cd ai_service

# Nên dùng virtualenv riêng
python3 -m venv .venv
source .venv/bin/activate

pip install -r requirements.txt

# (Tuỳ chọn) Cài model AI thật — xem mục 8
pip install -r requirements-ai.txt

uvicorn app.main:app --reload --port 8000
```

> **Không có model cũng chạy được.** Service tự phát hiện thiếu model và dùng đường
> OCR thay thế, rồi ghi engine đã dùng trong response.

Kiểm tra: `curl http://localhost:8000/health`

### Bước 3 — Backend

```bash
cd backend

dart pub get

# Chạy dev server (tự reload)
dart_frog dev
```

Nếu chưa cài `dart_frog_cli`:

```bash
dart pub global activate dart_frog_cli
export PATH="$PATH:$HOME/.pub-cache/bin"
```

Kiểm tra: `curl http://localhost:8080/health`

### Bước 4 — Flutter app

```bash
cd app
flutter pub get
flutter run
```

**Địa chỉ API phụ thuộc nền tảng:**

| Nền tảng | Lệnh chạy |
|---|---|
| Android emulator | `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080` |
| iOS simulator | `flutter run` (mặc định `localhost`) |
| Web | `flutter run -d chrome` |
| Thiết bị thật | `flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8080` |

> Android emulator không hiểu `localhost` — `10.0.2.2` là alias trỏ về máy host.

**Quyền trên mobile:**

- Android: `INTERNET` và camera đã khai báo sẵn trong `AndroidManifest.xml`.
- iOS: phải thêm `NSAppTransportSecurity`, `NSCameraUsageDescription`,
  `NSPhotoLibraryUsageDescription` vào `ios/Runner/Info.plist` — xem `app/ios/SETUP.md`.

---

## 5. Chạy nhanh bằng một lệnh

```bash
./scripts/dev.sh          # Chạy AI service + backend cùng lúc
./scripts/dev.sh status   # Xem service nào đang chạy
./scripts/dev.sh stop     # Dừng tất cả
./scripts/dev.sh logs     # Xem log (đuôi -f)
```

`dev.sh` chỉ in "Đã khởi động" khi **cả hai** service đều mở cổng và tự báo
`healthy` qua `/health`. Nếu cổng bị chiếm, service không lên, hoặc `/health`
không khoẽ, nó in nguyên nhân, dừng phần đã chạy và trả mã lỗi khác 0.

### Kiểm thử

```bash
./scripts/smoke_test.sh     # Luồng thật: đăng nhập → giỏ → đặt đơn → thanh toán
./scripts/load_test.sh 20   # Đo độ trễ và tải DB
./scripts/repro_orders.sh   # Dựng lại lỗi đặt đơn, in log và trạng thái DB
```

`smoke_test.sh` cần service đang chạy. Nó kiểm tra tìm kiếm thuốc, kiểu dữ
liệu cột NULL, vòng đời giỏ, tạo đơn, thanh toán, **thanh toán hai lần bị
từ chối mà không trừ kho trùng**, và thiếu kho.

### Hiệu năng

Đo trên máy dev (24 thuốc trong danh mục, xen kẽ đọc danh sách thuốc và giỏ
hàng):

| Số request đồng thời | Throughput | Độ trễ trung vị | p95 |
|---|---|---|---|
| 10 | 156 req/s | 42 ms | 351 ms |
| 20 | 200 req/s | 60 ms | 577 ms |

Throughput tăng gần tuyến tính nên chưa gặp nút thắt, nhưng độ trễ p95 tăng
theo số request đồng thời — đúng dấu hiệu của việc mọi truy vấn đi qua **một**
hàng đợi tuần tự trên **một** connection (mục 12).

Khi cần, hướng nâng cấp là dùng connection pool của `mysql_dart` thay cho
hàng đợi, giữ nguyên nguyên tắc transaction vẫn giữ riêng một connection.
Chạy `load_test.sh` trước và sau để so sánh.

---

## 6. Luồng nghiệp vụ cốt lõi

```
Upload ảnh đơn thuốc
        ↓
AI Service đọc → [{name, quantity}]
        ↓
Backend lưu prescription_items + khớp thuốc trong MySQL
        ↓
Backend tính match_score + kiểm tra tồn kho
        ↓
Màn hình xác nhận (người dùng chỉnh sửa, chọn sản phẩm, bỏ thuốc)
        ↓
POST /prescriptions/{id}/confirm
        ↓
POST /prescriptions/{id}/create-order  →  Order (DRAFT)
        ↓
┌──────────────┴──────────────┐
│ Mua ngay                   │ Lưu lại
↓                             ↓
PENDING_PAYMENT            My Orders → Thanh toán sau
↓
POST /orders/{id}/pay  →  PAID  (trừ kho trong transaction)
```

---

## 7. Ngưỡng matching (mục 46-47)

Backend tự chấm điểm, không phải AI:

| Điểm | Trạng thái | Hành vi |
|---|---|---|
| ≥ 0.90 | `MATCHED` | Khớp chính xác |
| 0.70 – 0.90 | `PARTIAL_MATCH` | Cần người dùng xác nhận |
| < 0.70 | `NOT_FOUND` | Gợi ý sản phẩm tương tự |

Công thức tính điểm (trong `backend/lib/src/utils/medicine_matcher.dart`):

```
Điểm tổng = hoạt chất × 0.35
          + tên đầy đủ × 0.30
          + liều dùng  × 0.20
          + hãng       × 0.15

Trong đó "tên đầy đủ" = Jaccard(token) × 0.5
                       + Dice(bigram) × 0.3
                       + Levenshtein  × 0.2
```

Ngưỡng là giá trị khởi đầu, cần điều chỉnh theo dataset thực tế.

---

## 8. Cài model AI (tuỳ chọn)

Không cài model này hệ thống vẫn chạy đầy đủ luồng, chỉ là OCR kém chính xác hơn.

### YOLOv8 (mục 40)

```bash
pip install ultralytics

# Train trên dataset sinh tự động (mục 42-44)
python -m app.synthetic --count 200 --out data/synthetic

yolo detect train data=data/synthetic/data.yaml \
            model=yolov8n.pt epochs=100 imgsz=640

cp runs/detect/train/weights/best.pt models/yolov8n_medicine.pt
```

Dataset sinh tự động gồm ảnh, nhãn YOLO, nhãn OCR và `data.yaml` — không phải gán
nhãn thủ công.

### VietOCR (mục 41)

```bash
pip install vietocr
# Đặt model vào models/vietocr/{config.yml, weights.pth}
```

Kiểm tra engine nào đang dùng:

```bash
curl http://localhost:8000/health | python3 -m json.tool
```

---

## 9. Kiểm thử

```bash
# Backend — 35 test
cd backend && dart test

# AI service — 44 test
cd ai_service && python3 -m pytest tests/ -v

# Flutter — 22 test
cd app && flutter test
```

Test của AI service kiểm chứng parser trên chính dữ liệu synthetic sinh ra, nên
đây là vòng kiểm tra khép kín: generator tạo text gốc → parser phải tách đúng.

---

## 10. Cấu trúc database

```
roles ──┬── users ──┬── carts ──── cart_items ──┐
        │           │                            │
        │           ├── prescriptions ─┐        │
        │           │      └── prescription_items │
        │           │                      └── medicines ──┐
        │           └── orders ─── order_items ──────────┤
        │                                    medicine_categories
        └── (role_id)
medicines ── inventory (1:1)
```

Bảng chính: `users`, `roles`, `medicine_categories`, `medicines`, `inventory`,
`prescriptions`, `prescription_items`, `carts`, `cart_items`, `orders`,
`order_items`, `payments`, `refresh_tokens`.

`order_items` chốt sẵn `medicine_name` và `unit_price` tại thời điểm tạo đơn, để
giá hoặc tên thuốc đổi về sau không ảnh hưởng lịch sử đơn hàng.

---

## 11. Bảo mật (mục 52)

| Biện pháp | Cài đặt |
|---|---|
| Hash mật khẩu | PBKDF2-HMAC-SHA256, 210.000 vòng, salt ngẫu nhiên mỗi user |
| Access token | JWT HS256, tự implement, kiểm tra `alg` chống algorithm confusion |
| Refresh token | Chỉ lưu SHA-256 trong DB, xoay vòng và thu hồi được |
| Phân quyền | Route admin yêu cầu role `ADMIN` / `PHARMACIST` |
| Upload | Chỉ nhận ảnh, kiểm tra magic bytes, giới hạn 8 MB |
| SQL | Toàn bộ truy vấn dùng tham số bind |
| IDOR | Mọi truy vấn theo ID đều kiểm tra thuộc sở hữu của user |
| AI service | Chỉ backend gọi được, không expose ra ngoài |

**Trước khi đưa lên production:**

- [ ] Đổi `JWT_SECRET` bằng giá trị ngẫu nhiên (`openssl rand -base64 48`)
- [ ] Đổi mật khẩu tài khoản seed
- [ ] Đặt backend sau reverse proxy có HTTPS
- [ ] Tách `publicBaseUrl` thành URL thật của server
- [ ] Bật rate limit cho `/auth/login` và `/prescriptions`

---

## 12. Điểm cần biết khi phát triển tiếp

**Tách logic khớp thuốc.** `MedicineMatcher` hiện là thuật toán đơn giản trong
process. Khi số thuốc lớn, chuyển phần `LIKE` sang full-text index
(`medicines.search_key` đã có index sẵn) rồi chấm điểm trên tập ứng viên hẹp.

**Xử lý AI bất đồng bộ.** Hiện tại upload chờ AI xử lý xong rồi trả kết quả trong
cùng request. Khi OCR nặng hơn (VietOCR + YOLO), nên chuyển sang hàng đợi:
upload trả `PROCESSING` ngay, worker xử lý nền, client poll trạng thái. Kiểu dữ
liệu `prescription_items` đã sẵn sàng cho cách này.

**Xoá mềm thuốc.** `DELETE /medicines/{id}` mặc định chỉ set `is_active = 0`, vì
`order_items` và `prescription_items` còn tham chiếu. Xoá cứng cần truyền
`{"hard": true}`.

**Kiểm tra cạnh tranh khi trừ kho.** Thanh toán dùng `UPDATE ... WHERE quantity >= ?`
nên an toàn khi hai đơn cùng mua số lượng vừa đủ. Nếu thêm nhiều kho hơn, cân
nhắc `SELECT ... FOR UPDATE`.

---

## 13. Phạm vi MVP

**Đã có:**

- [x] Đăng ký / đăng nhập / JWT / phân quyền
- [x] Danh mục, danh sách thuốc, tìm kiếm, lọc theo danh mục
- [x] Chi tiết thuốc, giá, tồn kho
- [x] Giỏ hàng (thêm / sửa số lượng / xoá)
- [x] Tạo đơn hàng từ giỏ
- [x] Upload ảnh đơn thuốc + AI nhận diện
- [x] Backend khớp thuốc + tính match_score
- [x] Kiểm tra tồn kho
- [x] Màn hình xác nhận kết quả AI
- [x] Tạo draft order từ đơn thuốc
- [x] Mua ngay hoặc lưu đơn
- [x] Đơn hàng của tôi + chi tiết đơn
- [x] Thanh toán giả lập + trừ kho trong transaction
- [x] Admin: cập nhật trạng thái đơn, xem kết quả & lỗi scan
- [x] Sinh dataset đơn thuốc giả kèm label

**Chưa có (để sau):** Recommendation AI, Chatbot, Payment Gateway thật,
Notification, Elasticsearch, Cloud Storage, AI Assistant.

---

## 14. Xử lý sự cố

| Triệu chứng | Cách kiểm tra |
|---|---|
| Backend không khởi động | `JWT_SECRET` phải có trong `backend/.env` |
| Lỗi kết nối MySQL | Chạy `mysql -u aipharmacy -p ai_pharmacy` để xác nhận user đã tạo |
| `dev.sh` báo cổng đã bị chiếm | Tiến trình cũ còn chạy nền. `pkill -f dart_frog; pkill -f 'uvicorn app.main'` rồi chạy lại |
| `dev.sh` báo cổng mở nhưng `/health` không khoẻ | Service lỗi lúc khởi động. Xem `.logs/ai.log` hoặc `.logs/api.log` — bản `.log.1` là lần chạy trước |
| Upload ảnh báo `AI_SERVICE_ERROR` | `curl http://localhost:8000/health` xem AI service còn sống không |
| AI service "up" nhưng quét đơn không ra thuốc | `status` = service sống, `ocr_ready` = có đọc được chữ. Kiểm tra `ocr_ready` trong `/health` |
| App không gọi được API (Android) | Dùng `10.0.2.2` thay vì `localhost` |
| AI không nhận diện được thuốc | Chưa cài model OCR — xem mục 8, hoặc thử ảnh rõ hơn |
| `dart_frog: command not found` | `dart pub global activate dart_frog_cli` rồi thêm `~/.pub-cache/bin` vào PATH |

Xem log: `./scripts/dev.sh logs`
Kiểm tra luồng thật: `./scripts/smoke_test.sh`