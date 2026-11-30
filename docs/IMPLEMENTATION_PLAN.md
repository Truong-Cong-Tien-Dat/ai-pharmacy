# AI Pharmacy — implementation plan

Master Specification v2.0 is authoritative. All DB work uses an isolated test database and non-destructive migrations. Phase gates are evidence based.

## Phase 0 — audit
Inventory source/schema/routes/tests/UI/AI readiness; record risks and environment blockers in `AUDIT_REPORT.md`. Gate: evidence and explicit unknowns documented.

## Phase 1 — transaction and ownership safety
1. Reject partial or silent quantity changes when creating prescription drafts.
2. Make confirm validate status, all item IDs and ownership, duplicate IDs, quantity and selected medicine before an atomic transaction; no partial writes.
3. Serialize draft creation and add DB uniqueness/idempotency migration after examining existing data; make checkout/cancel conditional transitions; prevent repeated create from cart on retries.
4. Verify pay stock rollback and concurrent/double pay on isolated MySQL test DB. Fix real failures. Test cross-account access and duplicate requests. Document API errors.
Gate: backend tests and DB smoke/concurrency/ownership all pass. Current gate blocked by missing local DB and unwritable Flutter SDK cache; work continues on safe source changes.

## Phase 2 — domain and contract (implemented on test DB; report ready for owner review)
Add non-destructive migrations for RX/OTC/UNKNOWN, review status/version/reviewer/audit, OCR raw fields nullable quantity/warnings/bboxes/engine, source linkage and idempotency. Gate both cart and prescription checkout/pay; pharmacist-only review with reason and image authorization. Validate matching against strength/form/unit; no therapeutic substitution. E2E both paths on test DB.

Evidence and remaining limits: `docs/PHASE2_ACCEPTANCE_REPORT.md`, `docs/PHASE2_API.md`, `docs/PHASE2_MIGRATION.md`. Trigger ERROR 1419, dedicated test DB credentials, clinical classification, real AI measurement and production migration remain explicit follow-up work. Phase 3 waits for owner review.

## Phase 3 — Flutter redesign
Theme tokens, responsive shell and reusable states; S01–S16 with actual API, role guards and Vietnamese copy. Distinguish AI text from selected catalog medicine; handle null quantity and review state. Test 360/390/768/1024/1440 widths, keyboard and logout cache.

## Phase 4 — pilot data and baseline
Audit synthetic generator and 5–20 overlay samples, write annotation guide, pilot 100–200 permitted printed prescriptions, split by source/template and validate labels. Benchmark full-page OCR with positions. Do not commit patient data.

## Phase 5 — measured training
Build versioned synthetic/real manifests, fine-tune YOLOv8n, benchmark pretrained VietOCR on text lines, improve parser only from measured errors. Record checkpoints/configs/metrics separately for synthetic and real test. If models/data/GPU absent, record blocker instead of accuracy claim.

## Phase 6 — model integration
FastAPI versioned nullable-field contract, orientation/quality/bbox/line segmentation, clear engine/mode/health and warnings. Backward-compatible backend adapter and printed-prescription E2E with failure cases.

## Phase 7 — QA and handoff
Security and role audit, test/build matrix, demo rehearsal, README/API docs, retention/deployment limitations. No push/deploy without request.

Update `docs/HANDOVER.md` after each phase with files, tests, blockers and next steps.
