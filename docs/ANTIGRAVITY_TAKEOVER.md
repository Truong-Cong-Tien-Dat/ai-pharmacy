# Antigravity Project Takeover — AI Pharmacy V5.0

Date: 2026-11-30
Previous agents: OpenCode (Phases 0–2), Codex (Phase 3.0–3.1 + initial V5 UI/QA)
Takeover agent: Antigravity

## 1. State at Takeover
- **Workspace**: `/home/dat/Documents/TestDANC/flashflow` (no `.git` repository present; no reset/discard/commit/push/deploy performed).
- **Main database (`ai_pharmacy`)**: Untouched.
- **Test database (`ai_pharmacy_test`)**: Migrations `002_phase2.sql` and `003_v5_purchase_policy.sql` applied; Phase 3.1 business gate already passed.
- **Figma**: Read-only reference `qsQTOyclXJ2RJIcHL0U5Sg`; all 40/40 top-level frames previously audited in `docs/FIGMA_LOGIC_AUDIT.md`. Original Figma unchanged.
- **What Codex reported vs. what remained open**:
  - Codex reported `flutter analyze` 0 issues, `flutter test` 30 PASS, `flutter build web` PASS, backend `dart test` 42 PASS, AI `pytest` 59 PASS, and Phase 1/2/V5 integration regressions PASS.
  - Open items remaining at takeover: UI completion gaps (`AdminScreen` missing `Đăng xuất` in sidebar/drawer, `AdminScreen` Inventory tab missing search/pagination and Orders/AI tabs missing desktop width constraint, `CustomerShell` desktop nav labels, `ReviewScreen` missing V5 `sale_classification`/`online_sale_allowed` badges & RX warning & unknown-quantity `onChanged` & `removeItem` `status='REJECTED'` bug & missing-quantity bullet in `_IssueNotice`, `ScanPrescriptionScreen` narrow upload box & bottom bar alignment on Desktop, `MedicineDetailScreen` missing retry/next-eligible-time display, `OrderDetailScreen` missing explicit MOCK notice card & network error retry), full Admin create/edit/inventory E2E in browser, full AI review/confirm/draft/checkout/pay E2E in browser, MySQL trigger `ERROR 1419` disposition, and final Phase 3 Acceptance Report.

## 2. Changes Made During Takeover
- **Backend**:
  - `backend/lib/src/utils/medicine_matcher.dart`: Added `saleClassification` and `onlineSaleAllowed` to `MatchCandidate` JSON serialization.
  - `backend/lib/src/services/prescription_service.dart`: Included `m.sale_classification` and `m.online_sale_allowed` in `_matchMedicine` and `_itemsOf` / `PrescriptionItemResult.toJson()`.
- **Frontend (Flutter)**:
  - `app/lib/shared/models/models.dart`: Added `saleClassification`, `onlineSaleAllowed`, and `canPurchaseOnline` to `MedicineSuggestion` and `PrescriptionItem`; added `status` parameter to `PrescriptionItem.copyWith`.
  - `app/lib/features/prescription/providers/prescription_provider.dart`: Fixed `removeItem` to set `status: 'REJECTED'` (previously stayed `MATCHED`/`NOT_FOUND` with cleared medicine); preserved OCR metadata & V5 eligibility in `selectSuggestion`; added `hasIneligibleMatchedItems` and `canCreateEligibleOrder`.
  - `app/lib/features/prescription/screens/review_screen.dart`: Centered layout at `maxWidth: 960` (list + bottom action bar); added V5 `OTC`/`Rx`/ineligibility badges and `_V5EligibilityNotice`; fixed unknown-quantity input via `_UnknownQuantityField` (`onChanged` instead of `onSubmitted`-only); added missing-quantity bullet to `_IssueNotice`; handled already-confirmed and ineligible-only confirmation paths.
  - `app/lib/features/prescription/screens/scan_screen.dart`: Stretched upload box and bottom action bar cleanly within `maxWidth: 760` on Desktop.
  - `app/lib/features/prescription/screens/prescription_history_screen.dart`: Centered list within `maxWidth: 960`.
  - `app/lib/shared/widgets/customer_shell.dart`: Matched locked Desktop nav labels (`Trang chủ`, `Danh mục thuốc`, `Quét đơn thuốc`, `Đơn hàng`) while preserving compact Mobile bottom nav (`Trang chủ`, `Danh mục`, `Quét đơn`, `Đơn hàng`, `Tài khoản`).
  - `app/lib/features/medicine/screens/medicine_detail_screen.dart`: Displayed eligibility check retry prompt even when purchase limit is disabled, and displayed `Có thể mua lại từ: ...` when `nextEligibleLocalAt` is present.
  - `app/lib/features/cart/screens/cart_screen.dart`: Full-width summary CTA with disabled-state guidance; surfaced `removeItem` API errors.
  - `app/lib/features/order/providers/order_provider.dart` & `app/lib/features/order/screens/order_detail_screen.dart`: Distinguished network errors from 404 (`detailError` + retry), added explicit `Thanh toán giả lập (MOCK) — Không thu tiền thật` card, and centered bottom action bar at `maxWidth: 960`.
  - `app/lib/features/admin/admin_screen.dart`: Added `Đăng xuất` (with confirmation dialog) as the 7th item in both Desktop sidebar and Mobile drawer; added search & load-more pagination to Inventory tab; centered Orders and AI Monitoring tabs at `maxWidth: 1180`; added category dropdown initialValue guard, description field in medicine editor, and responsive title sizing on Categories tab.
  - `app/test/widget_test.dart`: Updated `removeItem` regression test to verify `isRejected == true` and `needsChoice == false`; added test for V5 `sale_classification` / `online_sale_allowed` parsing on `PrescriptionItem` and `MedicineSuggestion`.

