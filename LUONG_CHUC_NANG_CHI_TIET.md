# TÀI LIỆU LUỒNG CODE CHI TIẾT THEO 5 CHỨC NĂNG — AI PHARMACY

Tài liệu này tổng hợp toàn bộ **5 chức năng cốt lõi phía Khách hàng** theo đúng thứ tự trải nghiệm từ giao diện **Flutter Web (`app/`)** $\rightarrow$ **Core Backend (`backend/`)** $\rightarrow$ **AI Service (`ai_service/`)** $\rightarrow$ **MySQL (`ai_pharmacy`)**.

Mỗi chức năng đều có đủ 3 phần:
1. **Luồng đi từ trên xuống** (UI $\rightarrow$ Provider/API $\rightarrow$ Backend Route/Service $\rightarrow$ AI Service $\rightarrow$ MySQL).
2. **Bản đồ vị trí code** (đường dẫn file, tên hàm, số dòng thực tế).
3. **Trích dẫn & giải thích đoạn code lõi** (nhận vào cái gì, xử lý gì, trả ra cái gì).

---

## TỔNG QUAN KIẾN TRÚC 3 TẦNG

```text
[Flutter Web :8765]  ──HTTP/JSON──▶  [Dart Frog Backend :8081]  ──MySQL──▶  [ai_pharmacy]
                                              │
                                    multipart/form-data (image)
                                              ▼
                                    [Python FastAPI AI :8000]
                                    (YOLOv8n + VietOCR + Parser)
```

---

## Chức năng 1: Đăng nhập & Đăng ký tài khoản

### 1. Luồng đi từ trên xuống

#### Luồng Đăng nhập
1. **Giao diện (UI):** Ở màn hình Đăng nhập, người dùng nhập Email + Mật khẩu rồi bấm nút **`Đăng nhập`** (`FilledButton`) $\rightarrow$ hàm `_submit()` kiểm tra form hợp lệ (email có `@`, mật khẩu không rỗng).
2. **Quản lý trạng thái & gọi API (Flutter):** UI gọi `AuthProvider.login()` $\rightarrow$ hàm này gọi `AuthApi.login()`, bắn request `POST /api/v1/auth/login` (gửi JSON `email`, `password`) xuống Backend.
3. **Router & Xử lý nghiệp vụ (Backend):** Request vào `onRequest()` tại `login.dart` $\rightarrow$ kiểm tra dữ liệu đầu vào qua `Validator` $\rightarrow$ gọi `AuthService.login()`.
4. **Cơ sở dữ liệu (MySQL):**
   - Đọc bảng **`users`** JOIN **`roles`** để lấy `password_hash`, `is_active` và tên quyền (`USER` / `ADMIN`).
   - Sau khi kiểm tra đúng mật khẩu, ghi 1 dòng mới vào bảng **`refresh_tokens`** (lưu bản băm `token_hash` và thời hạn).
5. **Phản hồi ngược lên UI:** Backend trả về `{ user, access_token, refresh_token }` $\rightarrow$ `AuthProvider` lưu token + thông tin user vào bộ nhớ máy (`StorageService`), đổi trạng thái thành `AuthStatus.authenticated` và gọi `notifyListeners()`. Widget cổng `_AppGate` tự động chuyển người dùng vào `HomeScreen` (nếu là `USER`) hoặc `AdminScreen` (nếu là `ADMIN`).

#### Luồng Đăng ký
1. **Giao diện (UI):** Người dùng điền Họ tên, Email, Mật khẩu (ít nhất 8 ký tự), Xác nhận mật khẩu, SĐT/Địa chỉ rồi bấm **`Đăng ký`** $\rightarrow$ `_submit()` gọi `AuthProvider.register()`.
2. **Gọi API & Backend:** `AuthApi.register()` gửi `POST /api/v1/auth/register` $\rightarrow$ `register.dart` kiểm tra hợp lệ $\rightarrow$ gọi `AuthService.register()`.
3. **Cơ sở dữ liệu (MySQL):**
   - Kiểm tra email trùng trong **`users`** (nếu trùng báo lỗi `409 EMAIL_EXISTS`).
   - Tra ID của role `'USER'` trong **`roles`**, băm mật khẩu (`hashPassword`), rồi `INSERT` user mới vào **`users`**.
   - Tạo cặp token và `INSERT` vào **`refresh_tokens`**, trả HTTP `201 Created` kèm token để **tự động đăng nhập luôn** mà không bắt người dùng gõ lại mật khẩu.

### 2. Bản đồ vị trí code

| Tầng | File | Hàm / Thành phần | Dòng | Vai trò |
| :--- | :--- | :--- | :--- | :--- |
| **Flutter UI** | `app/lib/features/auth/screens/login_screen.dart` | `_LoginScreenState._submit` | 31–48 | Validate form đăng nhập, gọi `AuthProvider.login` |
| **Flutter UI** | `app/lib/features/auth/screens/register_screen.dart` | `_RegisterScreenState._submit` | 41–65 | Validate form đăng ký, gọi `AuthProvider.register` |
| **Flutter State** | `app/lib/features/auth/providers/auth_provider.dart` | `AuthProvider.login`, `register`, `bootstrap` | 65–94, 96–131, 33–63 | Quản lý `_isBusy`, lưu token vào `StorageService`, báo UI đổi màn hình |
| **Flutter Gate** | `app/lib/main.dart` | `_AppGateState.build` | 212–226 | Nghe `AuthProvider.status` để điều hướng `LoginScreen` / `HomeScreen` / `AdminScreen` |
| **Flutter API** | `app/lib/shared/services/api_services.dart` | `AuthApi.register`, `login` | 284–308, 310–324 | Gửi `POST /auth/register` & `POST /auth/login`, parse JSON thành `UserProfile` |
| **Backend Route** | `backend/routes/api/v1/auth/login.dart` | `onRequest` | 8–28 | Nhận JSON `email`, `password`, gọi `authService.login`, trả token |
| **Backend Route** | `backend/routes/api/v1/auth/register.dart` | `onRequest` | 9–41 | Validate body, gọi `authService.register`, trả HTTP `201` |
| **Backend Service** | `backend/lib/src/services/auth_service.dart` | `AuthService.register`, `login`, `_issueTokens` | 26–60, 64–106, 238–262 | Kiểm tra email/hash mật khẩu, khoá tài khoản, sinh JWT & lưu `refresh_tokens` |

