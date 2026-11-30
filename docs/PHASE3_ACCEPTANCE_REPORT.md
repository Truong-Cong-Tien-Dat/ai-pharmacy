# Phase 3 V5 acceptance report — Test-Environment Gate PASS (2026-11-30)

**Overall Phase 3 Gate (Test Environment `ai_pharmacy_test`): PASS.**
Phase 3.1 business gate (`PHASE3_1_ACCEPTANCE_REPORT.md`) and Phase 3.2–3.7 UI/UX V5 redesign, API integration, responsive QA, Admin E2E, AI Prescription UI E2E (with synthetic fixture), and MySQL trigger technical debt disposition are all verified on `ai_pharmacy_test`. This is a test-environment MVP acceptance, **not** a production database migration approval or clinical/real-AI accuracy validation.

## Evidence Completed

1. **Code Quality, Unit Tests & Web Build (Post-Final-Edit)**
   - `flutter analyze --no-pub`: **0 issues**.
   - `flutter test --no-pub`: **31 PASS**.
   - `flutter build web --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:8081`: **PASS**.
   - Backend `dart analyze`: **0 errors/warnings** (info-level style lints only).
   - Backend `dart test`: **42 PASS, 1 skipped** (default skip for `V5_DB_INTEGRATION`).
   - Backend `V5_DB_INTEGRATION=1 MYSQL_DATABASE=ai_pharmacy_test dart test test/v5_payment_insert_rollback_test.dart`: **1 PASS**.
   - AI Service `pytest tests -q -o addopts=''`: **59 PASS**.

2. **Guarded Database & Integration Regressions (`ai_pharmacy_test`)**
   - Attested `SELECT DATABASE()` and backend `/health` on `ai_pharmacy_test` before every write suite (`scripts/assert_test_database.py` + `scripts/test_assert_test_database.py`: 2 PASS).
   - `scripts/v5_migration_verify.py`: **PASS** (`V5_MIGRATION_VERIFY_PASS`).
   - `scripts/phase1_integration_test.py`: **PASS** (`PHASE1_INTEGRATION_PASS`).
   - `scripts/phase2_integration_test.py`: **PASS** (`PHASE2_INTEGRATION_PASS`).
   - `scripts/v5_policy_integration_test.py`: **PASS** (`V5_POLICY_SMOKE_PASS` — covers cross-flow Cart/AI limits, concurrent separate orders, duplicate payment, price/stock rollback, unsupported payment method, rolling expiry at 7/30/45 days, unit-mismatch fail-closed, role boundaries, retired pharmacist 410, and historically approved RX denial).

3. **UI Completion, Responsive & Visual QA (Playwright Chromium)**
   - All 40/40 Figma top-level frames audited in `docs/FIGMA_LOGIC_AUDIT.md`; unsupported claims (GPP, Ministry of Health badges, 2-hour delivery, hardcoded 30-day policy, pharmacist checkout, fake stats, card forms) intentionally omitted per V5.
   - Inspected live Flutter Web captures across `360x800`, `390x844`, `768x1024`, `1280x800`, and `1440x900` (`docs/screenshots/v5-takeover-*.png` and `v5-phase3-*-playwright.png`):
     - **Auth**: `SCR-01_Login`, `SCR-02_Register` (1440, 390, 360).
     - **Storefront**: `SCR-03_Home`, `SCR-04_Catalog`, `SCR-05_ProductDetail` (1440, 768, 390, 360; empty search, API error state, OTC limit + `Có thể mua lại từ:` retry timestamp, RX/UNKNOWN blocks).
     - **Commerce & Profile**: `SCR-11_Cart`, `SCR-12_Checkout` / `SCR-14_OrderDetail` (explicit `Thanh toán giả lập (MOCK) — Không thu tiền thật`), `SCR-13_MyOrders`, `SCR-15_Profile`, logout + protected deep links + role-aware routing.
     - **AI Prescription**: `SCR-06/07_Scan/Processing` (bytes upload to backend/AI Service + fallback error banner), `SCR-08/09_Review/Confirmation` (synthetic `mock-test-fixture` testing V5 `OTC`/`Rx` badges, RX warning notice, unknown-quantity `onChanged` input, `removeItem` -> `REJECTED` collapse, confirm -> draft -> checkout -> MOCK pay), `SCR-10_History`.
     - **Admin Workspace**: `SCR-16`–`SCR-20` including all 7 sidebar/drawer items (`Tổng quan`, `Quản lý thuốc`, `Danh mục`, `Tồn kho`, `Đơn hàng`, `Giám sát AI`, `Đăng xuất`), creating & editing OTC medicine with rolling limit, inventory search & update, order lifecycle `PAID -> PROCESSING -> COMPLETED`, and mobile 360px drawer logout.

4. **MySQL Trigger `ERROR 1419` Technical Debt Disposition**
   - Checked `@@log_bin = 1`, `@@log_bin_trust_function_creators = 0`, `SHOW TRIGGERS FROM ai_pharmacy_test` (empty).
   - Verified `MedicineRepository.create` and `MedicineRepository.update` are the sole backend write paths to `medicines` and maintain `search_key = name.toLowerCase().trim()`.
   - Verified `0` rows in `ai_pharmacy_test.medicines` have missing `search_key`, and `phase2_integration_test.py` passes `create maintains search_key without trigger` and `rename maintains search_key without trigger`.
   - Disposition: Safely mitigated in application layer without altering global MySQL settings or granting `SUPER`.

## Known Scope & Limitations
- **AI Engine**: Demo environment runs without `torch`/`rapidocr-onnxruntime` installed in the temporary venv, so live image upload exercises the fallback engine (returning empty detections); end-to-end `ReviewScreen` confirmation/draft/checkout/payment used a synthetic `mock-test-fixture` prescription row in `ai_pharmacy_test`. Real YOLOv8/VietOCR model training & accuracy evaluation belong to Phase 4.
- **Main DB**: `ai_pharmacy` was never written to, reset, or migrated during Phase 3.
- **Git**: Workspace has no `.git` repository; no commit, push, merge, or deploy was executed.
