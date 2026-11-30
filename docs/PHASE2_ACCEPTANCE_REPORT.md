# Phase 2 acceptance report — 2026-11-29

## Scope and database safety

Phase 2 business logic, API/AI contract and Flutter compatibility were implemented without a full UI redesign. Migration 002 and all write tests ran only on `ai_pharmacy_test`. The integration guard verified both the backend's actual `SELECT DATABASE()` and a direct SQL connection before writes. `backend/.env` was not overwritten. No main database data/schema was changed in Phase 2; the Phase 1 incident remains untouched. No commit, push or deploy occurred.

## Implemented

- UNKNOWN/OTC/RX catalog classification defaults to UNKNOWN, records source/actor/time and requires ADMIN for changes. Trigger-independent search key maintenance was verified on insert and rename.
- USER ownership, ADMIN catalog/operations and PHARMACIST clinical review are separated. Private source images require owner or pharmacist authentication. Review decisions are versioned and audited; clarification allows a user correction and atomic draft update.
- Manual OTC purchase, AI-assisted draft, buy now/saved draft and mock payment remain. RX/UNKNOWN requires a linked prescription approved for the current content version before checkout/payment; API rechecks classification, product, price and stock. Manual cart order creation cannot bypass RX review.
- AI v2 preserves nullable extraction, raw text, strength, quantity, unit, form, warnings, bbox and engine identity. Printed image validation, row detection/line segmentation/OCR/parser stages are represented. Catalog matching stays in the backend, requires identity/strength/form/unit agreement, and never authorizes therapeutic substitution. Flutter model/service/review inputs accept missing quantity without inventing one.

## Verification

| Check | Result | Evidence |
| --- | --- | --- |
| Migration 002 on test DB | PASS | Guarded migration and subsequent integration queries |
| Backend unit tests | PASS | `dart test`: 42 completions |
| Backend analyze | PASS with lint infos | 0 errors/warnings after import fix; 49 pre-existing/new style infos |
| Flutter tests/analyze | PASS | 22 tests; no analyze issues |
| AI Service pytest | PASS | 59 tests |
| Phase 2 integration | PASS | Guard and business assertions, including roles, RX payment block, clarification/reconfirm, wrong strength, missing quantity and classification change |
| Phase 1 regression integration | PASS | Guard plus concurrency, ownership, duplicate payment/draft and stock rollback assertions |
| Real AI detection/OCR accuracy | NOT MEASURED | No trained/validated model or permitted evaluation dataset in Phase 2 |
| Production/main DB migration | NOT RUN | Requires separate review and authorization |

## Technical debt and limits

- MySQL ERROR 1419 prevented two seed triggers that maintain `search_key`. The application now maintains it and test DB insert/rename passed, so current Phase 2 purchase/review paths do not depend on those triggers. Trigger setup remains technical debt before final acceptance; no SUPER grant or global MySQL change was made.
- A test-only MySQL account could not be provisioned with the current application credentials. Existing process/env and actual-database guards were retained, but account isolation is recommended before further automation.
- Classification values assigned to test fixtures are explicitly marked `TEST_FIXTURE_NOT_CLINICAL`; no real product has been clinically classified here. Pharmacist review tests used an explicitly labelled synthetic printed fixture, not a claim of real OCR success or a clinical approval.
- Sensitive image retention policy and production migration/rollback need owner decisions before a live rollout. Full Flutter visual redesign is Phase 3.

## Phase 2 gate

**PASS for the specified Phase 2 implementation and test environment**, with the limits above. This does not constitute clinical or production readiness. Do not start Phase 3 until the owner has reviewed this report, as requested.