### 3. Trích dẫn & giải thích đoạn code lõi

Trích `AuthService.login` trong `backend/lib/src/services/auth_service.dart` (dòng 79–105, ngay sau câu `SELECT ... FROM users JOIN roles WHERE u.email = ?`):

```dart
    if (result.isEmpty) {
      // Vẫn chạy một lần verify để thời gian phản hồi không lộ việc
      // email có tồn tại hay không.
      verifyPassword(password, hashPassword('dummy-placeholder'));
      throw AppException(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu sai');
    }

    final row = result.firstRow!;
    final storedHash = row['password_hash'] as String;

    if (!verifyPassword(password, storedHash)) {
      throw AppException(401, 'INVALID_CREDENTIALS', 'Email hoặc mật khẩu sai');
    }
    if (((row['is_active'] as int?) ?? 1) != 1) {
      throw AppException.forbidden('Tài khoản đã bị khoá');
    }

    final userId = row['id'] as int;
    final tokens = await _issueTokens(
      userId: userId,
      email: row['email'] as String,
    );

    return (
      user: UserProfile.fromRow(row),
      tokens: tokens,
    );
```

**Giải thích bình dân:**
- **Nhận vào gì:** Kết quả truy vấn `result` (tìm theo `email` viết thường) cùng mật khẩu thô `password` người dùng vừa nhập.
- **Xử lý gì:**
  1. Nếu **không thấy email** (`result.isEmpty`): Vẫn chạy `verifyPassword` giả một nhịp rồi mới báo *"Email hoặc mật khẩu sai"*, tránh việc kẻ xấu đo thời gian phản hồi để dò xem email có tồn tại không.
  2. Nếu **có email**: So khớp `password` với chuỗi băm `storedHash` trong DB (`verifyPassword`); sai thì ném lỗi `401` giống hệt câu báo trên.
  3. Nếu đúng mật khẩu nhưng cột `is_active` khác `1`: Chặn lại bằng lỗi `403` (*"Tài khoản đã bị khoá"*).
  4. Nếu hợp lệ: Gọi `_issueTokens(...)` để ký JWT `access_token` và lưu bản băm `refresh_token` xuống bảng `refresh_tokens`.
- **Trả ra gì:** Cặp `(user: UserProfile, tokens: TokenPair)` để route `login.dart` trả JSON về Flutter.

---

## Chức năng 2: Trang chủ, Tìm kiếm & Xem chi tiết thuốc

### 1. Luồng đi từ trên xuống

#### Luồng Trang chủ & Tìm kiếm / Lọc danh mục
1. **Giao diện (UI):** Khi vừa mở `HomeScreen`, `initState()` tự động tải danh sách thuốc. Khi người dùng gõ từ khóa vào ô tìm kiếm (`TextField`) rồi bấm Enter / mũi tên (`->`), hoặc bấm `FilterChip` danh mục / `Còn hàng`, UI gọi `catalog.search(...)`, `catalog.filterByCategory(...)`, hoặc `catalog.toggleInStock(...)`.
2. **Quản lý trạng thái & API (Flutter):** Tất cả bộ lọc gom về `MedicineProvider.load()`. Hàm này gọi `MedicineApi.list(...)` (và `MedicineApi.categories()` ở lần đầu) để gửi `GET /api/v1/medicines?search=...&category_id=...&in_stock=...&page=1&limit=20`.
3. **Router & Repository (Backend):** Request đi vào `onRequest()` tại `medicines/index.dart` (nhánh `HttpMethod.get`) $\rightarrow$ tách tham số phân trang, từ khóa, danh mục $\rightarrow$ gọi `MedicineRepository.list()`.
4. **Cơ sở dữ liệu (MySQL):** Truy vấn bảng **`medicines`** kết hợp (`LEFT JOIN`) bảng **`inventory`** (lấy tồn kho `stock`) và bảng **`medicine_categories`** (lấy tên danh mục), lọc `LIKE`, đếm tổng dòng rồi cắt trang trả về Flutter dựng lưới `ProductTile`.

#### Luồng Xem chi tiết thuốc
1. **Giao diện (UI):** Người dùng bấm vào thẻ thuốc `ProductTile` $\rightarrow$ mở `/medicine/{id}` (`MedicineDetailScreen`).
2. **Quản lý trạng thái & API (Flutter):** `_MedicineDetailScreenState._load()` gọi song song 2 API qua `MedicineProvider`:
   - `detail(id)` $\rightarrow$ `GET /api/v1/medicines/{id}` lấy mô tả, ảnh, giá, tồn kho.
   - `eligibility(id, quantity)` (nếu đã đăng nhập, và gọi lại mỗi khi bấm `+`/`-` ở `_setQuantity()`) $\rightarrow$ `GET /api/v1/medicines/{id}/eligibility?quantity=...` để kiểm tra hạn mức mua và tồn kho.
