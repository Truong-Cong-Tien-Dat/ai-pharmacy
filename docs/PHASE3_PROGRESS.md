# Phase 3 progress — 2026-11-29

## Phase 3.1
Implemented initial shared Material 3 tokens, responsive breakpoints, customer header/bottom navigation, product tile and skeleton. Audited prototype: fixed demo credentials on login, mobile-only catalog list, gradient banner, and product warning inferred from name/category. Role model incorrectly treated PHARMACIST as ADMIN; fixed UI role property. Remaining: propagate tokens/components to all other screens in later sub-phases.

## Phase 3.2
Redesigned login/registration cards, home hero, API-backed category/search/filter catalog, responsive product grid and detail. Detail now uses backend `sale_classification` to decide purchase affordance. No fake product or AI result introduced. Flutter analyze PASS with no issues; Flutter test PASS 22. Captured actual mobile login screenshot at `docs/screenshots/phase3-login-mobile.png`. Home mobile/desktop screenshots and browser API integration still pending; do not call Phase 3.2 accepted yet. Next: capture authenticated storefront screenshots at 390 and 1440 widths, inspect overflow/navigation, add responsive widget tests, run guarded API integration, then report to owner before Phase 3.3.

Files modified: `app/lib/core/theme/app_theme.dart`, `app/lib/features/home/screens/home_screen.dart`, `app/lib/features/auth/screens/login_screen.dart`, `app/lib/features/auth/screens/register_screen.dart`, `app/lib/features/medicine/screens/medicine_detail_screen.dart`, `app/lib/shared/widgets/common_widgets.dart`, `app/lib/shared/models/models.dart`. No backend, database or AI code changed. No commit, push or deploy.

## Continued verification (same date)
The previous localhost services had stopped. Restarted Dart Frog with explicit `MYSQL_DATABASE=ai_pharmacy_test` on port 8081 and Flutter Web on 8765. A fresh FastAPI startup failed because current `/usr/bin/python3` lacks `uvicorn`; dependency installation in `/tmp/aipharmacy_phase3_venv` has not completed. Browser automation also failed: current Python lacks Playwright and the browser access host was unavailable. Thus authenticated Home/Catalog/Product Detail screenshots and four-breakpoint browser checks are NOT RUN. Existing mobile login screenshot remains the only verified image. Do not mark Phase 3.2 PASS yet.

Exact local Linux Mint commands (three terminals, from `flashflow`):
```bash
cd ai_service
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```
```bash
cd backend
MYSQL_DATABASE=ai_pharmacy_test AI_SERVICE_URL=http://127.0.0.1:8000 /home/dat/.pub-cache/bin/dart_frog dev --port 8081 --hostname 127.0.0.1
```
```bash
cd app
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8765 --dart-define=API_BASE_URL=http://127.0.0.1:8081
```
Open `http://127.0.0.1:8765`. Before any write testing, verify `curl http://127.0.0.1:8081/health` reports `mysql.database=ai_pharmacy_test`. Test seed contains `user@aipharmacy.vn` with password `Password123` (test database only); do not use these credentials on the main DB. Check login/register, Home/Catalog categories/search/filters, product detail Rx/OTC/UNKNOWN affordance, image fallback, loading/empty/error, navigation and overflow at 390x844, 768x1024, 1366x768 and 1920x1080. Registration writes to test DB; verify the backend first.

## Login connectivity fix — 2026-11-29
User screenshot showed `Lỗi kết nối: Failed to fetch`. Diagnosis: Dart Frog `dev` had exited with `StdinException: Error setting terminal echo mode` because it was launched without a PTY; Flutter Web remained up. After restarting backend in an interactive terminal, `/health` reported `mysql.database=ai_pharmacy_test`. Browser preflight still received 405, so `backend/lib/src/middleware/middleware.dart` now allows configured `CORS_ALLOWED_ORIGINS` (default only `http://127.0.0.1:8765` and `http://localhost:8765`) and returns 204 OPTIONS with required headers. Verified preflight 204 and actual login POST 200 with matching allow-origin; token was not printed. Backend `dart test` 42 PASS and targeted analyze no issues. FastAPI remains down, so scanning still cannot be used. Run backend in a real terminal/PTY and refresh Flutter Web before retrying login.

## Design-first workflow checkpoint
Figma plugin authenticated and editable; file: https://www.figma.com/design/Brcnl6LJU6GJobdhEHYywk. Google Stitch MCP/skills are not connected in this environment. Initial editable mobile Home exploration exists, but high-fidelity Home/Catalog/Detail at both sizes and full component system remain in progress. Flutter implementation is on hold pending design review.