## 3. Verified Test Results (Post-Final-Edit)
- `flutter analyze --no-pub`: **0 issues**
- `flutter test --no-pub`: **31 PASS**
- `flutter build web --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:8081`: **PASS**
- Backend `dart analyze`: **0 errors/warnings** (info-level style lints only)
- Backend `dart test`: **42 PASS, 1 skipped** (default skip for `V5_DB_INTEGRATION`)
- Backend `V5_DB_INTEGRATION=1 MYSQL_DATABASE=ai_pharmacy_test dart test test/v5_payment_insert_rollback_test.dart`: **1 PASS**
- AI Service `pytest tests -q -o addopts=''`: **59 PASS**
- `scripts/test_assert_test_database.py`: **2 PASS**
- `scripts/v5_migration_verify.py` (attested `ai_pharmacy_test`): **PASS** (`V5_MIGRATION_VERIFY_PASS`)
- `scripts/phase1_integration_test.py` (attested `ai_pharmacy_test`): **PASS** (`PHASE1_INTEGRATION_PASS`)
- `scripts/phase2_integration_test.py` (attested `ai_pharmacy_test`): **PASS** (`PHASE2_INTEGRATION_PASS`)
- `scripts/v5_policy_integration_test.py` (attested `ai_pharmacy_test`): **PASS** (`V5_POLICY_SMOKE_PASS`)

## 4. Browser E2E & Visual QA (Playwright Chromium on `ai_pharmacy_test`)
Screenshots captured under `docs/screenshots/v5-takeover-*.png` and directly inspected:
- **Auth & Responsive**: `v5-takeover-login-1440.png`, `v5-takeover-login-360.png`.
- **Admin E2E**: `v5-takeover-admin-dashboard-1440.png`, `v5-takeover-admin-create-medicine-dialog-1440.png`, `v5-takeover-admin-medicine-created-1440.png`, `v5-takeover-admin-inventory-1440.png`, `v5-takeover-admin-orders-1440.png`, `v5-takeover-admin-ai-1440.png`, `v5-takeover-admin-drawer-360.png`. Verified 7-item sidebar/drawer order including `Đăng xuất`, medicine create (`OTC`, `TEST_E2E_TAKEOVER`, `2 Vỉ / 14 ngày`), edit, inventory search & update (`30 -> 25`), and logout.
- **Customer & Purchase Restriction E2E**: `v5-takeover-home-1440.png`, `v5-takeover-home-768.png`, `v5-takeover-home-360.png`, `v5-takeover-detail-otc-limit-1440.png`, `v5-takeover-cart-1440.png`, `v5-takeover-checkout-1440.png`, `v5-takeover-order-paid-1440.png`, `v5-takeover-detail-limit-retry-390.png`, `v5-takeover-orders-1440.png`, `v5-takeover-profile-390.png`.
- **AI Prescription E2E**: `v5-takeover-scan-selected-1280.png`, `v5-takeover-scan-fallback-error-1280.png`, `v5-takeover-scan-fixed-1280.png`, `v5-takeover-ai-history-390.png`, `v5-takeover-ai-review-v5-rx-fixed-390.png`, `v5-takeover-ai-review-otc-ready-1440.png`, `v5-takeover-ai-order-paid-390.png`. Note: web image upload exercised live against FastAPI fallback engine (no RapidOCR/VietOCR installed); `ReviewScreen` -> confirm -> draft -> checkout -> MOCK pay exercised using an explicit `mock-test-fixture` prescription row in `ai_pharmacy_test`.

## 5. MySQL Trigger `ERROR 1419` Disposition
- Verified `@@log_bin = 1`, `@@log_bin_trust_function_creators = 0`, and `SHOW TRIGGERS FROM ai_pharmacy_test` is empty.
- Verified `MedicineRepository.create` and `MedicineRepository.update` are the sole backend write paths for `medicines`, both maintaining `search_key = name.toLowerCase().trim()`.
- Verified `SELECT COUNT(*) FROM ai_pharmacy_test.medicines WHERE search_key IS NULL OR search_key = ""` returned `0`, and `phase2_integration_test.py` passed `create maintains search_key without trigger` and `rename maintains search_key without trigger`.
- **Disposition**: Resolved safely at the application layer without altering global MySQL settings or granting `SUPER`. Only direct manual SQL inserts bypassing the backend require `search_key` to be set explicitly or updated afterward (as `db/seed.sql` already does at lines 160–162).

## 6. Remaining Limitations / Next Steps
- Phase 4 (Dataset Preparation & real YOLOv8/VietOCR evaluation) has not started; current AI demo uses the fallback engine and synthetic fixtures for end-to-end UI testing, so no clinical or OCR accuracy claim is made.
- Production database `ai_pharmacy` has not been migrated; run reviewed V5 migration only after owner approval and backup verification.