3. **Backend & MySQL:**
   - Route `medicines/[id]/index.dart` gọi `MedicineRepository.findById()` đọc từ **`medicines`**, **`inventory`**, **`medicine_categories`**.
   - Route `eligibility.dart` gọi `PurchasePolicy.inspect()` kiểm tra **`medicines`**, **`inventory`**, và lịch sử mua thành công trong **`orders`** + **`order_items`** + **`payments`**.

### 2. Bản đồ vị trí code

| Tầng | File | Hàm / Thành phần | Dòng | Vai trò |
| :--- | :--- | :--- | :--- | :--- |
| **Flutter UI** | `app/lib/features/home/screens/home_screen.dart` | `_HomeScreenState.initState`, ô tìm kiếm, lưới `ProductTile` | 28–36, 132–171, 261–274 | Tự tải trang chủ, bắt sự kiện gõ tìm kiếm/chọn chip, bấm vào thẻ thuốc |
| **Flutter UI** | `app/lib/features/medicine/screens/medicine_detail_screen.dart` | `_MedicineDetailScreenState._load`, `_setQuantity` | 33–48, 50–69 | Tải chi tiết thuốc và kiểm tra lại điều kiện mua mỗi khi đổi số lượng |
| **Flutter State** | `app/lib/features/medicine/providers/medicine_provider.dart` | `load`, `loadMore`, `search`, `filterByCategory`, `detail`, `eligibility` | 52–151 | Giữ danh sách thuốc, từ khóa lọc, phân trang (`_page`), báo UI vẽ lại |
| **Flutter API** | `app/lib/shared/services/api_services.dart` | `MedicineApi.list`, `detail`, `eligibility`, `categories` | 21–65 | Gửi request `GET /medicines...` và chuyển JSON thành `Medicine` |
| **Backend Route** | `backend/routes/api/v1/medicines/index.dart` | `onRequest` (`HttpMethod.get`) | 10–39 | Đọc `search`, `category_id`, `in_stock`, `page`, `limit`, trả JSON phân trang |
| **Backend Route** | `backend/routes/api/v1/medicines/[id]/index.dart` | `onRequest` (`HttpMethod.get`) | 9–26 | Lấy chi tiết 1 thuốc theo `id` |
| **Backend Route** | `backend/routes/api/v1/medicines/[id]/eligibility.dart` | `onRequest` | 7–28 | Gọi `PurchasePolicy.inspect` trả quyền được phép mua với số lượng cần mua |
| **Backend Repo** | `backend/lib/src/repositories/medicine_repository.dart` | `MedicineRepository.list`, `findById` | 29–82, 84–92 | Dựng câu SQL tìm kiếm đa trường (`LIKE`) + lọc danh mục + phân trang |

### 3. Trích dẫn & giải thích đoạn code lõi

Trích `MedicineRepository.list` trong `backend/lib/src/repositories/medicine_repository.dart` (dòng 50–76):

```dart
    if (search != null && search.trim().isNotEmpty) {
      // LIKE trước (mục 11: chưa cần Elasticsearch), thêm so khớp
      // trên generic_name và brand_name để tìm được cả hoạt chất lẫn hãng.
      final keyword = '%${search.trim()}%';
      where.add(
        '(m.name LIKE ? OR m.generic_name LIKE ? OR '
        'm.brand_name LIKE ? OR m.search_key LIKE ?)',
      );
      params.addAll([keyword, keyword, keyword, keyword.toLowerCase()]);
    }

    final whereClause = where.isEmpty
        ? ''
        : 'WHERE ${where.map((w) => '($w)').join(' AND ')}';

    final countResult = await _db.query(
      'SELECT COUNT(*) AS total $_fromJoin $whereClause',
      params,
    );
    final total = (countResult.first['total'] as int?) ?? 0;

    final offset = (page - 1) * limit;
    final dataResult = await _db.query(
      'SELECT $_selectColumns $_fromJoin $whereClause '
      'ORDER BY m.name ASC LIMIT ? OFFSET ?',
      [...params, limit, offset],
    );
```

**Giải thích bình dân:**
- **Nhận vào gì:** Từ khóa tìm kiếm `search`, mảng điều kiện lọc `where` (đang bán, danh mục, còn hàng), số trang `page` và số sản phẩm mỗi trang `limit`.
- **Xử lý gì:**
  1. Bọc từ khóa bằng `%...%` và tìm `LIKE` trên 4 cột: **tên thuốc** (`name`), **hoạt chất** (`generic_name`), **hãng** (`brand_name`), và **từ khóa không dấu** (`search_key`). Mọi giá trị truyền qua `?` để chống SQL Injection.
  2. Ghép các điều kiện lại bằng `AND` thành câu `WHERE ...`.
  3. Chạy câu SQL thứ nhất (`COUNT(*)`) để biết tổng số kết quả (giúp Flutter biết còn trang sau để tải tiếp không).
  4. Tính `offset = (page - 1) * limit` và chạy câu SQL thứ hai lấy đúng số thuốc của trang đó theo thứ tự `A -> Z`.
- **Trả ra gì:** Danh sách thuốc trang hiện tại (`items`) và tổng số lượng (`total`).

---

## Chức năng 3: Quét đơn thuốc AI (Upload ảnh $\rightarrow$ YOLOv8n + VietOCR $\rightarrow$ Đối chiếu danh mục)