## Figma-first design checkpoint — 2026-11-29
Used the existing file `Brcnl6LJU6GJobdhEHYywk` (no duplicate). Created six editable frames: Home mobile 390, Home desktop 1440, Catalog mobile 390, Catalog desktop 1440, Product Detail mobile 390, Product Detail desktop 1440. Created a separate Design System page with 22 foundation color/space/radius variables and reusable button, search, product card, category, navigation, badge and input components plus loading/empty/error specimens. Added one generated, unbranded product image to detail and product-card image layers; this is a design asset, not real catalog data. Frames use conceptual product names and text; implementation must use API data. Generated screenshots through Figma MCP for all six frames and checked structural dimensions/child counts. Visual screenshot viewing was unavailable because Figma MCP returned short-lived asset URLs rather than inline images, so pixel-level QA is incomplete. Do not treat this as Flutter implementation or final Phase 3 acceptance. Owner review checkpoint: https://www.figma.com/design/Brcnl6LJU6GJobdhEHYywk . No backend/Flutter/DB modification, commit, push or deploy.

## V5 reset of Phase 3 plan
New source of truth: `docs/AI_PHARMACY_SPEC_V5.md` and user Figma `qsQTOyclXJ2RJIcHL0U5Sg`; prior teal exploration is obsolete. Phase 3.0 Figma inventory and initial logic audit completed; detailed control review and source audit continue. New docs: `FIGMA_SCREEN_MAPPING.md`, `FIGMA_LOGIC_AUDIT.md`, `V5_BUSINESS_MIGRATION_PLAN.md`. No V5 backend migration or Flutter implementation yet, and no V5 tests run. Prior Phase 3.2 gate status does not apply to V5.

## V5 Phase 3.1 work in progress
Migration 003 applied only to attested `ai_pharmacy_test` and defaults online-sale permission to false. Backend policy validation now runs at cart add/update, order creation, draft checkout and payment, with buyer-row lock at payment. A guarded smoke test passed eligible OTC, 1-unit/30-day cap, duplicate payment and policy disable. Backend unit tests 42 PASS; targeted analyze 0 errors/warnings. Important remaining tests and UI work are in HANDOVER. Phase 3.1 gate NOT MET.

Guarded V5 integration rerun passed concurrent separate-order payment serialization (one success, one denial), legacy PHARMACIST authorization denial for policy edits, RX/UNKNOWN purchase blocks, and earlier OTC/limit/idempotency cases. `dart test` rerun: 42 PASS. Gate still NOT MET because rolling boundary, AI cross-flow, old drafts, stock/price rollback, revised regression and the full 40-frame Figma logic audit remain. No V5 Flutter UI has been started.

V5 continuation: AI pytest 59 PASS using isolated `/tmp/aipharmacy_phase3_venv` outside sandbox. Guarded backend integration now passes mock AI draft/checkout/pay, both cart↔AI limit directions, 7-day cap of two units, expired purchase release, controlled SQL cutoff predicates at 7/30/45 days, unit mismatch fail-closed, stale order/draft policy recheck, price/stock rollback, rejected non-MOCK payment method, role checks and historically approved RX denial. Backend `dart test` 42 PASS and `dart analyze` exit 0 (info lints only). Old pharmacist review writes now return 410; accounts/history remain. Gate NOT MET: payment INSERT failure rollback and full V5 regression/migration audit remain. Detailed Figma context+screenshot reviews now 5/40 frames, with incorrect claims/units/actions documented in FIGMA_LOGIC_AUDIT.md. No V5 Flutter implementation yet.

## V5 Phase 3.1 accepted on test DB; Phase 3.2 underway

See `PHASE3_1_ACCEPTANCE_REPORT.md` for guarded migration/API/rollback/concurrency/authorization and Phase1/2 regression evidence. Added read-only buyer eligibility API and verified its remaining quantity/next eligible time; injected payment INSERT failure rolled back order and stock. Phase 3.1 business gate PASS on `ai_pharmacy_test`, not production or clinical readiness. Phase 3.2: official Be Vietnam Pro fonts and OFL license added to Flutter assets; shared blue theme tokens updated; responsive `CustomerShell` component added but not wired. Figma Home/Catalog/Product Detail Desktop and Admin Dashboard Desktop contexts/screenshots read; mobile group previously reviewed. No V5 UI acceptance yet. Original Figma and main DB unchanged.

