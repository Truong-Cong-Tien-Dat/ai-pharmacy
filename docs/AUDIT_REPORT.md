# AI Pharmacy — Phase 0 audit (2026-11-29)

## Scope and evidence
Read `AI_PHARMACY_CODEX_MASTER_SPEC.md`, `README.md`, and `FRONTEND_REQUIREMENTS.md`. No `AGENTS.md` exists in this repository. This directory has no `.git`, so working-tree status and history cannot be verified. Source was inspected; no database was reset or seeded. Master Specification v2.0 wins over older README/frontend behavior.

## Inventory
- Flutter `app/lib`: Provider based auth, catalog, cart, prescription, order, profile and admin screens. Existing models, API client and services are reusable; UI layout/theme/navigation and failure states need redesign (Phase 3). iOS/Linux scaffolds remain.
- Dart Frog `backend/routes/api/v1`: auth register/login/refresh/logout/me; medicines/categories/inventory; cart; prescriptions upload/detail/confirm/create-order; orders list/detail/checkout/pay/cancel; admin orders/status and scan list. `mysql_dart` is installed in `backend/pubspec.yaml` and used by `database.dart`.
- MySQL `db/schema.sql`: 13 tables: roles, users, medicine_categories, medicines, inventory, prescriptions, prescription_items, carts, cart_items, orders, order_items, payments, refresh_tokens. No migration directory. Classification, independent pharmacist review, audit/version and draft uniqueness are absent. `detected_quantity` defaults to 1 and is NOT NULL. `db/setup.sh` defaults to destructive recreation: do not run on existing data.
- FastAPI: `/health`, `/ai/prescription/scan`; YOLO detector and VietOCR/RapidOCR/EasyOCR fallback. Current parser defaults uncertain quantity to 1. OCR whole image fallback and row crops do not establish the requested text-line ground truth. No proven model checkpoint or independent real-image metrics in repo.
- Scripts: dev, smoke, load and order repro exist. Smoke writes orders/payment/stock, so it must run only on isolated test DB.

## Findings by risk
1. **Critical**: `PrescriptionService.confirm` updates item IDs without constraining prescription/owner, and writes each line without a transaction. A bad later line can leave partial confirmation; cross-prescription IDs can be altered.
2. **Critical**: `OrderService.createFromPrescription` previously reduced quantity to available stock or silently dropped unavailable lines. Phase 1 change rejects instead; user must reconfirm.
3. **Critical**: no RX/OTC/UNKNOWN field or review gate. Cart and prescription draft can proceed to pay regardless of prescription status. Do not demo RX checkout as a safe sale until Phase 2.
4. **High**: prescription draft creation has no unique constraint/idempotency; repeat request can create duplicate drafts. Checkout and cancel use read then unconditional update, creating status races. Pay does use transaction, `FOR UPDATE`, conditional stock decrement and duplicate-status guard, but requires DB concurrency testing.
5. **High**: `admin/orders/{id}/status` shares `requireAdmin` with PHARMACIST via `canManage`; RBAC is too broad. Review and operational transitions must be separated. Prescription deletion can affect source history.
6. **High**: AI contract currently requires integer quantity and parser substitutes 1. Master requires nullable quantity and warning; this needs coordinated Phase 2/6 contract and migration. `/health` exposes OCR readiness but no verified result on this machine.
7. **Medium**: order listing route reports `orders.length` as `total`, only the current page. Price snapshot exists, but checkout does not revalidate active product, stock and price before PENDING_PAYMENT. Image source uses server path semantics requiring private authenticated retrieval.
8. **Medium**: frontend screens are prototype style, with limited responsive/admin/pharmacist separation. Current API and providers are a useful foundation; S16 does not exist. Existing UI cannot make backend errors safe by presentation alone.

## Checks performed
- `mysqladmin ping`: FAIL, local MySQL socket unavailable. Schema reviewed statically only; no DB state or data inspected.
- `dart test` wrapper and `flutter test` wrapper: NOT RUN, Flutter SDK startup tries to write under `/home/dat/flutter/bin/cache`, outside writable workspace and fails read-only. Direct SDK binary backend `dart test`: PASS, 40 tests. No SDK mutation attempted.
- `python3 -m pytest tests -q`: started, produced no result, then interrupted; NOT RUN to completion.
- No API smoke or real AI accuracy test was run. README counts/benchmarks are historical claims, not current verification.

## Keep / repair / replace / add
Keep stack, repository/service split, API client/provider structure, auth hashing/JWT, `mysql_dart`, price snapshots and transactional pay. Repair ownership, atomic confirm, state transitions, stock/price checks, pagination and AI uncertainty. Replace Flutter visual system and navigation. Add safe migrations, classification/review/audit/idempotency, pharmacist workspace, dataset lineage/validation and measured AI pipeline.