### 1. Luồng đi từ trên xuống

1. **Giao diện (UI):** Ở màn hình Quét đơn (`ScanPrescriptionScreen`), người dùng chọn ảnh từ thư viện hoặc camera $\rightarrow$ `_pickImage()` đọc file thành mảng byte `Uint8List` (chạy được trên cả Flutter Web lẫn Mobile). Khi bấm **`Phân tích đơn thuốc`**, `_startScan()` gọi `provider.scanImage(bytes, filename)`.
2. **Flutter State & API:** `PrescriptionProvider.scanImage()` chuyển trạng thái sang `ScanStage.uploading` $\rightarrow$ gọi `PrescriptionApi.upload()` bắn `POST /api/v1/prescriptions` dạng `multipart/form-data` (field `image`) kèm JWT lên Core Backend.
3. **Backend nhận ảnh & tạo bản ghi (`prescriptions`):**
   - Route `prescriptions/index.dart` gọi `_upload()`: kiểm tra định dạng multipart, lưu ảnh xuống thư mục upload nội bộ (`savePrescriptionImage`).
   - Gọi `PrescriptionService.createFromImage()` `INSERT` 1 dòng trạng thái `'PROCESSING'` vào bảng **`prescriptions`**, rồi gọi `_processScan()`.
4. **Backend gọi sang AI Service (`FastAPI`):**
   - `_processScan()` gọi `AiServiceClient.scanPrescription()` gửi `POST http://127.0.0.1:8000/ai/prescription/scan` (chính backend gửi sang AI, Flutter không gọi thẳng AI).
5. **AI Service chạy Pipeline 2 giai đoạn (`YOLOv8n + VietOCR + Parser`):**
   - Route `scan_prescription` kiểm tra ảnh hợp lệ (MIME, kích thước $\le$ `20_000_000` pixels), dùng `_scan_slots` (`BoundedSemaphore`) giới hạn số lượt quét đồng thời và đưa vào threadpool chạy `ScanPipeline.scan()`.
   - **Bước 1 (Tiền xử lý & YOLO):** `YoloDetector.detect_rows()` gọi `auto_crop_document()` tự cắt gọn nền chăn/bàn thừa nếu tờ đơn nhỏ hơn 80% ảnh, sau đó chạy **YOLOv8n** (`conf=0.15`, `iou=0.45`) phát hiện các vùng `medicine_row`, loại box con bị lồng (`>= 65%`), sắp xếp từ trên xuống dưới.
   - **Bước 2 (Tách dòng & OCR):** Với mỗi vùng crop `medicine_row`, `segment_row_lines()` ước lượng nền cục bộ bằng morphological closing (chịu được bóng tối/nếp gấp), cắt cột (X-split) rồi cắt dòng (Y-split). Gom toàn bộ mảnh chữ vào `VietOcrEngine.read_batch()` (`vgg_transformer`) đọc tiếng Việt có dấu một lượt.
   - **Bước 3 (Trích xuất trường có cấu trúc):** `parse_medicine_row()` tách tên thuốc (`name`), hàm lượng (`strength`), số lượng (`quantity`), đơn vị (`unit`, hỗ trợ cả `x 10 ống` của đơn bệnh viện). Nếu dòng thuốc khuyết số lượng thì **khóa cứng `quantity = null`** + gắn cảnh báo `QUANTITY_UNCERTAIN` (tuyệt đối không đoán số lượng từ liều dùng).
6. **Backend đối chiếu danh mục & lưu MySQL:**
   - Nhận JSON `medicines` từ FastAPI về, `_processScan()` lặp từng dòng gọi `PrescriptionService._matchMedicine()`:
     * Tìm ứng viên trong **`medicines`** JOIN **`inventory`** bằng `LIKE` (tìm theo tên/search_key, rỗng thì tách bỏ liều `_extractGeneric` tìm theo hoạt chất).
     * Lọc chặt hàm lượng (`dosage`), đơn vị (`unit`), dạng bào chế (`dosage_form`).
     * Chấm điểm tổng hợp qua `MedicineMatcher` (trộn `genericScore`, `nameScore`, `dosageScore`, `brandScore`; riêng nếu `nameScore >= 0.90` thì giữ điểm cao không bị kéo tụt).
     * Phân loại `MATCHED` ($\ge 0.90$), `PARTIAL_MATCH` ($\ge 0.70$), hoặc `NOT_FOUND`.
   - `INSERT` từng dòng kết quả vào **`prescription_items`**, `UPDATE` bảng **`prescriptions`** thành `'PROCESSED'`, rồi trả JSON về Flutter. Khi `scanImage` trả `true`, UI điều hướng sang `/prescription/review` (`ReviewScreen`).

### 2. Bản đồ vị trí code

