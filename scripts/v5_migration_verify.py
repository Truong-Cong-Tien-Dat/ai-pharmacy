"""Read-only verification of V5 schema on the attested test database."""
import os
from pathlib import Path
import subprocess

import assert_test_database

assert_test_database.main()
root = Path(__file__).resolve().parents[1]
values = {}
for line in (root / 'backend/.env').read_text().splitlines():
    if '=' in line and not line.lstrip().startswith('#'):
        key, value = line.split('=', 1)
        values[key.strip()] = value.strip().strip('"').strip("'")
env = os.environ.copy()
env['MYSQL_PWD'] = values['MYSQL_PASSWORD']

def select(statement):
    result = subprocess.run(
        ['mysql', '--protocol=tcp', '-h', '127.0.0.1', '-P', '3306',
         '-u', 'aipharmacy', 'ai_pharmacy_test', '--batch',
         '--skip-column-names', '-e', statement],
        env=env, text=True, capture_output=True, check=True,
    )
    return result.stdout.strip()

assert select('SELECT DATABASE()') == 'ai_pharmacy_test'
for name, default in [
    ('online_sale_allowed', '0'),
    ('purchase_limit_enabled', '0'),
    ('max_purchase_quantity', 'NULL'),
    ('purchase_limit_days', 'NULL'),
    ('restriction_reason', 'NULL'),
    ('policy_updated_by', 'NULL'),
    ('policy_updated_at', 'NULL'),
]:
    rows = select(
        "SELECT COLUMN_DEFAULT FROM information_schema.COLUMNS "
        "WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='medicines' "
        f"AND COLUMN_NAME='{name}'"
    )
    assert rows == default, (name, rows, default)
for index in ('idx_orders_user_status_created', 'idx_order_items_medicine_order'):
    count = select(
        "SELECT COUNT(*) FROM information_schema.STATISTICS "
        "WHERE TABLE_SCHEMA=DATABASE() "
        f"AND INDEX_NAME='{index}'"
    )
    assert int(count) > 0, index
assert select("SELECT COUNT(*) FROM information_schema.COLUMNS WHERE "
              "TABLE_SCHEMA=DATABASE() AND TABLE_NAME='prescriptions' "
              "AND COLUMN_NAME='review_status'") == '1'
assert select("SELECT COUNT(*) FROM information_schema.TABLES WHERE "
              "TABLE_SCHEMA=DATABASE() AND TABLE_NAME='prescription_review_audit'") == '1'
print('V5_MIGRATION_VERIFY_PASS: test schema, policy defaults, indexes and legacy review storage')
