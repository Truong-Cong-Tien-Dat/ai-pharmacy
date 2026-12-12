# AI Pharmacy — Tài Liệu Bối Cảnh & Tiến Độ Dự Án (Dành Cho Gemini Pro Tham Vấn)

> **Mục đích file này:** Cung cấp toàn bộ bối cảnh, lịch sử phát triển, kiến trúc khóa cứng, nghiệp vụ V5.0, hiện trạng code/database/git, kết quả kiểm thử thực tế và các bước tiếp theo để **Gemini Pro** (đóng vai trò cố vấn kỹ thuật & đồ án) nắm chính xác tình trạng dự án trước khi tư vấn.
>
> **Cập nhật lần cuối:** 2026-12-09 (sau khi hoàn tất Phase 3 trên môi trường test `ai_pharmacy_test` và đẩy source lên GitHub).

---

## 1. Thông tin chung & Kiến trúc khóa cứng

- **Tên dự án:** AI Pharmacy
- **Tên đề tài:** Xây dựng hệ thống bán thuốc đa nền tảng tích hợp trí tuệ nhân tạo nhận diện đơn thuốc.
- **Repository GitHub:** `https://github.com/Truong-Cong-Tien-Dat/ai-pharmacy.git` (nhánh `main`, commit gốc `ec2174b`).
- **Kiến trúc công nghệ (KHÔNG thay đổi sang stack khác):**
  - **Frontend (`app/`):** Flutter / Dart + Provider (mục tiêu Web, Android, responsive Tablet; có scaffold iOS/Linux).
  - **Core Backend (`backend/`):** Dart Frog REST API (driver `mysql_dart`, JWT access/refresh token).
  - **Database (`db/`):** MySQL 8.0 (`utf8mb4`).
  - **AI Service (`ai_service/`):** Python FastAPI + Pydantic + Pillow, định hướng pipeline `Image validation -> Preprocessing -> YOLOv8 (medicine row detection) -> Text line segmentation -> VietOCR -> Parser/Warnings`.
  - **Nguyên tắc giao tiếp:** Flutter chỉ gọi Dart Frog Backend (`/api/v1/...`), **không** gọi trực tiếp MySQL hay AI Service. AI Service nằm sau Backend.

---

## 2. Quá trình thực hiện qua các giai đoạn (OpenCode → Codex → Antigravity)

Dự án được phát triển nối tiếp qua 3 agent hỗ trợ lập trình:
1. **OpenCode:** Xây dựng prototype ban đầu (schema 13 bảng, backend CRUD/auth/cart/order/prescription, AI service skeleton với fallback OCR, Flutter app cơ bản).
2. **Codex:** Thực hiện audit Phase 0, sửa an toàn giao dịch Phase 1, xây dựng domain & hợp đồng Phase 2, sau đó chuyển tiếp sang quy chuẩn **V5.0** + hoàn thành **Phase 3.1** (nghiệp vụ backend V5) + audit 40/40 Figma frames + thiết kế lại phần lớn giao diện V5.
3. **Antigravity (Agent tiếp quản cuối Phase 3):** Kiểm tra lại toàn bộ source & tài liệu, hoàn thiện các lỗ hổng UI/logic còn lại của Phase 3, chạy full regression & Playwright browser E2E trên `ai_pharmacy_test`, xử lý technical debt MySQL trigger `ERROR 1419`, hoàn thành **Phase 3 Test-Environment Gate PASS**, và khởi tạo repo đẩy code lên GitHub theo yêu cầu chủ dự án.

### Tóm tắt tiến độ từng Phase

