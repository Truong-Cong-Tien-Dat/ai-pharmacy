# Phase 1 Acceptance Report — 2026-11-29

## Gate result
**Technical acceptance gate: PASS on `ai_pharmacy_test` after configuration fix.** Phase 2 has not started. The production-like database `ai_pharmacy` was inadvertently written during an earlier test attempt; see incident below. That incident remains open for owner-directed remediation and is not hidden by the test result.

## Test environment and isolation
- TCP MySQL 8.0.46 at `127.0.0.1:3306`; `ai_pharmacy_test` was initially empty. The application account could create tables there despite `SHOW GRANTS` listing only its main-schema grant.
- Loaded 13 application tables, 24 medicines, 3 demo users and 24 inventory rows into `ai_pharmacy_test`. MySQL refused the two seed triggers with `ERROR 1419` because binary logging is enabled and the account lacks `SUPER`; no global setting or privileges were changed. Existing rows received `search_key` through the seed update. New medicine search-key trigger behavior is therefore not covered on test DB.
- Found that `DotEnv.load()` overrode `MYSQL_DATABASE` supplied to the process. Changed `AppConfig.loadSync()` to prefer `Platform.environment`. A regression test verifies this. A backend registration probe was then observed in `ai_pharmacy_test` (count 1) and absent from `ai_pharmacy` (count 0) before further writes.
- The test backend ran on port 8081 with `MYSQL_DATABASE=ai_pharmacy_test`. All later write tests used that backend or an SQL client explicitly scoped to `ai_pharmacy_test`. Both services were stopped after testing.

## Verified cases
| Check | Result |
|---|---|
| Backend unit tests | PASS, 45 test completions |
| Flutter tests and analyze | PASS, 22 tests; no analyze issues |
| AI pytest | PASS, 54 tests; no real model accuracy claim |
| Existing smoke script | PASS, 23 checks on test DB |
| Cross-account order read/pay/cancel and prescription confirm | PASS, denied |
| USER access to admin order list | PASS, denied |
| Concurrent double pay, payment uniqueness, stock once per order | PASS |
| Payment failure on second item: stock/status/payment rollback | PASS |
| Confirm foreign item and partial failure | PASS, no cross-item write and status remains PROCESSED |
| Concurrent duplicate prescription draft | PASS, one order |
| Concurrent cart submission | PASS, one order |
| Draft checkout with changed price/insufficient stock | PASS, rejected; succeeds after restoration |
| Backend targeted analyze | 0 errors/warnings; style infos remain |

The integration script is `scripts/phase1_integration_test.py`. It refuses to run unless `MYSQL_DATABASE=ai_pharmacy_test`. It creates labelled fixture users/orders/prescriptions in test DB and temporarily changes price/stock there, restoring them in `finally` blocks.

## Open incident: unintended writes to `ai_pharmacy`
Before the config precedence fix, the backend process silently selected `ai_pharmacy` from `.env` despite `MYSQL_DATABASE=ai_pharmacy_test` in its environment. I stopped it immediately after the integration stock assertion exposed the mismatch. No cleanup or reversal has been attempted. Read-only inspection identified:
- Two smoke orders, IDs **11–12**, owned by demo user ID 3, both PAID, each buying 2 units of medicine ID 2.
- Two integration orders, IDs **13–14**, owned by newly created test users IDs **4–5**, both PAID, each buying 2 units of medicine ID 1.
- Payments IDs **8–11** correspond to those four orders. Two test users with `phase1-...@example.test` addresses remain in the main DB.
- Current main DB stock: medicine ID 1 = **246**, medicine ID 2 = **162**. The test actions deducted 4 units of each. The smoke script also cleared demo user ID 3's cart at its start; its prior contents are unknown.
- No prior baseline snapshot exists, so do not infer that removing rows or adding stock alone fully restores all earlier state. Remediation requires the owner's decision and preferably a backup comparison. No main DB write was made after the precedence fix.

## Limits and Phase 2 handoff
- Phase 1 verifies behavior on one test backend process and MySQL test DB. Multi-process load, durable idempotency keys, and a DB uniqueness constraint for prescription drafts remain recommended hardening; inspect duplicate rows before a non-destructive migration.
- Test DB has no seed triggers due privilege constraint; arrange a scoped, approved way to create them or keep this limitation visible.
- Phase 2 should add non-destructive migrations for RX/OTC/UNKNOWN, pharmacist review/audit/versioning, AI nullable-field contract, source linkage and DB idempotency constraints; gate both checkout paths and pay. Do not begin Phase 2 until the owner has reviewed the main DB incident and approved the remediation approach.