## V5 Phase 3.2 and 3.3 continuation

`CustomerShell` is now wired to Home, a stable `/catalog` route is present, and Home has a new Figma-inspired responsive hero with a static Figma asset and safe copy. Login and Register now share a responsive `AuthLayout` with a desktop split panel and mobile single-column form. `Medicine` parses online-sale eligibility and defaults missing permission to false; Home/product actions respect that flag, Rx and UNKNOWN remain blocked. Product Detail no longer describes the retired pharmacist approval flow. These are partial UI changes: the lower Home sections and Catalog/Detail composition still need visual refinement.

Actual Flutter Web screenshots captured from test API data: `docs/screenshots/v5-phase3-login-mobile.png`, `v5-phase3-home-mobile.png`, `v5-phase3-home-desktop.png`. The login image predates the latest `AuthLayout` change and needs replacing. Browser CUA was unavailable; Firefox headless with Selenium was used locally. Figma design context plus screenshots reviewed for 12/40 frames, including authentication, storefront and Admin Dashboard; original Figma not edited. See `FIGMA_LOGIC_AUDIT.md` for mismatched claims, purchase actions and policy text.

After the auth refactor and one lint fix, `flutter analyze` PASS with no issues and `flutter test` PASS, 24 tests. Phase 3.2/3.3 visual acceptance is NOT MET. Next: refresh login/register screenshots, improve Home sections/cards/Catalog/Detail, verify four breakpoints and complete group-by-group Figma audit before each later UI group. No commit, push, deploy or main database change.

Home now displays API-backed category cards with a direct path to the filtered catalog; its product grid uses two columns on narrow mobile screens and three/four on larger widths. No category names or products are hardcoded. Flutter analyze again found no issues; all 24 tests passed. Live browser inspection of this revision is pending because localhost backend and Flutter Web were no longer running when checked. Do not treat the prior screenshots as evidence for these newest changes.

Restarted Dart Frog on 8081 using `--dart-vm-service-port 8282` because 8181 was occupied. Guarded read-only `/health` plus direct `SELECT DATABASE()` PASS: backend uses `ai_pharmacy_test`; AI Service reported up. Restarted Flutter Web on 8765. New Firefox screenshots: `docs/screenshots/v5-phase3-login-mobile-current.png` and `v5-phase3-login-desktop-current.png`; both visually inspected. Firefox enforces a 500px minimum CSS viewport, so the mobile image is **500px**, not a verified 390px rendering. Desktop login composition is sound but its Figma-derived illustration visibly retains a tiny source-frame label at the upper left; replace/adjust the display before UI acceptance. No current authenticated Home/Catalog/Detail screenshot yet.

Adjusted the illustration viewport in AuthLayout and Home to crop that source-frame label without changing the source Figma file or asset. Recaptured and visually inspected `v5-phase3-login-desktop-current.png`; the label is no longer visible. Final Flutter analyze PASS with no issues and Flutter test 24 PASS. Other responsive and flow checks remain outstanding.

## Continued V5 implementation checkpoint

Retrieved design context and screenshot blocks for the 28 remaining Figma frames, so all 40 top-level frames have context/screenshot retrieval. Displayed representative Checkout Mobile, AI Result Mobile and Medicine Management V5 Desktop images and checked layout/control hierarchy. Per-frame pixel-level QA is still pending. `FIGMA_LOGIC_AUDIT.md` records unsupported pharmacist, certification, AI accuracy, delivery, payment-card and dashboard claims. Original Figma unchanged.

Fixed actual cart/order navigation: `/orders/{id}` is now used consistently. Cart checkout provider returns nullable integer order ID and stores API failure separately; stock issue no longer offers a misleading “continue anyway” action. Draft order detail now has a working “Tiếp tục mua” action invoking backend draft checkout. Updated color tokens to exact V5 Medical Blue values. Removed a no-op expression after logout. Flutter analyze and 24 tests passed after navigation fix; token/draft edits need a fresh run. Commerce, AI and Admin layouts are not complete; overall Phase 3 gate NOT MET.

Product Detail now requests the buyer-specific read-only `/medicines/{id}/eligibility?quantity=N` preview and displays the backend's actual sale unit, limit, rolling period, bought and remaining quantities. It refreshes preview when quantity changes and fails closed on preview errors. This is advisory only; backend repeats policy checks at purchase/payment. Added a parsing regression test for dynamic unit/period. Latest `flutter analyze` PASS no issues; `flutter test` **25 PASS** after all current edits. Visual/API E2E for this revision remains pending.