| Phase | Nội dung chính | Trạng thái | Ghi chú / Bằng chứng |
|---|---|---|---|
| **Phase 0** | Audit toàn bộ source, schema, API, UI, AI readiness | **HOÀN THÀNH** | `docs/AUDIT_REPORT.md`, `docs/IMPLEMENTATION_PLAN.md` |
| **Phase 1** | Sửa transaction/ownership/concurrency safety: atomic confirm, row lock khi checkout/cancel/pay, chặn double pay & duplicate draft, đếm pagination đúng từ DB. Khắc phục sự cố `.env` đè biến môi trường bằng fail-fast guard `assert_test_database.py` | **HOÀN THÀNH** | `docs/PHASE1_ACCEPTANCE_REPORT.md`, `docs/PHASE1_DB_INCIDENT_REPORT.md`, `scripts/phase1_integration_test.py` (PASS) |
| **Phase 2** | Domain `OTC / RX / UNKNOWN`, hợp đồng AI v2 (nullable quantity, strength, unit, form, raw_text, bbox, warnings), matching theo hàm lượng/đơn vị/dạng bào chế, audit log | **HOÀN THÀNH (trên test DB)** | `db/migrations/002_phase2.sql`, `docs/PHASE2_ACCEPTANCE_REPORT.md`, `scripts/phase2_integration_test.py` (PASS) |
| **Phase 3.1 (V5.0)** | Pivot nghiệp vụ sang **V5.0**: bỏ luồng duyệt đơn Dược sĩ mới; thêm cột `online_sale_allowed`, `purchase_limit_enabled`, `max_purchase_quantity`, `purchase_limit_days`, `restriction_reason`, `unit_snapshot`; `PurchasePolicy` kiểm tra rolling window ở mọi bước (cart, order, draft checkout, final pay kèm lock row user); thêm API `GET /medicines/{id}/eligibility` | **PASS (trên test DB)** | `db/migrations/003_v5_purchase_policy.sql`, `docs/PHASE3_1_ACCEPTANCE_REPORT.md`, `scripts/v5_policy_integration_test.py` (PASS) |
| **Phase 3.2–3.7 (V5.0 UI & QA)** | Redesign toàn bộ 20 nhóm màn hình (`SCR-01` → `SCR-20`) theo Figma Medical Blue (`#2563EB`) + font `Be Vietnam Pro`, loại bỏ toàn bộ claim chưa kiểm chứng của Figma, tích hợp API V5, kiểm thử Playwright E2E + responsive `360/390/768/1280/1440`, xử lý debt trigger `ERROR 1419` | **PASS (Test-Env Gate)** | `docs/PHASE3_ACCEPTANCE_REPORT.md`, `docs/ANTIGRAVITY_TAKEOVER.md`, `docs/screenshots/v5-takeover-*.png` |
| **Phase 4** | Thu thập/chuẩn bị dataset đơn thuốc in máy thực tế, benchmark OCR baseline | **CHƯA BẮT ĐẦU** | Cần thực hiện tiếp |
| **Phase 5** | Fine-tune YOLOv8n phát hiện dòng thuốc, benchmark VietOCR, tối ưu parser theo lỗi đo được | **CHƯA BẮT ĐẦU** | Cần GPU/dataset/model thật |
| **Phase 6** | Tích hợp model YOLOv8 + VietOCR thật vào FastAPI, đo end-to-end thực tế | **CHƯA BẮT ĐẦU** | Phụ thuộc Phase 4–5 |
| **Phase 7** | Security/RBAC audit cuối, diễn tập demo, hoàn thiện tài liệu bảo vệ | **CHƯA BẮT ĐẦU** | Sau Phase 4–6 |

---

## 3. Quy tắc nghiệp vụ V5.0 ĐÃ KHÓA (Cần tuân thủ khi tư vấn)

Khi tư vấn cho chủ dự án, **không** đề xuất các ý tưởng vi phạm các quy tắc đã chốt sau:

1. **Chỉ có 2 vai trò trong luồng mới: `USER` và `ADMIN`.**
   - Không khôi phục `SCR-21_PharmacistWorkspace` hay quy trình dược sĩ phê duyệt để mở bán thuốc kê đơn online.
   - Tài khoản `PHARMACIST` cũ và bảng `prescription_review_audit` vẫn giữ nguyên trong DB để bảo toàn lịch sử, nhưng endpoint ghi duyệt đơn cũ trả về `410 REVIEW_WORKFLOW_RETIRED` và UI không cho tài khoản `PHARMACIST` vào luồng mua mới.
2. **Phân loại & điều kiện bán trực tuyến:**
   - Phân loại thuốc: `OTC`, `RX`, `UNKNOWN`. Sản phẩm mới tạo hoặc sau migration mặc định `UNKNOWN` và `online_sale_allowed = 0` (fail-closed).
   - **Chỉ `OTC` có `online_sale_allowed = 1`, còn hàng và trong hạn mức mới được mua trực tuyến.**
   - `RX` (kể cả từng được dược sĩ duyệt trong lịch sử) và `UNKNOWN` **luôn bị chặn thanh toán trực tuyến** ở cả frontend lẫn backend.
   - Không dùng ảnh đơn thuốc tải lên hay kết quả AI để bỏ qua điều kiện chặn `RX` / `UNKNOWN`.
3. **Chính sách giới hạn mua (Purchase Restriction Policy):**
   - Cấu hình linh hoạt theo từng sản phẩm trong Admin (`max_purchase_quantity` theo đúng `medicines.unit` trong `purchase_limit_days` ngày). **Không hardcode 1 vỉ / 30 ngày.**
   - Tính theo rolling time window (`NOW() - INTERVAL days DAY`) trên các đơn đã thanh toán thành công (`PAID / PROCESSING / COMPLETED` + `payment.status = SUCCESS`).
   - Dùng chung hạn mức giữa luồng Giỏ hàng và luồng Đơn thuốc AI; backend kiểm tra lại ở mọi điểm ghi và khóa dòng `users` khi thanh toán để chống race condition.
   - Nếu đơn vị bán (`unit`) bị đổi và lịch sử cũ có `unit_snapshot` khác -> fail-closed (`PURCHASE_UNIT_CHANGED`), không tự quy đổi vỉ/hộp/viên.
4. **AI Prescription (Đơn in máy):**
   - Chỉ hỗ trợ **đơn thuốc in máy**, không nhận diện chữ viết tay.
   - AI chỉ trích xuất tên thuốc, hàm lượng, số lượng (nullable nếu không rõ), đơn vị, dạng bào chế, `raw_text`, cảnh báo. **AI không chẩn đoán bệnh, không kê đơn, không tự suy luận liều dùng, không tự thay thế thuốc, không tư vấn điều trị.**
   - Người dùng bắt buộc phải tự kiểm tra và bấm xác nhận (`confirm`), sau đó mới tạo đơn nháp (`DRAFT`) cho các dòng `OTC` hợp lệ.
5. **Thanh toán giả lập (`MOCK`):**
   - Chỉ hỗ trợ phương thức `MOCK` (không thu tiền thật, không vẽ form thẻ VISA/NAPAS hay cam kết giao hàng 2h / chứng nhận GPP / Bộ Y Tế chưa kiểm chứng).

---

## 4. Hiện trạng kỹ thuật & Kiểm thử đã xác minh

### A. Kết quả kiểm thử sau lần sửa code cuối (trên `ai_pharmacy_test`)
- **Flutter:** `flutter analyze --no-pub` → **0 lỗi**; `flutter test --no-pub` → **31 PASS**; `flutter build web --no-pub` → **PASS**.
- **Core Backend:** `dart analyze` → **0 lỗi/cảnh báo** (chỉ có info lint); `dart test` → **42 PASS, 1 skipped**; chạy riêng `V5_DB_INTEGRATION=1 dart test test/v5_payment_insert_rollback_test.dart` → **1 PASS**.
- **AI Service:** `pytest tests -q -o addopts=''` → **59 PASS**.
- **Guarded Integration Suites (`ai_pharmacy_test`):**
  - `scripts/test_assert_test_database.py`: **2 PASS**
  - `scripts/v5_migration_verify.py`: **PASS (`V5_MIGRATION_VERIFY_PASS`)**
  - `scripts/phase1_integration_test.py`: **PASS (`PHASE1_INTEGRATION_PASS`)**
  - `scripts/phase2_integration_test.py`: **PASS (`PHASE2_INTEGRATION_PASS`)**
  - `scripts/v5_policy_integration_test.py`: **PASS (`V5_POLICY_SMOKE_PASS`)**
