"""Apply one forward-only migration to ai_pharmacy_test, never main DB."""
from pathlib import Path
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = 'ai_pharmacy_test'
if os.environ.get('MYSQL_DATABASE') != EXPECTED:
    sys.exit('Refusing migration: MYSQL_DATABASE must explicitly be ai_pharmacy_test')
values = {}
for line in (ROOT/'backend/.env').read_text().splitlines():
    if '=' in line and not line.lstrip().startswith('#'):
        key, value = line.split('=', 1)
        values[key.strip()] = value.strip().strip('"').strip("'")
env = os.environ.copy()
env['MYSQL_PWD'] = values['MYSQL_PASSWORD']
cmd = ['mysql', '--protocol=tcp', '-h', values.get('MYSQL_HOST', '127.0.0.1'),
       '-P', values.get('MYSQL_PORT', '3306'), '-u', values['MYSQL_USER'],
       EXPECTED, '--batch', '--skip-column-names']
def query(sql):
    result = subprocess.run(cmd+['-e',sql], env=env, text=True, capture_output=True, check=True)
    return result.stdout.strip()
if query('SELECT DATABASE()') != EXPECTED:
    sys.exit('Refusing migration: connection selected a different database')
if query("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='medicines' AND column_name='sale_classification'") != '0':
    sys.exit('Migration 002 already applied or partially applied; inspect schema manually')
if query('SELECT COUNT(*) FROM (SELECT prescription_id FROM orders WHERE prescription_id IS NOT NULL GROUP BY prescription_id HAVING COUNT(*)>1) x') != '0':
    sys.exit('Duplicate prescription orders exist; unique key requires review')
source = (ROOT/'db/migrations/002_phase2.sql').read_text()
result = subprocess.run(cmd, env=env, input=source, text=True, capture_output=True)
if result.returncode:
    sys.exit('Migration failed; inspect partial DDL before retry: '+result.stderr[:500])
print('Migration 002 applied to', query('SELECT DATABASE()'))