| Tầng | File | Hàm / Thành phần | Dòng | Vai trò |
| :--- | :--- | :--- | :--- | :--- |
| **Flutter UI** | `app/lib/features/prescription/screens/scan_screen.dart` | `_pickImage`, `_startScan` | 37–58, 60–77 | Chọn ảnh đọc `Uint8List`, bấm quét gọi Provider và chuyển sang `/prescription/review` |
| **Flutter State** | `app/lib/features/prescription/providers/prescription_provider.dart` | `PrescriptionProvider.scanImage` | 101–133 | Quản lý `ScanStage.uploading` $\rightarrow$ `reviewing` / `failed`, lưu kết quả `Prescription` |
| **Flutter API** | `app/lib/shared/services/api_services.dart` | `PrescriptionApi.upload` | 206–215 | Gọi `uploadPrescriptionImage` gửi multipart lên Backend |
| **Backend Route** | `backend/routes/api/v1/prescriptions/index.dart` | `_upload` | 30–99 | Lưu file ảnh lên đĩa, gọi `createFromImage`, trả kết quả khớp thuốc |
| **Backend Client** | `backend/lib/src/services/ai_service_client.dart` | `AiServiceClient.scanPrescription` | 119–224 | Gửi `POST /ai/prescription/scan` sang FastAPI và parse `AiScanResult` |
| **AI Route** | `ai_service/app/main.py` | `scan_prescription` | 167–289 | Validate file ảnh, giới hạn luồng (`_scan_slots`), gọi `pipeline.scan` + timeout |
| **AI Pipeline** | `ai_service/app/pipeline.py` | `ScanPipeline.scan`, `to_response` | 51–183, 190–211 | Phối hợp `YoloDetector` $\rightarrow$ `segment_row_lines` $\rightarrow$ `VietOcrEngine` $\rightarrow$ `parse_medicine_row` |
| **AI Engine** | `ai_service/app/engines.py` | `segment_row_lines`, `YoloDetector.detect_rows`, `VietOcrEngine.read_batch` | 86–172, 367–441, 515–527 | Tách nền cục bộ, cắt giấy tự động, chạy YOLO & batch VietOCR |
| **AI Parser** | `ai_service/app/parsing.py` | `parse_medicine_row` | 518–669 | Bỏ mảnh nhiễu đầu dòng, tách cột `|`, bắt `x 10 ống`, giữ `quantity = null` khi thiếu |
| **Backend Match** | `backend/lib/src/services/prescription_service.dart` | `createFromImage`, `_processScan`, `_matchMedicine` | 194–211, 214–302, 312–431 | Gọi AI, ghi `prescriptions` & `prescription_items`, chấm điểm khớp danh mục thuốc |
| **Backend Utils** | `backend/lib/src/utils/medicine_matcher.dart` | `normalize`, `score`, `classify` | 68–100, 124–145, 164–168 | Bỏ dấu tiếng Việt, tách hàm lượng dính chữ, tính điểm Jaccard + Bigram + Levenshtein |

### 3. Trích dẫn & giải thích đoạn code lõi

Trích đoạn phối hợp **YOLO $\rightarrow$ Cắt dòng $\rightarrow$ Batch VietOCR $\rightarrow$ Parser** trong `ScanPipeline.scan` tại `ai_service/app/pipeline.py` (dòng 81–113):

```python
                for box in boxes:
                    x1, y1, x2, y2 = box
                    crop = image.crop((x1, y1, x2, y2))
                    line_groups = segment_row_lines(crop)
                    box_groups.append((box, line_groups))
                    for grp in line_groups:
                        all_spans.extend(grp)

                decoded = (
                    vietocr_engine.read_batch(all_spans)
                    if hasattr(vietocr_engine, "read_batch")
                    else [" ".join(vietocr_engine.read(sp)).strip() for sp in all_spans]
                )
                pos = 0
                for (x1, y1, x2, y2), line_groups in box_groups:
                    crop_lines = []
                    for grp in line_groups:
                        cnt = len(grp)
                        vals = [
                            v.strip()
                            for v in decoded[pos : pos + cnt]
                            if v and v.strip()
                        ]
                        pos += cnt
                        if vals:
                            crop_lines.append(" | ".join(vals))
                    if crop_lines:
                        lines.extend(crop_lines)
                        parsed_item = parse_medicine_row(crop_lines)
                        if parsed_item is not None:
                            parsed_item.row_id = f"row_{len(detected_rows)+1:03d}"
                            parsed_item.bbox = [x1, y1, x2, y2]
                            detected_rows.append(parsed_item)
```

**Giải thích bình dân:**
- **Nhận vào gì:** Danh sách tọa độ `boxes` của các dòng thuốc mà **YOLOv8n** vừa khoanh được trên ảnh `image`.
- **Xử lý gì:**
  1. Cắt từng vùng dòng thuốc (`crop`), đưa qua `segment_row_lines(crop)` để chẻ thành từng dòng và từng ô chữ nhỏ (`all_spans`). Thay vì gọi VietOCR từng ô rời rạc (rất chậm trên CPU), code gom tất cả ô chữ của cả tờ đơn vào một mảng `all_spans`.
  2. Đưa cả mảng `all_spans` vào `vietocr_engine.read_batch(all_spans)` để **VietOCR** đọc một lượt ra mảng chữ `decoded`.
  3. Ghép ngược chữ đọc được về đúng từng dòng thuốc ban đầu (nối các cột cùng hàng bằng dấu ` | `), rồi đẩy vào `parse_medicine_row(crop_lines)` để tách riêng tên thuốc, hàm lượng, số lượng, đơn vị (hoặc khóa `quantity = null` nếu thiếu).
- **Trả ra gì:** Danh sách đối tượng `DetectedMedicine` (`detected_rows`) kèm tọa độ `bbox` và `row_id` để Backend đối chiếu vào kho thuốc MySQL.

---

## Chức năng 4: Rà soát & Xác nhận đơn thuốc (Human-in-the-loop trên màn hình Review)

### 1. Luồng đi từ trên xuống