- **Browser E2E & Responsive QA (Playwright Chromium):** Đã kiểm tra và chụp ảnh trực quan ở các kích thước `360x800`, `390x844`, `768x1024`, `1280x800`, `1440x900` (`docs/screenshots/v5-takeover-*.png`) cho Login/Register, Home/Catalog, Product Detail (OTC limit + `Có thể mua lại từ:`, RX/UNKNOWN block), Cart, Checkout/Order Detail (`MOCK`), Orders, Profile, Scan/History/Review (dùng `mock-test-fixture`), và Admin Workspace (đủ 7 mục Sidebar/Drawer gồm `Đăng xuất`, tạo/sửa thuốc V5, tìm kiếm & cập nhật tồn kho, quản lý đơn hàng, giám sát AI).

### B. Trạng thái Database, Git & Môi trường hiện tại
- **Database chính (`ai_pharmacy`):**
  - **Vẫn đang ở schema Phase 1 (13 bảng)**, chưa chạy `002_phase2.sql` và `003_v5_purchase_policy.sql` để giữ an toàn tuyệt đối theo quy tắc dự án.
  - Có 24 thuốc mẫu, **24/24 thuốc có `image_url = NULL`** (chưa có ảnh sản phẩm thật; UI hiển thị icon thuốc trung tính).
  - Có bản backup an toàn nằm tại `.local/backups/ai_pharmacy_20261129_162607.sql.gz` (đã gitignore).
  - Lưu ý lịch sử: trong Phase 1 từng có 1 lần smoke test ghi nhầm 4 đơn/thanh toán + 2 user test vào `ai_pharmacy` (xem chi tiết ở `docs/PHASE1_DB_INCIDENT_REPORT.md`), sau đó đã khóa guard chặt và bảo toàn nguyên trạng.
- **Database test (`ai_pharmacy_test`):**
  - Đã áp dụng đầy đủ `002_phase2.sql` và `003_v5_purchase_policy.sql`, đã kiểm thử toàn bộ Phase 1–3.
- **MySQL Trigger `ERROR 1419` (đã xử lý):**
  - Trên MySQL server đang bật `log_bin = 1` và `log_bin_trust_function_creators = 0`, user ứng dụng không có quyền `SUPER` nên `CREATE TRIGGER` trong `db/seed.sql` bị từ chối (`ERROR 1419`).
  - Đã kiểm tra `MedicineRepository.create` và `MedicineRepository.update` là 2 đường ghi duy nhất ở backend và đều tự động cập nhật `search_key = name.toLowerCase().trim()`. Kiểm tra trên `ai_pharmacy_test` cho thấy `0` bản ghi thiếu `search_key`. Do đó technical debt này đã được xử lý an toàn ở tầng ứng dụng.
- **Git & Server:**
  - Code Phase 0–3 đã được đẩy sạch lên `https://github.com/Truong-Cong-Tien-Dat/ai-pharmacy.git` (nhánh `main`, commit `ec2174b`), loại trừ hoàn toàn `backend/.env`, `.local/`, `*.sql.gz`, `backend/storage/`, `app/build/`, `.logs/`.
  - Toàn bộ server demo (`8000`, `8081`, `8765`) hiện **đã dừng** theo yêu cầu chủ dự án.

---

## 5. Các khoảng trống còn lại (Chưa thuộc Phase 3 / Cần làm tiếp)

