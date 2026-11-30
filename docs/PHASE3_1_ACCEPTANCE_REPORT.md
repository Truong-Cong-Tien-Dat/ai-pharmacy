# AI Pharmacy V5 — Phase 3.1 Acceptance Report

Date: 2026-11-29. **Business logic gate: PASS on `ai_pharmacy_test`.** This is a test-environment gate, not approval to migrate the main database or a clinical/real-AI validation. Phase 3.0 Figma audit and later UI phases remain incomplete.

## Safety and migration

- Migration `003_v5_purchase_policy.sql` was applied only to `ai_pharmacy_test` using explicit `MYSQL_DATABASE=ai_pharmacy_test` and direct `SELECT DATABASE()` verification. Existing medicine records defaulted to online sale disabled. No historical prescription review table/column was removed.
- `scripts/v5_migration_verify.py` PASS: policy columns/defaults, indexes and legacy review storage present on attested test DB.
- `scripts/test_assert_test_database.py`: 2 PASS for wrong/missing database guard. Every write-capable integration script calls the backend and direct SQL guard before writes. The main `ai_pharmacy` DB was not changed.

## Business evidence

Guarded `scripts/v5_policy_integration_test.py` PASS on test DB: eligible OTC purchase; Rx/UNKNOWN/offline denial; 1 unit/30 days and 2 units/7 days; purchases after expiry; controlled exact SQL cutoff predicate at 7, 30 and 45 days (one second before cutoff still counted, exactly at cutoff and after excluded); multiple paid orders; cart↔mock AI shared limit; AI draft create/checkout/pay; stale pending order and stale AI draft policy rechecks; unit change fail-closed; simultaneous separate-order payments (one success, one 409); duplicate payment; price/stock rollback; historical pharmacist-approved Rx order and draft still blocked; USER/ADMIN/legacy PHARMACIST authorization; retired pharmacist review write returns 410. Synthetic `mock-test-fixture` prescription rows were not presented as OCR results.

Read-only `GET /api/v1/medicines/{id}/eligibility` was exercised before and after rolling-window expiry. It reports reason, bought/remaining quantities, configured unit/period and next eligible MySQL local time with UTC offset. Every write repeats the policy check; preview does not grant permission.

Dedicated guarded Dart/MySQL integration test `V5_DB_INTEGRATION=1 dart test test/v5_payment_insert_rollback_test.dart` PASS. An injected failure at the actual payment INSERT point left the order `PENDING_PAYMENT`, inventory unchanged and no payment row. The test is skipped during ordinary `dart test` unless explicitly enabled.

Updated prior regressions: `scripts/phase1_integration_test.py` PASS with explicit V5 OTC test fixture policy; `scripts/phase2_integration_test.py` PASS with V5 Rx/UNKNOWN and retired-review expectations, retaining search-key, matching, missing-quantity, private image, classification-change and ownership checks. Obsolete assumption “approved Rx can pay online” was replaced by explicit denial; old review records were retained.

Backend `dart test`: 42 PASS, 1 integration test skipped by default. Backend `dart analyze`: exit 0, info-level style lints only, no errors or warnings. Flutter `flutter test`: 22 PASS; `flutter analyze`: no issues. AI Service `/tmp/aipharmacy_phase3_venv/bin/python -m pytest -q`: 59 PASS outside sandbox; inside sandbox Starlette TestClient hung, while a focused `/health` test and full suite passed outside. Dependencies were installed only in the isolated `/tmp` venv.

## Limits and follow-up

- Exact rolling cutoffs were tested with controlled SQL timestamps using the same strict `>` predicate as production; there is no test-only API clock override. API expiry was tested by backdating a synthetic test payment by 31 days and by 8 days for a 7-day policy.
- Current MySQL test server uses `SYSTEM` timezone, system `+07`, and both payment `created_at` and policy `NOW()` use MySQL local time. A production timezone migration requires historical timestamp review.
- Historical paid order items without `unit_snapshot` fail closed when a new limit applies; no unit conversion is inferred. Review such rows before enabling limits for affected real accounts.
- ERROR 1419 search-key triggers remain technical debt. Source-backed search-key insert/rename regression passed; V5 purchase checks do not rely on those triggers.
- No trained/validated real AI model or clinical accuracy claim. Existing seeded product classifications and generated test fixtures are not clinical validation.
- Original Figma file was not edited. Detailed design-context/screenshot audit is only 5/40 frames; complete each remaining screen group before implementing it. Overall Phase 3 gate remains open.

No commit, push, merge, deploy, main DB reset or main DB write was performed.