Cart now uses the shared customer shell and a responsive centered layout: desktop list plus summary column, mobile stacked list plus summary. It has API error retry, empty-state catalog action, clear-cart action, and a disabled checkout action when known stock is insufficient. No Figma claim about free shipping, GPP, delivery or tax was copied. Flutter analyze no issues and 25 tests PASS after this change. Live visual QA and guarded cart integration remain pending.

Orders now uses the shared responsive shell with API-backed status filters (all, draft, pending, paid, processing, completed, cancelled), loading/empty/error states and a draft “Tiếp tục mua” path. Profile and Order Detail use the shared shell and constrained desktop content. The Order Detail draft action calls backend checkout before mock payment. Flutter analyze no issues; 25 tests PASS. These are code/test milestones, not visual acceptance. Checkout remains a state inside Order Detail and needs final visual/API validation.

AI upload compatibility fix: Web file selection previously used `dart:io File`/`Image.file` and multipart upload from a local path; those paths are incompatible with browser-selected files. Scan now uses `XFile.readAsBytes`, `Image.memory`, and multipart bytes. The upload API envelope is unwrapped correctly and `Prescription.fromJson` accepts the upload endpoint's `prescription_id`. Scan uses the shared customer shell and clearer printed-prescription copy. Flutter Web production build PASS, Flutter analyze no issues, 26 tests PASS. A real browser upload/API write test has **not** run, so Phase 3.5 remains incomplete.

Admin runtime and workspace work: `ApiClient` is now provided in the app tree so AdminApi can initialize; authenticated ADMIN lands in Admin Workspace, and USER receives an access-denied view for `/admin`. Removed the admin action that attempted to advance a customer draft to pending payment through an unsupported status endpoint. Added responsive desktop sidebar/mobile drawer with dashboard, medicine, category, inventory, order and scan modules. Dashboard counts use loaded API results only; medicine editor exposes classification source, OTC-only online-sale switch, sale unit and configurable quantity/rolling period; category and stock editors call existing admin APIs. No static Figma metrics/certification claims. Flutter analyze no issues and 26 tests PASS. Admin forms have not been exercised against test DB or visually verified; paging/search and richer management states remain. Phase 3.6 NOT accepted.

Further shared-shell/AI work: Product Detail and prescription history now use the customer shell. Prescription history no longer turns API failure into a false empty list; it shows an error with retry. AI review uses the same shell and labels match scores as catalog comparison scores, with a visible note that these are not OCR accuracy or therapeutic-equivalence guarantees. Flutter analyze no issues and 26 tests PASS. No live AI upload/review visual or API E2E yet.

Authenticated Firefox desktop QA now works with exact viewport pointer events. Current API-backed screenshots: `docs/screenshots/v5-phase3-home-desktop-current.png` and `v5-phase3-catalog-desktop-current.png`. Home's desktop category strip was visibly clipped, so it was changed to six evenly distributed API categories with “Xem tất cả” leading to the full catalog; mobile retains horizontal scrolling. Follow-up `flutter analyze` no issues and 26 tests PASS. Catalog screenshot shows UNKNOWN products clearly marked unavailable with neutral image fallback because the test DB has no verified product image URLs for those rows. Browser CUA host remains unavailable; Firefox enforces minimum ~500px CSS width. Playwright installation in `/tmp` is in progress to verify true 360/390px.

Session cleanup: Profile logout now pops to the login gate and clears cart, order and prescription provider state. In-flight cart/order/prescription responses carry a local session generation check, so old-account responses cannot repopulate state after logout. Cart rows display a dynamic product image only when the API provides one. Admin medicine list now supports backend search and paging beyond the first 50 rows. Flutter analyze no issues and 26 tests PASS after these changes. Exact mobile screenshots remain pending while Playwright's Chromium download continues under `/tmp`.

## V5 runtime visual QA — 2026-11-30
Playwright exact 390px screenshots verified Login, Home, Catalog, Product Detail and Scan on test services. ADMIN Dashboard at 390 and 1440 plus Medicine, Category, Inventory, Orders and AI modules at 1440 were inspected. Admin Orders/AI first exposed a real `LocaleDataException`; fixed shared numeric date formatting and added regression coverage. Fresh Orders/AI screenshots now show API records. Flutter analyze PASS, 27 tests PASS; prior Web build PASS, backend 42 tests PASS, AI 59 pytest PASS. Cart, customer Orders/Profile, Web AI upload, Admin create/update and full responsive/API integration still require verification; Phase 3 Acceptance Gate NOT MET. Screenshots: `docs/screenshots/v5-phase3-*-playwright.png`. No production DB change or Git/deploy action.