1. **Chuyển sang môi trường chạy thật (khi chủ dự án sẵn sàng):**
   - Tạo backup mới cho `ai_pharmacy`, chạy có kiểm soát 2 migration `002_phase2.sql` và `003_v5_purchase_policy.sql` lên `ai_pharmacy` (hoặc tạo DB sạch theo schema + migration mới).
   - Dùng tài khoản `ADMIN` phân loại các thuốc `OTC` hợp lệ và bật `online_sale_allowed` + hạn mức mua (vì sau migration tất cả mặc định `UNKNOWN` và tắt bán online).
2. **Ảnh sản phẩm thật:**
   - Hiện chưa có ảnh sản phẩm thật (tất cả `image_url = NULL`). Cần chuẩn bị bộ ảnh/URL hợp lệ cho danh mục thuốc và bổ sung ô nhập `image_url` (hoặc upload ảnh) trong màn hình `Admin -> Quản lý thuốc` nếu muốn quản trị viên cập nhật qua UI.
3. **AI Pipeline thật (Phase 4 → Phase 6):**
   - Hiện mới chạy fallback engine + `pytest` (59 tests) và test giao diện review bằng `mock-test-fixture`.
   - Chưa có dataset đơn thuốc in máy gán nhãn chuẩn, chưa fine-tune `YOLOv8n` phát hiện dòng thuốc, chưa benchmark `VietOCR` trên dữ liệu thật và chưa đo độ chính xác thực tế (F1 / CER / WER / row recall).
4. **Môi trường Mobile thật (Android):**
   - Phase 3 đã verify responsive Mobile (`360px`, `390px`) và Tablet (`768px`) trên Flutter Web + Playwright Chromium; chưa chạy build APK và test trực tiếp trên thiết bị/emulator Android thật (chụp ảnh camera thật).

---

## 6. Tài liệu tham chiếu chính trong repository

- Quy chuẩn & thiết kế gốc: `AI_PHARMACY_CODEX_MASTER_SPEC.md`, `docs/AI_PHARMACY_SPEC_V5.md`, `docs/V5_API_CONTRACT.md`, `docs/PHASE3_UI_DESIGN_GUIDE.md`
- Mapping & audit Figma: `docs/FIGMA_SCREEN_MAPPING.md`, `docs/FIGMA_LOGIC_AUDIT.md`
- Báo cáo nghiệm thu & bàn giao: `docs/PHASE1_ACCEPTANCE_REPORT.md`, `docs/PHASE2_ACCEPTANCE_REPORT.md`, `docs/PHASE3_1_ACCEPTANCE_REPORT.md`, `docs/PHASE3_ACCEPTANCE_REPORT.md`, `docs/ANTIGRAVITY_TAKEOVER.md`, `docs/HANDOVER.md`, `docs/PHASE3_PROGRESS.md`

---

## 7. Gợi ý cách dùng file này với Gemini Pro

Bạn có thể gửi kèm file `AI_PHARMACY_GEMINI_BRIEFING.md` này cho **Gemini Pro** và mở đầu bằng prompt mẫu sau:

> *"Đây là tài liệu tóm tắt toàn bộ quá trình và tiến độ hiện tại của dự án AI Pharmacy (V5.0) của tôi. Hãy đọc kỹ các quy tắc nghiệp vụ V5.0 đã khóa, kiến trúc stack (Flutter + Dart Frog + MySQL + FastAPI + YOLOv8/VietOCR) và trạng thái hoàn thành Phase 3. Từ bây giờ hãy đóng vai cố vấn kỹ thuật / hướng dẫn đồ án cho tôi — không đề xuất đổi stack hoặc quay lại luồng Dược sĩ cũ. Trước tiên hãy xác nhận bạn đã nắm đúng hiện trạng và gợi ý cho tôi lộ trình hợp lý cho Phase 4 (Dataset & AI thật) hoặc chuẩn bị chạy bản thật."*