1. **Giao diện (UI) — Cơ chế Human-in-the-loop:** Trên `ReviewScreen`, người dùng thấy từng dòng thuốc AI đọc được kèm kết quả đối chiếu từ kho:
   - Nếu dòng thuốc khuyết số lượng (`quantity == null` / cảnh báo `QUANTITY_UNCERTAIN`), giao diện hiện ô `_UnknownQuantityField` buộc người dùng tự nhập số lượng hợp lệ (`onChanged` $\rightarrow$ `provider.changeQuantity()`).
   - Nếu dòng chỉ khớp một phần (`PARTIAL_MATCH`) hoặc chưa khớp (`NOT_FOUND`), người dùng bấm chọn sản phẩm trong danh sách gợi ý (`_SuggestionList` $\rightarrow$ `provider.selectSuggestion()`), hoặc bấm bỏ dòng thuốc (`provider.removeItem()`).
   - Mọi chỉnh sửa được lưu tạm trong `Map<int, PrescriptionItem> _edits` ở `PrescriptionProvider` (UI phản hồi tức thì, chưa ghi DB).
2. **Bấm Xác nhận (`_confirm`):**
   - Người dùng bấm nút **`Xác nhận`** ở thanh dưới cùng $\rightarrow$ `_confirm()` gọi `prescriptionProvider.confirm()`.
   - `PrescriptionProvider.confirm()` kiểm tra không còn dòng nào đã chọn thuốc mà số lượng $\le 0$, sau đó gom toàn bộ lựa chọn gửi `POST /api/v1/prescriptions/{id}/confirm` (`PrescriptionApi.confirm`).
3. **Backend xác nhận giao dịch (`confirm.dart` & `PrescriptionService.confirm`):**
   - Mở transaction khoá bản ghi đơn thuốc (`FOR UPDATE`), kiểm tra quyền sở hữu (`user_id`), kiểm tra danh sách `item_id` gửi lên khớp đủ 100% số dòng của đơn.
   - Với dòng bị bỏ (`medicineId == null`): cập nhật **`prescription_items`** thành `'REJECTED'`.
   - Với dòng giữ lại: kiểm tra thuốc tồn tại, `is_active = 1`, điểm khớp tên $\ge 0.70$, khớp hàm lượng/đơn vị/dạng bào chế (chống sửa API ghép bừa thuốc khác), rồi `UPDATE` `medicine_id`, `confirmed_quantity`, `status = 'CONFIRMED'` vào **`prescription_items`** và đổi **`prescriptions`** sang `'CONFIRMED'`.
4. **Hỏi tạo đơn nháp (`_DraftOrderSheet`) $\rightarrow$ `create-order`:**
   - Sau khi confirm thành công (và các dòng chọn đều đủ điều kiện bán online), UI bật hộp thoại `_DraftOrderSheet` hỏi **"Mua ngay"** hay **"Lưu vào Đơn của tôi"**.
   - UI gọi `prescriptionProvider.createOrder()` $\rightarrow$ `POST /api/v1/prescriptions/{id}/create-order` (`create-order.dart`) $\rightarrow$ `OrderService.createFromPrescription()` tạo đơn nháp `DRAFT` trong **`orders`** và **`order_items`** (chưa trừ kho).
   - Nếu chọn **"Mua ngay"**, UI gọi tiếp `orderProvider.checkoutDraft(order.id)` để chuyển đơn sang `PENDING_PAYMENT` rồi mở sang `OrderDetailScreen` (`/orders/{id}`) thanh toán.

### 2. Bản đồ vị trí code

| Tầng | File | Hàm / Thành phần | Dòng | Vai trò |
| :--- | :--- | :--- | :--- | :--- |
| **Flutter UI** | `app/lib/features/prescription/screens/review_screen.dart` | `_UnknownQuantityField`, `_confirm`, `_DraftOrderSheet` | 638–690, 988–1087, 1092–1144 | Ô nhập tay số lượng thiếu, luồng bấm Xác nhận $\rightarrow$ Tạo đơn nháp $\rightarrow$ Mua ngay |
| **Flutter State** | `app/lib/features/prescription/providers/prescription_provider.dart` | `changeQuantity`, `removeItem`, `selectSuggestion`, `confirm`, `createOrder` | 176–220, 230–276, 279–304 | Giữ chỉnh sửa tạm trong `_edits`, gửi xác nhận & tạo đơn nháp |
| **Flutter API** | `app/lib/shared/services/api_services.dart` | `PrescriptionApi.confirm`, `createOrder` | 231–251, 254–261 | Gọi `POST /prescriptions/{id}/confirm` và `.../create-order` |
| **Backend Route** | `backend/routes/api/v1/prescriptions/[id]/confirm.dart` | `onRequest` | 22–90 | Kiểm tra `item_id`, `medicine_id`, `quantity` và gọi `prescriptionService.confirm` |
| **Backend Route** | `backend/routes/api/v1/prescriptions/[id]/create-order.dart` | `onRequest` | 12–34 | Gọi `orderService.createFromPrescription` tạo đơn `DRAFT` |
| **Backend Service** | `backend/lib/src/services/prescription_service.dart` | `PrescriptionService.confirm` | 602–788 | Transaction xác minh danh tính thuốc, lưu `CONFIRMED`/`REJECTED` vào DB |
| **Backend Service** | `backend/lib/src/services/order_service.dart` | `OrderService.createFromPrescription` | 151–265 | Tạo đơn `DRAFT` trong `orders` & `order_items` từ các dòng `CONFIRMED` |

### 3. Trích dẫn & giải thích đoạn code lõi

Trích `PrescriptionService.confirm` trong `backend/lib/src/services/prescription_service.dart` (dòng 654–681):