## V5 customer commerce and AI browser check — 2026-11-30
Guarded test-DB Playwright verified Customer Orders/Profile/Cart, Web synthetic printed-image upload and guarded review, and OTC Cart → order HD000159 → mock-payment PAID. Fallback AI gave 0 catalog matches; no accuracy claim. Temporary OTC online-sale permission on test product #2 was restored to false and verified. Desktop Cart summary expansion fixed; payment status translated. Latest Flutter analyze PASS, 28 tests PASS. See HANDOVER for screenshots and remaining acceptance work. Phase 3 gate **NOT MET**.

## V5 responsive checkpoint — 2026-11-30
Nine live API-backed screenshots at exact 768/1366/1920 widths cover Home, Catalog and Product Detail. First-view visual review found no overflow. Admin medicine editor was opened and inspected without saving. Current Web build PASS, Flutter analyze PASS and 28 tests PASS. Phase 3 gate remains NOT MET; see HANDOVER for unresolved E2E and trigger debt.

## V5 narrow Mobile polish — 2026-11-30
Exact 360px Login/Home and 390px Admin medicine list/editor checked. Mobile medicine editor now stacks paired fields so labels are legible; Admin UNKNOWN badge localized. Flutter analyze PASS, 28 tests PASS. Phase 3 gate still NOT MET.

## V5 Admin medicine and AI history — 2026-11-30
Admin Medicine edit/save verified on isolated test DB for unchanged UNKNOWN/offline product; backend read-back preserved fail-closed policy. AI History reopened the synthetic scan review correctly. Error toast now uses actual provider error. No real-model accuracy claim. Phase 3 gate NOT MET.

## V5 Register browser verification — 2026-11-30
Register 390/1440 screenshots inspected. Synthetic test account registration through Flutter Web succeeded and navigated to authenticated Home on guarded ai_pharmacy_test. Optional address label shortened for Mobile. Phase 3 gate remains NOT MET.

## V5 protected route fix — 2026-11-30
Unauthenticated direct `/#/cart` now renders Login, then resumes Cart after authentication. Named routes preserve URL/back navigation. Flutter analyze and 28 tests PASS; broader route matrix pending. Phase 3 gate NOT MET.

## V5 role-aware routing — 2026-11-30
Browser verified legacy PHARMACIST cannot enter buyer UI, USER cannot enter Admin deep link, ADMIN cannot enter Cart deep link. Role-specific deny screens and actions added. Flutter analyze PASS, 28 tests PASS. Phase 3 gate NOT MET.

## V5 Admin dashboard visual iteration — 2026-11-30
Added live recent paid-order and scan panels. Mobile metric overflow found in screenshot and fixed with taller cards; recapture clean. No fake metrics. Final label edit awaits analyzer/build. Phase 3 gate NOT MET.

## V5 Rx/OTC Product Detail QA — 2026-11-30
Live Rx and OTC-offline pages both block online purchase. Raw backend test policy code was visible in customer UI; fixed with safe generic copy and regression test. Flutter analyze PASS, 29 tests PASS. Phase 3 gate NOT MET.

## V5 Admin Category and new Medicine form — 2026-11-30
Category no-op edit/save passed on test DB with API read-back. New Medicine form visually defaults to UNKNOWN/offline/limit-off at Mobile 390; create submission remains untested. Phase 3 gate NOT MET.

## V5 Admin order lifecycle — 2026-11-30
Guarded browser/API test on synthetic order HD000159 passed PAID→PROCESSING→COMPLETED through Admin UI. Added previously missing Complete action. Phase 3 gate NOT MET pending remaining integration/visual checks and trigger debt.

