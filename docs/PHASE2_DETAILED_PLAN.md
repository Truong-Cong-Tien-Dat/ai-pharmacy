# Phase 2 detailed plan — implementation reference

Source of truth: `AI_PHARMACY_CODEX_MASTER_SPEC.md` v2.0. Follow `docs/IMPLEMENTATION_PLAN.md`, Phase 1 acceptance evidence, and the incident safeguards. All writes and migrations first target `ai_pharmacy_test`, after verifying `SELECT DATABASE()` from the actual backend and SQL connection. No main DB migration is part of this plan without separate approval.

## 0. Entry conditions and baseline
- Preserve the main DB incident records pending owner direction. Use the current backup only as a recovery point.
- Confirm the test-only MySQL account or equivalent separation before Phase 2 write tests. Snapshot test DB and inventory its current schema/data. Create forward-only migration files and a dry-run/check script; never run `db/setup.sh` against the main DB.
- Capture current `/api/v1` request/response shapes and Flutter model consumers. Keep existing IDs/routes where possible; version the AI contract and add adapters.

## 1. Medication classification and purchase gate
- Add `medicines.sale_classification` with `OTC`, `RX`, `UNKNOWN`, default `UNKNOWN` for existing rows. No model-derived classification. Record classification source/reviewer/time; only a qualified human or curated authorized source may assign OTC/RX.
- Add classification to catalog/detail/admin forms and API. Keep unknown medicines visible with clear status but block checkout/pay as OTC.
- Centralize backend eligibility evaluation for cart, prescription draft checkout and pay. Manual cart RX/UNKNOWN remains blocked until a safely linked reviewed prescription exists; Phase 2 can first return a clear blocking error. Do not let direct endpoint calls bypass UI gates.
- Tests: each classification through both paths, mixed carts, direct API calls, mid-flow classification change.

## 2. Roles and pharmacist review
- Make permissions explicit: USER owns cart/prescriptions/orders; ADMIN manages catalog/inventory/operations; PHARMACIST reviews prescription and linked purchase request. Remove shared `canManage` as a blanket authorization for clinical decisions. Admin must not approve RX merely because they administer orders.
- Add a pharmacist queue and authorized image retrieval. Dược sĩ compares original image, selected medicine identity, strength, dosage form, unit and quantity. Approve, reject or request clarification with mandatory reason where appropriate.
- Store `review_status` independently from order/prescription/match status; reviewer ID, timestamps, decision reason, content version/hash and audit rows. A change to any approved line invalidates approval; only the approved version can progress. No admin status route can simulate payment or pharmacist approval.
- Tests: all role combinations, cross-account IDOR, tampered content/version, concurrent review, rejected/clarification/resubmission.

## 3. Printed-prescription AI contract and storage
- Introduce AI response `schema_version=2.0`, `engine` with detector/OCR/mode, `status=review_required`, row IDs, raw text, nullable `name/strength/quantity/unit/form`, original-image bbox, separate confidence fields and warnings. Unknown quantity stays null with `QUANTITY_UNCERTAIN`; no default 1 or inferred dose multiplication. No medicine ID, price or sale decision in AI output.
- Keep a v1 adapter during rollout; reject malformed/unsupported versions clearly. FastAPI `/health` reports liveness, detector readiness, OCR readiness and mode separately. Missing OCR returns not-ready/failure, never fabricated medicines.
- Validate printed-image scope, magic bytes, size/pixels/orientation and warnings. Store raw OCR, engine and warnings privately with owner linkage; authenticated image retrieval only. Do not claim handwriting detection is perfect.
- Tests: old/new contract, nulls, broken/oversize/ambiguous images, missing engines, timeout and no fake result.

## 4. Extraction and matching
- Parser extracts the medicine name, strength, dispense quantity and unit separately from each detected row/text line. Preserve raw text and reading order. Prioritize explicit `SL`/quantity column; reject ambiguous quantity rather than defaulting. Do not convert box/blister/tablet units automatically.
- Dart Frog matching normalizes text for candidate search but keeps raw OCR. Require compatible medicine identity, strength, form and unit; an apparent high similarity score never authorizes substitution or checkout. Unknown/mismatch presents candidate review or omission; no therapeutic alternatives.
- Tests: `500mg` vs quantity, `2 lần/ngày`, missing SL, wrong strength/form/unit, OCR spelling error, multiple rows and candidate ranking without auto-selection.

## 5. Schema, migration, API and state machine
- Forward-only migration adds classification metadata, nullable OCR fields, row/line coordinates, engine/warnings, confirmed values, review/audit/version, private image reference, source linkage and idempotency keys/constraints. Backfill existing rows conservatively as UNKNOWN/unreviewed. Inspect duplicates before unique constraints; define rollback as a reviewed restore/migration plan, not destructive reset.
- Keep `UPLOADED→PROCESSING→PROCESSED→CONFIRMED` (or FAILED) separate from `DRAFT→PENDING_PAYMENT→PAID→PROCESSING→COMPLETED`. Add independent review status `NOT_REQUIRED/PENDING_REVIEW/APPROVED/REJECTED/NEEDS_CLARIFICATION` and explicit transition guards.
- Define API payloads for review queue/detail/decision, prescription confirmation, draft creation, checkout/pay eligibility, classification management and authorized image fetch. Add error codes for pending review, version mismatch, price/stock change and ambiguous extraction. Update OpenAPI/API docs and Flutter models together.
- Tests: migration on seeded test DB, transaction rollback, unique/idempotency retry, cross-owner access and state transition matrix.

## 6. End-to-end gate and documentation
- Test manual OTC purchase, manual RX/UNKNOWN block, printed scan→review→confirm→draft→pharmacist decision→checkout→mock pay, rejection/clarification and mixed orders. Verify no cart mutation from scan, no stock deduction before pay, and exactly-once deduction after pay.
- Run backend, Flutter and AI tests plus smoke/integration against attested `ai_pharmacy_test`; include concurrency and role tests. Record PASS/FAIL/NOT RUN and blockers in handover. UI of Phase 2 may be minimal functional scaffolding; full redesign belongs to Phase 3.
- Do not report AI accuracy or real-world RX sale readiness from these tests. Dataset/model measurement remains Phases 4–6.

## Decisions for owner review before Phase 2 writes
- Who supplies validated OTC/RX classifications and whether UNKNOWN remains the default for all existing medicines (recommended).
- Whether Phase 2 should keep all manual RX checkout blocked until a prescription can be linked and reviewed (recommended).
- Retention period and access policy for sensitive prescription images; demo can use authenticated retrieval with local private storage until deployment design is approved.
- Dedicated test-only MySQL account and strategy for `search_key` without test triggers.
