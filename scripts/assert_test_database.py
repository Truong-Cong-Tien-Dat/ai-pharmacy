"""Fail closed before any API integration test that writes data."""
import json
import os
from pathlib import Path
import subprocess
import sys
import urllib.request

EXPECTED = 'ai_pharmacy_test'
ROOT = Path(__file__).resolve().parents[1]


def fail(message):
    raise SystemExit(f'DB safety check failed: {message}')


def main():
    api = (sys.argv[1] if len(sys.argv) > 1 else os.environ.get('API', '')).rstrip('/')
    if not api:
        fail('API URL is required')
    if os.environ.get('MYSQL_DATABASE') != EXPECTED:
        fail('set MYSQL_DATABASE=ai_pharmacy_test explicitly')

    # This checks the database of the actual backend process receiving writes.
    try:
        with urllib.request.urlopen(api + '/health', timeout=15) as response:
            health = json.load(response)
        actual = health['data']['dependencies']['mysql']['database']
    except Exception as exc:
        fail(f'cannot attest backend database via /health: {type(exc).__name__}')
    if actual != EXPECTED:
        fail(f'backend is using {actual!r}; expected {EXPECTED!r}')

    values = {}
    for line in (ROOT / 'backend/.env').read_text().splitlines():
        if '=' in line and not line.lstrip().startswith('#'):
            key, value = line.split('=', 1)
            values[key.strip()] = value.strip().strip('"').strip("'")
    env = os.environ.copy()
    env['MYSQL_PWD'] = values['MYSQL_PASSWORD']
    cmd = ['mysql', '--protocol=tcp', '-h', values.get('MYSQL_HOST', '127.0.0.1'),
           '-P', values.get('MYSQL_PORT', '3306'), '-u', values['MYSQL_USER'],
           EXPECTED, '--batch', '--skip-column-names', '-e', 'SELECT DATABASE()']
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=15)
    if result.returncode != 0 or result.stdout.strip() != EXPECTED:
        fail('SQL connection did not report ai_pharmacy_test')
    print('DB safety check PASS: backend and SQL connection use ai_pharmacy_test')


if __name__ == '__main__':
    main()
