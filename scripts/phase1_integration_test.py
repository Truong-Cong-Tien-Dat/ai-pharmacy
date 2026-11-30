"""Phase 1 API/DB integration checks. Writes only to ai_pharmacy_test."""
import concurrent.futures
import json
import os
from pathlib import Path
import subprocess
import time
import urllib.error
import urllib.request
import uuid
import assert_test_database

ROOT = Path(__file__).resolve().parents[1]
DB = os.environ.get('MYSQL_DATABASE')
assert DB == 'ai_pharmacy_test', 'Refusing to write outside ai_pharmacy_test'
API = os.environ.get('API', 'http://127.0.0.1:8081').rstrip('/')
assert_test_database.main()
values = {}
for line in (ROOT / 'backend/.env').read_text().splitlines():
    if '=' in line and not line.lstrip().startswith('#'):
        k, v = line.split('=', 1)
        values[k.strip()] = v.strip().strip('"').strip("'")

def sql(statement):
    env = os.environ.copy()
    env['MYSQL_PWD'] = values['MYSQL_PASSWORD']
    cmd = ['mysql', '--protocol=tcp', '-h', '127.0.0.1', '-P', '3306', '-u',
           'aipharmacy', 'ai_pharmacy_test', '--batch', '--skip-column-names', '-e', statement]
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, check=True)
    return result.stdout.strip()

