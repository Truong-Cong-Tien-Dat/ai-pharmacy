# Phase 1 database incident — 2026-11-29

## Status
The main database `ai_pharmacy` is preserved as found. No incident rows were deleted, no inventory was increased, no cart was reconstructed, and no database was reset. The test backend is stopped. This report uses read-only queries after the incident.

## Cause and timeline
The first Phase 1 test backend was launched with `MYSQL_DATABASE=ai_pharmacy_test`, but `AppConfig.loadSync()` read `DotEnv` after it loaded `backend/.env` and `env[key]` selected `ai_pharmacy`. `mysqladmin` and test-DB connection checks proved MySQL access, but did not prove the backend's selected schema. Smoke and integration writes therefore landed in `ai_pharmacy`. The concurrency test compared API behavior to `ai_pharmacy_test` stock, exposed the mismatch, and the backend was stopped. The config now uses `Platform.environment[key] ?? env[key] ?? fallback`; a fresh-process regression test verifies the override. An isolated registration probe then appeared only in the test DB before any further test writes.

## Read-only impact inventory
| Record | Observed state |
|---|---|
| New users | IDs 4 and 5, `phase1-8c721838ad5e-{1,2}@example.test`, USER role, created 16:15:30–31 local time |
| Smoke orders | IDs 11 and 12, user 3, PAID, each 2 units of medicine ID 2 at 35,000 VND/unit |
| Integration orders | IDs 13 and 14, users 4 and 5, PAID, each 2 units of medicine ID 1 at 40,000 VND/unit |
| Order items | IDs 12–15 correspond to orders 11–14, one item each |
| Payments | IDs 8–11, MOCK/SUCCESS, corresponding respectively to orders 11–14 |
| Inventory | Medicine ID 1 currently 246; medicine ID 2 currently 162. The four test orders deducted 4 units of each medicine. |
| Demo user 3 cart | Currently empty. The smoke script issued a cart clear; its contents before that request are unknown. |
| Prescriptions for users 4–5 | None found |
| Other orders for users 4–5 | None found |

These are the records identified from the test commands and current rows. No pre-incident database snapshot exists in this workspace. Do not infer the former cart contents or assume that reversing order totals alone restores the previous state.

## Backup
A consistent `mysqldump --single-transaction --quick` archive of the **current**, post-incident main DB was created at `.local/backups/ai_pharmacy_20261129_162607.sql.gz`. The directory mode is `0700`, file mode `0600`, and `.local/` plus `*.sql.gz` are in `.gitignore`. SHA-256: `63c514806944622a8d6136737687cfb95385982fd240b4b17bd499063fb684f7`. The gzip stream opens, has a MySQL dump header and contains 13 `CREATE TABLE` statements. No restore was attempted. The archive contains database data and must remain local and access controlled. It is a recovery point for the *current* state, not proof of the state before the incident.

## Prevention now in place
- `/health` executes `SELECT DATABASE()` and reports the actual connection schema.
- `scripts/assert_test_database.py` requires explicit `MYSQL_DATABASE=ai_pharmacy_test`, checks that the backend reports `ai_pharmacy_test`, and separately runs `SELECT DATABASE()` over the SQL client connection. It fails before any test write on mismatch or unavailable health/SQL.
- `scripts/smoke_test.sh`, `scripts/phase1_integration_test.py`, and `scripts/repro_orders.sh` invoke that guard before writes. Repro no longer stops/starts the default dev service, which could have loaded the main `.env`.
- Regression tests check the config override in a fresh Dart process and reject a mocked backend reporting the main schema. A live positive guard check against the test backend passed; missing explicit DB failed.

## Proposed database account separation
Create a dedicated account such as `aipharmacy_test_runner` with only the needed privileges on `ai_pharmacy_test.*`, and no grants on `ai_pharmacy.*`. Store its password outside the repository and use separate test-only connection settings. Revoke any broad or inherited privileges from that account. This is a proposal; no user, password or grant was changed. A separate migration account can be used for test-schema DDL rather than giving the application runtime DDL rights. This second boundary would prevent a future configuration bug from writing the main database.

Example for a DBA to review, **not executed**:

```sql
CREATE USER 'aipharmacy_test_runner'@'127.0.0.1' IDENTIFIED BY '<unique-secret>';
GRANT SELECT, INSERT, UPDATE, DELETE ON ai_pharmacy_test.*
  TO 'aipharmacy_test_runner'@'127.0.0.1';
SHOW GRANTS FOR 'aipharmacy_test_runner'@'127.0.0.1';
```

Verify the resulting account has no direct or inherited grant on `ai_pharmacy.*` before putting it into test configuration. Use a separate scoped account for migrations and trigger creation.

## Restoration options, if requested later
1. Preserve this post-incident backup and obtain a pre-incident backup/binlog snapshot if available.
2. Compare keys and timestamps in that earlier source, especially demo user 3's cart and inventory 1/2, before preparing any mutation.
3. Draft a transaction-scoped, reviewed SQL plan for the identified test users/orders/payments and inventory. Account for foreign keys and stock changes after 16:15; verify current state again before execution.
4. Restore the cart only from evidence. If no prior snapshot exists, leave its previous contents unknown and ask the owner how to handle it.
5. Execute only after explicit approval, with a new backup and before/after verification. No restoration SQL has been run.

## Test DB trigger limitation
Seed data loaded into `ai_pharmacy_test`, but `CREATE TRIGGER` returned MySQL `ERROR 1419` because binary logging is enabled and the account lacks the required elevated privilege under the server's current policy. The two search-key triggers were not installed in the test DB. Existing medicine rows received `search_key` via an update. New medicine insert/update trigger behavior remains untested. [MySQL's 8.0 error reference](https://dev.mysql.com/doc/mysql-errors/8.0/en/server-error-reference.html) identifies 1419 as `ER_BINLOG_CREATE_ROUTINE_NEED_SUPER`; [MySQL's CREATE TRIGGER documentation](https://dev.mysql.com/doc/refman/8.0/en/create-trigger.html) describes the binary-logging privilege condition. No global `log_bin_trust_function_creators` change or `SUPER` grant was made. For Phase 2, prefer application-maintained `search_key` or a scoped administrator-reviewed trigger installation on the test DB; test both paths before choosing.