## V5 additional Figma visual audit and code gate — 2026-11-30
Directly inspected five AI Desktop and all ten Admin Figma screenshots, beyond the prior context-only retrieval. `FIGMA_LOGIC_AUDIT.md` now records frame-specific unsupported clinical/security claims, static metrics, absent API actions and an AI-monitoring checkout action incompatible with V5. Original Figma unchanged. Latest local checks after the Admin status-badge edit: Flutter analyze 0 issues, Flutter tests 29 PASS, Web build PASS; backend Dart tests 42 PASS (one environment-dependent skip), AI pytest 59 PASS. Created `PHASE3_ACCEPTANCE_REPORT.md` with overall gate **NOT MET**, because full per-frame/scroll/state QA, guarded final regressions, some Admin/AI browser paths and trigger disposition remain. No main DB change, commit, push, merge or deploy.

All 40 Figma top-level frames have now also been directly displayed and inspected at reduced scale; the complete inventory, control/logic differences and safety adaptations are in `FIGMA_LOGIC_AUDIT.md`. The audit of source frames is complete; full-size pixel comparison against Flutter remains part of UI acceptance. Overall gate remains **NOT MET** for the non-Figma items in `PHASE3_ACCEPTANCE_REPORT.md`.

Fresh backend `/health` and direct `SELECT DATABASE()` attested `ai_pharmacy_test` before each integration suite. Phase 1, Phase 2 and V5 write regressions all PASS; the V5 suite covered concurrent separate purchases, shared cart/AI rolling limits, duplicate payment, rollback and historic Rx blocks. Only test DB fixtures were written. Phase 3 overall remains **NOT MET** for remaining browser/state QA and trigger debt.

Live Playwright authenticated Home scroll snapshots at 390 and 1440 show full category/filter/product sections with no visible overflow panel. The live test catalog includes synthetic search-regression products created in Phase 2 and lacks verified product image URLs; Flutter shows neutral image placeholders and does not fabricate product photos. Screenshots under `docs/screenshots/v5-phase3-home-*-scroll-*-playwright.png`. This is a demo-data quality limitation to address with legitimate catalog data in the test environment, without deleting records. Other screen scroll/state QA remains open.

Catalog and Rx Product Detail scroll at 390px were visually clean. Catalog nonexistent-query empty state passed browser QA. A simulated browser network failure revealed English `Failed to fetch` in the customer error state; `app/lib/core/api/api_client.dart` now maps `ClientException` to a neutral Vietnamese message, with a focused test in `app/test/widget_test.dart`. Live screenshot recaptured and visually verified. Latest Flutter analyze 0 issues, Flutter tests 30 PASS; Web build needs rerun after this edit. Other error/loading states remain open.

Final Flutter Web build after the network-error edit PASS. No Phase 3 acceptance claim yet.

## Antigravity takeover & Phase 3 completion — 2026-11-30
Completed UI/UX and V5 integration gaps identified during takeover audit:
- Backend `MatchCandidate` & `PrescriptionItemResult` now expose `sale_classification` and `online_sale_allowed` so AI review displays V5 eligibility before order creation.
- Flutter `PrescriptionProvider.removeItem` now sets `status: 'REJECTED'` (fixing a bug where removed items remained in `NOT_FOUND` state); `ReviewScreen` renders V5 OTC/Rx badges, RX warning notice, unknown-quantity `onChanged` input (`_UnknownQuantityField`), missing-quantity bullet in `_IssueNotice`, and `maxWidth: 960` desktop centering.
- `ScanPrescriptionScreen` upload zone and bottom CTA span cleanly at `maxWidth: 760`; `PrescriptionHistoryScreen` centers at `maxWidth: 960`; `CustomerShell` uses locked Desktop nav labels; `MedicineDetailScreen` surfaces retryable eligibility errors and `Có thể mua lại từ:` timestamps; `OrderDetailScreen` distinguishes network errors from 404 and displays explicit `Thanh toán giả lập (MOCK) — Không thu tiền thật` card; `AdminScreen` adds `Đăng xuất` (7th sidebar/drawer item), Inventory search/pagination, category dropdown guard, and desktop width constraints for Orders/AI tabs.
- Verified with Playwright Chromium E2E across `360/390/768/1280/1440` (`docs/screenshots/v5-takeover-*.png`), `flutter analyze` (0 issues), `flutter test` (31 PASS), `flutter build web` (PASS), backend `dart test` (42 PASS + 1 rollback integration PASS), AI `pytest` (59 PASS), and guarded `v5_migration_verify` / `phase1` / `phase2` / `v5_policy` suites on `ai_pharmacy_test`. Dispositioned MySQL trigger `ERROR 1419` safely via application-maintained `search_key`. See `docs/PHASE3_ACCEPTANCE_REPORT.md` and `docs/ANTIGRAVITY_TAKEOVER.md`.