def request(method, path, body=None, token=None):
    data = json.dumps(body).encode() if body is not None else None
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = f'Bearer {token}'
    req = urllib.request.Request(API + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as response:
            return response.status, json.load(response)
    except urllib.error.HTTPError as error:
        return error.code, json.load(error)

def check(condition, label):
    if not condition:
        raise AssertionError(label)
    print('PASS', label, flush=True)

suffix = uuid.uuid4().hex[:12]
password = 'Phase1Test123!'
admin_status, admin_body = request('POST', '/api/v1/auth/login', {
    'email': 'admin@aipharmacy.vn', 'password': 'Password123',
})
check(admin_status == 200, 'admin fixture login')
admin_token = admin_body.get('data', admin_body)['access_token']
for med in (1, 2):
    status, _ = request('PUT', f'/api/v1/medicines/{med}', {
        'sale_classification': 'OTC',
        'classification_source': 'TEST_FIXTURE_NOT_CLINICAL',
        # V5 defaults every pre-existing product to offline until explicit
        # admin policy review; this is a labelled test-only OTC fixture.
        'online_sale_allowed': True,
        'purchase_limit_enabled': False,
    }, admin_token)
    check(status == 200, f'classify phase1 test medicine {med} as OTC')
users = []
for index in (1, 2):
    status, response = request('POST', '/api/v1/auth/register', {
        'full_name': f'Phase One Tester {index}',
        'email': f'phase1-{suffix}-{index}@example.test',
        'password': password,
    })
    check(status == 201, f'register user {index}')
    users.append((response['user']['id'], response['access_token']))
(uid1, token1), (uid2, token2) = users
check(response['user']['role'] == 'USER', 'register does not elevate role')

medicine_id = 1
stock_before = int(sql(f'SELECT quantity FROM inventory WHERE medicine_id={medicine_id}'))
check(stock_before >= 4, 'stock available for concurrent pay test')
orders = []
for token in (token1, token2):
    status, _ = request('POST', '/api/v1/cart/items', {'medicine_id': medicine_id, 'quantity': 2}, token)
    check(status == 201, 'cart add')
    status, response = request('POST', '/api/v1/orders', {}, token)
    check(status == 201, 'create order')
    orders.append(response['data']['id'])

status, _ = request('GET', f'/api/v1/orders/{orders[0]}', token=token2)
check(status == 404, 'other user cannot read order')
status, _ = request('POST', f'/api/v1/orders/{orders[0]}/pay', {}, token2)
check(status == 404, 'other user cannot pay order')
status, _ = request('DELETE', f'/api/v1/orders/{orders[0]}', token=token2)
check(status == 404, 'other user cannot cancel order')
status, _ = request('GET', '/api/v1/admin/orders', token=token1)
check(status == 403, 'USER cannot access admin orders')

with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
    futures = [pool.submit(request, 'POST', f'/api/v1/orders/{oid}/pay', {}, token)
               for oid, token in [(orders[0], token1), (orders[0], token1),
                                  (orders[1], token2), (orders[1], token2)]]
    results = [future.result() for future in futures]
check(sorted(r[0] for r in results) == [200, 200, 409, 409], 'concurrent duplicate pay status')
stock_after = int(sql(f'SELECT quantity FROM inventory WHERE medicine_id={medicine_id}'))
check(stock_after == stock_before - 4, 'concurrent pay decrements stock once per order')
check(int(sql(f'SELECT COUNT(*) FROM payments WHERE order_id IN ({orders[0]},{orders[1]})')) == 2,
      'one payment row per order')

# Insert explicitly labelled test prescription fixtures; no AI output is asserted.
rx_ids = []
item_ids = []
for uid in (uid1, uid2):
    sql(f"INSERT INTO prescriptions (user_id,status) VALUES ({uid},'PROCESSED')")
    rx_id = int(sql(f'SELECT MAX(id) FROM prescriptions WHERE user_id={uid}'))
    rx_ids.append(rx_id)
    fixture_name = sql(f'SELECT name FROM medicines WHERE id={medicine_id}')
    sql(f"INSERT INTO prescription_items (prescription_id,detected_name,detected_quantity,status) "
        f"VALUES ({rx_id},'{fixture_name}',2,'NOT_FOUND')")
    item_ids.append(int(sql(f'SELECT MAX(id) FROM prescription_items WHERE prescription_id={rx_id}')))

status, _ = request('POST', f'/api/v1/prescriptions/{rx_ids[0]}/confirm',
                    {'items': [{'item_id': item_ids[1], 'medicine_id': medicine_id, 'quantity': 2}]}, token1)
check(status == 400, 'cross-prescription item rejected')
check(sql(f'SELECT status FROM prescriptions WHERE id={rx_ids[0]}') == 'PROCESSED',
      'failed confirm rolls back prescription status')
check(sql(f'SELECT status FROM prescription_items WHERE id={item_ids[1]}') == 'NOT_FOUND',
      'failed confirm does not alter foreign item')
status, _ = request('POST', f'/api/v1/prescriptions/{rx_ids[0]}/confirm',
                    {'items': [{'item_id': item_ids[0], 'medicine_id': medicine_id, 'quantity': 2}]}, token2)
check(status == 404, 'other user cannot confirm prescription')
status, _ = request('POST', f'/api/v1/prescriptions/{rx_ids[0]}/confirm',
                    {'items': [{'item_id': item_ids[0], 'medicine_id': medicine_id, 'quantity': 2}]}, token1)
check(status == 200, 'owner confirms prescription atomically')

with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    futures = [pool.submit(request, 'POST', f'/api/v1/prescriptions/{rx_ids[0]}/create-order', {}, token1)
               for _ in range(2)]
    draft_results = [future.result() for future in futures]
check(sorted(r[0] for r in draft_results) == [201, 409], 'duplicate draft request rejected')
check(int(sql(f'SELECT COUNT(*) FROM orders WHERE prescription_id={rx_ids[0]}')) == 1,
      'one order per prescription after retry')
draft_id = int(sql(f'SELECT id FROM orders WHERE prescription_id={rx_ids[0]}'))
original_price = sql(f'SELECT price FROM medicines WHERE id={medicine_id}')
original_stock = int(sql(f'SELECT quantity FROM inventory WHERE medicine_id={medicine_id}'))
try:
    sql(f'UPDATE medicines SET price=price+1 WHERE id={medicine_id}')
    status, _ = request('POST', f'/api/v1/orders/{draft_id}/checkout', {}, token1)
    check(status == 409, 'checkout rejects changed price')
    sql(f'UPDATE medicines SET price={original_price} WHERE id={medicine_id}')
    sql(f'UPDATE inventory SET quantity=1 WHERE medicine_id={medicine_id}')
    status, _ = request('POST', f'/api/v1/orders/{draft_id}/checkout', {}, token1)
    check(status == 422, 'checkout rejects insufficient stock')
finally:
    sql(f'UPDATE medicines SET price={original_price} WHERE id={medicine_id}')
    sql(f'UPDATE inventory SET quantity={original_stock} WHERE medicine_id={medicine_id}')
status, _ = request('POST', f'/api/v1/orders/{draft_id}/checkout', {}, token1)
check(status == 200, 'checkout succeeds after stock and price restored')

# Two submissions of one cart must never create two orders.
status, response = request('POST', '/api/v1/auth/register', {
    'full_name': 'Phase One Retry',
    'email': f'phase1-retry-{suffix}@example.test',
    'password': password,
})
check(status == 201, 'register retry fixture')
retry_uid, retry_token = response['user']['id'], response['access_token']
status, _ = request('POST', '/api/v1/cart/items', {'medicine_id': medicine_id, 'quantity': 1}, retry_token)
check(status == 201, 'prepare cart retry')
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    futures = [pool.submit(request, 'POST', '/api/v1/orders', {}, retry_token) for _ in range(2)]
    retry_results = [future.result() for future in futures]
check(sorted(r[0] for r in retry_results) == [201, 400], 'concurrent cart submit creates once')
check(int(sql(f'SELECT COUNT(*) FROM orders WHERE user_id={retry_uid}')) == 1,
      'one order after cart retry')

# A later line with no stock must roll back every earlier stock decrement.
status, response = request('POST', '/api/v1/auth/register', {
    'full_name': 'Phase One Rollback',
    'email': f'phase1-rollback-{suffix}@example.test',
    'password': password,
})
check(status == 201, 'register rollback fixture')
rollback_uid, rollback_token = response['user']['id'], response['access_token']
for med in (1, 2):
    status, _ = request('POST', '/api/v1/cart/items', {'medicine_id': med, 'quantity': 1}, rollback_token)
    check(status == 201, f'add rollback medicine {med}')
status, response = request('POST', '/api/v1/orders', {}, rollback_token)
check(status == 201, 'create two-line order')
rollback_order = response['data']['id']
stock1 = int(sql('SELECT quantity FROM inventory WHERE medicine_id=1'))
stock2 = int(sql('SELECT quantity FROM inventory WHERE medicine_id=2'))
try:
    sql('UPDATE inventory SET quantity=0 WHERE medicine_id=2')
    status, _ = request('POST', f'/api/v1/orders/{rollback_order}/pay', {}, rollback_token)
    check(status == 422, 'payment rejects missing stock on second line')
    check(int(sql('SELECT quantity FROM inventory WHERE medicine_id=1')) == stock1,
          'failed payment keeps first-line stock')
    check(sql(f'SELECT status FROM orders WHERE id={rollback_order}') == 'PENDING_PAYMENT',
          'failed payment rolls back order status')
    check(int(sql(f'SELECT COUNT(*) FROM payments WHERE order_id={rollback_order}')) == 0,
          'failed payment creates no payment')
finally:
    sql(f'UPDATE inventory SET quantity={stock2} WHERE medicine_id=2')
print('PHASE1_INTEGRATION_PASS', flush=True)