```dart
      for (final input in items) {
        if (input.medicineId == null) {
          await tx.query(
            'UPDATE prescription_items SET status = ?, medicine_id = NULL, confirmed_quantity = NULL WHERE id = ? AND prescription_id = ?',
            [
              PrescriptionItemStatus.rejected.value,
              input.itemId,
              prescriptionId,
            ],
          );
          continue;
        }
        if (input.quantity <= 0) {
          throw AppException.badRequest('Số lượng phải lớn hơn 0');
        }
        final medicine = await tx.query(
          'SELECT id, name, dosage, unit, dosage_form, is_active FROM medicines WHERE id = ?',
          [input.medicineId],
        );
        if (medicine.isEmpty) {
          throw AppException.notFound('Sản phẩm không tồn tại');
        }
        if (((medicine.first['is_active'] as int?) ?? 1) != 1) {
          throw AppException.badRequest(
            'Sản phẩm đã ngừng kinh doanh',
            code: 'MEDICINE_INACTIVE',
          );
        }
```

**Giải thích bình dân:**
- **Nhận vào gì:** Danh sách `items` gồm từng `itemId` (dòng AI quét ra), `medicineId` (thuốc khách chọn), và `quantity` (số lượng khách xác nhận/nhập tay), chạy bên trong transaction `tx`.
- **Xử lý gì:**
  1. Nếu `medicineId == null` (khách bấm bỏ qua dòng thuốc này, ví dụ bỏ dòng không muốn mua): cập nhật dòng đó trong `prescription_items` sang trạng thái `REJECTED` và xoá thuốc/số lượng đã gắn.
  2. Nếu khách có chọn thuốc: chặn ngay nếu `quantity <= 0` (chưa nhập số lượng cho dòng thiếu), tra bảng `medicines` xem thuốc có thật và còn đang bán (`is_active == 1`) không. (Ngay bên dưới đoạn này, code còn so lại điểm tên $\ge 0.70$, hàm lượng, đơn vị để chống sửa API ghép nhầm thuốc khác).
- **Trả ra gì:** Dữ liệu trong `prescription_items` và `prescriptions` được cập nhật sạch sẽ thành `CONFIRMED` (sau khi transaction commit xong ở cuối hàm).

---

## Chức năng 5: Giỏ hàng, Tạo đơn hàng & Thanh toán giả lập

### 1. Luồng đi từ trên xuống

#### Nhánh A: Thêm vào giỏ & Tạo đơn từ Giỏ hàng
1. **Thêm vào giỏ (`MedicineDetailScreen._add` / `HomeScreen`):** Khách bấm **`Thêm vào giỏ hàng`** (hoặc **`Mua ngay`**) $\rightarrow$ `CartProvider.addItem()` $\rightarrow$ `CartApi.addItem()` gửi `POST /api/v1/cart/items`.
2. **Backend xử lý giỏ (`cart/items/index.dart` $\rightarrow$ `CartRepository.addItem`):** Kiểm tra thuốc còn bán (`is_active = 1`), đủ tồn kho (`inventory`), kiểm tra chính sách hạn mức (`PurchasePolicy.ensure`), rồi cộng dồn hoặc thêm mới vào **`carts`** và **`cart_items`**. Nếu bấm **"Mua ngay"**, Flutter đẩy thẳng sang `/cart`.
3. **Đặt hàng từ Giỏ (`CartScreen._checkout`):** Khách vào Giỏ hàng bấm **`Đặt hàng`** $\rightarrow$ `OrderProvider.checkout()` $\rightarrow$ `OrderApi.createFromCart()` gửi `POST /api/v1/orders` $\rightarrow$ `OrderService.createFromCart()` kiểm tra kho + hạn mức, tạo đơn trạng thái `'PENDING_PAYMENT'` trong **`orders`** + **`order_items`**, xoá giỏ **`cart_items`**, rồi chuyển UI sang màn hình Chi tiết đơn `/orders/{orderId}` (`OrderDetailScreen`).

#### Nhánh B: Thanh toán giả lập (dùng chung cho cả đơn từ Giỏ hàng lẫn đơn từ AI)
1. **Chuyển đơn nháp AI (nếu cần):** Nếu mở một đơn từ AI đang ở trạng thái `DRAFT`, `OrderDetailScreen._checkoutDraft()` gọi `POST /api/v1/orders/{id}/checkout` $\rightarrow$ `OrderService.checkoutDraft()` đưa đơn sang `'PENDING_PAYMENT'`.
2. **Bấm Thanh toán (`OrderDetailScreen._pay`):** Khách bấm **`Thanh toán`** $\rightarrow$ xác nhận hộp thoại MVP (không trừ tiền thật) $\rightarrow$ `OrderProvider.pay()` $\rightarrow$ `OrderApi.pay()` gửi `POST /api/v1/orders/{id}/pay` (`method: 'MOCK'`).
3. **Backend Transaction Thanh toán (`pay.dart` $\rightarrow$ `OrderService.pay`):**
   - Khoá dòng đơn hàng (`SELECT ... FOR UPDATE`) và khoá dòng người mua (`users ... FOR UPDATE`) để chống bấm đúp hoặc đặt 2 đơn song song vượt hạn mức.
   - Đổi trạng thái đơn sang `'PAID'` có điều kiện (`WHERE status = 'PENDING_PAYMENT'`).
   - Kiểm tra giá không đổi, tồn kho đủ, chạy câu trừ kho an toàn `UPDATE inventory SET quantity = quantity - ? WHERE quantity >= ?` (nếu thiếu tự động **rollback** toàn bộ).
   - `INSERT` 1 giao dịch `'SUCCESS'` kèm mã giao dịch vào bảng **`payments`** $\rightarrow$ trả về UI hiển thị trạng thái **`PAID` (Đã thanh toán)**.

### 2. Bản đồ vị trí code

| Tầng | File | Hàm / Thành phần | Dòng | Vai trò |
| :--- | :--- | :--- | :--- | :--- |
| **Flutter UI** | `app/lib/features/medicine/screens/medicine_detail_screen.dart` | `_MedicineDetailScreenState._add` | 71–93 | Thêm vào giỏ hàng; nếu bấm `Mua ngay` (`goToCart: true`) thì mở `/cart` |
| **Flutter UI** | `app/lib/features/cart/screens/cart_screen.dart` | `_CartScreenState._checkout` | 34–59 | Bấm Đặt hàng, gọi `OrderProvider.checkout()`, chuyển sang `/orders/$orderId` |
| **Flutter UI** | `app/lib/features/order/screens/order_detail_screen.dart` | `_pay`, `_checkoutDraft` | 51–90, 92–104 | Bật hộp thoại thanh toán giả lập hoặc chuyển đơn `DRAFT` sang chờ thanh toán |
| **Flutter State** | `app/lib/features/cart/providers/cart_provider.dart` | `addItem`, `updateQuantity`, `clearAfterCheckout` | 54–89, 121–124 | Đồng bộ giỏ hàng với server, cập nhật badge số lượng |
| **Flutter State** | `app/lib/features/order/providers/order_provider.dart` | `checkout`, `checkoutDraft`, `pay` | 66–79, 82–92, 97–107 | Gọi API tạo đơn, chuyển draft và thanh toán giả lập |
| **Backend Route** | `backend/routes/api/v1/cart/items/index.dart` | `onRequest` | 9–28 | Nhận `medicine_id`, `quantity`, gọi `cartRepository.addItem` |
| **Backend Route** | `backend/routes/api/v1/orders/index.dart` | `onRequest` (`HttpMethod.post`) | 15–21 | Tạo đơn từ giỏ hàng qua `orderService.createFromCart` |
| **Backend Route** | `backend/routes/api/v1/orders/[id]/checkout.dart` | `onRequest` | 10–25 | Chuyển đơn `DRAFT` sang `PENDING_PAYMENT` |
| **Backend Route** | `backend/routes/api/v1/orders/[id]/pay.dart` | `onRequest` | 7–40 | Kiểm tra `method == 'MOCK'`, gọi `orderService.pay` |
| **Backend Repo** | `backend/lib/src/repositories/cart_repository.dart` | `CartRepository.addItem` | 59–130 | Kiểm tra tồn kho & `PurchasePolicy.ensure` trước khi lưu `cart_items` |
| **Backend Service** | `backend/lib/src/services/order_service.dart` | `createFromCart`, `checkoutDraft`, `pay` | 41–150, 266–352, 353–508 | Transaction tạo đơn, kiểm tra rolling limit (`users FOR UPDATE`), trừ `inventory`, ghi `payments` |

### 3. Trích dẫn & giải thích đoạn code lõi

Trích `OrderService.pay` trong `backend/lib/src/services/order_service.dart` (dòng 464–493, phần trừ kho an toàn và ghi thanh toán):

```dart
      for (final row in itemRows.rowMaps) {
        final map = row;
        final affected = await tx.query(
          'UPDATE inventory SET quantity = quantity - ? '
          'WHERE medicine_id = ? AND quantity >= ?',
          [map['quantity'], map['medicine_id'], map['quantity']],
        );
        if (affected.affectedRows == 0) {
          throw AppException.unprocessable(
            'Thuốc "${map['medicine_name']}" vừa hết hàng',
            code: 'INSUFFICIENT_STOCK',
            details: {
              'medicine_id': map['medicine_id'],
              'requested': map['quantity'],
            },
          );
        }
      }

      final totalAmount = (order['total_amount'] as num?)?.toDouble() ?? 0;
      final transactionCode = _generateTransactionCode();

      final insertResult = await tx.query(
        '''
        INSERT INTO payments (order_id, method, amount, status, transaction_code)
        VALUES (?, ?, ?, 'SUCCESS', ?)
        ''',
        [orderId, method, totalAmount, transactionCode],
      );
```

**Giải thích bình dân:**
- **Nhận vào gì:** Danh sách sản phẩm `itemRows` trong đơn hàng đang ở trong transaction `tx` (trước đó đã khoá đơn `FOR UPDATE` và đổi trạng thái sang `PAID`).
- **Xử lý gì:**
  1. Lặp từng thuốc để trừ kho theo điều kiện kép `WHERE medicine_id = ? AND quantity >= ?`. Nếu có 2 khách cùng bấm mua hộp thuốc cuối cùng trong cùng 1 mili-giây, chỉ người đầu tiên trừ được (`affectedRows == 1`), người sau nhận `affectedRows == 0` và ném lỗi `INSUFFICIENT_STOCK` $\rightarrow$ transaction tự **rollback toàn bộ** (trạng thái đơn không bị đổi sang `PAID`, tồn kho không âm).
  2. Nếu tất cả thuốc đều trừ kho thành công: sinh mã giao dịch giả lập `transactionCode` rồi `INSERT` một dòng thanh toán `'SUCCESS'` vào bảng `payments`.
- **Trả ra gì:** Đơn hàng đã cập nhật `PAID` cùng thông tin giao dịch `Payment` để trả về `OrderDetailScreen`.
