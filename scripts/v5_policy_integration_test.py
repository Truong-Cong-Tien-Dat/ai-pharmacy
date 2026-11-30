"""V5 purchase policy regression; writes only after actual test DB attestation."""
import json, os, sys, urllib.request, urllib.error, uuid, subprocess
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, os.path.dirname(__file__))
import assert_test_database
assert_test_database.main()
API=os.environ['API'].rstrip('/')
ROOT=Path(__file__).resolve().parents[1]
def test_sql(query):
    # Guard above attests both API and direct SQL DB before this helper writes.
    values={}
    for line in (ROOT/'backend/.env').read_text().splitlines():
        if '=' in line and not line.lstrip().startswith('#'):
            key,value=line.split('=',1); values[key.strip()]=value.strip().strip('"').strip("'")
    env=os.environ.copy(); env['MYSQL_PWD']=values['MYSQL_PASSWORD']
    command=['mysql','--protocol=tcp','-h','127.0.0.1','-P','3306',
             '-u','aipharmacy','ai_pharmacy_test','--batch','--skip-column-names','-e',query]
    return subprocess.run(command,env=env,text=True,capture_output=True,check=True).stdout.strip()
def req(method,path,body=None,token=None):
    headers={'content-type':'application/json'}
    if token: headers['authorization']='Bearer '+token
    request=urllib.request.Request(API+path,method=method,headers=headers,
        data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(request,timeout=20) as response:
            return response.status,json.load(response)
    except urllib.error.HTTPError as error:
        return error.code,json.load(error)
def check(value,label):
    if not value: raise AssertionError(label)
    print('PASS',label,flush=True)
code,body=req('POST','/api/v1/auth/login',{'email':'admin@aipharmacy.vn','password':'Password123'})
check(code==200,'admin login'); admin=body.get('data',body)['access_token']
code,body=req('GET','/api/v1/medicines/2')
check(code==200,'medicine available'); unit=body['data']['unit']
code,body=req('PUT','/api/v1/medicines/2',{'sale_classification':'OTC','classification_source':'TEST_FIXTURE_NOT_CLINICAL','online_sale_allowed':True,'purchase_limit_enabled':True,'max_purchase_quantity':1,'purchase_limit_days':30},admin)
check(code==200 and body['data']['online_sale_allowed'],'admin policy update')
suffix=uuid.uuid4().hex[:12]
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Policy Buyer','email':f'v5-{suffix}@example.test','password':'V5Test123!'})
check(code==201,'buyer register'); user=body['access_token']
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':2},user)
check(code==409,'quantity above limit blocked at cart')
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},user)
check(code==201,'eligible OTC added')
code,body=req('POST','/api/v1/orders',{},user)
check(code==201,'eligible OTC order created'); order=body['data']['id']
code,_=req('POST',f'/api/v1/orders/{order}/pay',{},user)
check(code==200,'eligible OTC paid')
code,_=req('POST',f'/api/v1/orders/{order}/pay',{},user)
check(code==409,'duplicate payment blocked')
code,body=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},user)
check(code==409 and body['error']['code']=='PURCHASE_LIMIT_REACHED','rolling limit blocks second purchase')
code,body=req('GET','/api/v1/medicines/2/eligibility?quantity=1',token=user)
check(code==200 and body['data']['can_purchase'] is False and
      body['data']['reason_code']=='PURCHASE_LIMIT_REACHED' and
      body['data']['remaining_quantity']==0 and
      body['data']['next_eligible_local_at'] is not None,
      'read-only eligibility reports remaining limit and retry time')
test_sql(f"UPDATE payments SET created_at=DATE_SUB(NOW(),INTERVAL 31 DAY) WHERE order_id={int(order)} AND status='SUCCESS'")
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},user)
check(code==201,'purchase allowed after rolling window expires')
code,body=req('GET','/api/v1/medicines/2/eligibility?quantity=1',token=user)
check(code==200 and body['data']['can_purchase'] is True and
      body['data']['remaining_quantity']==1,
      'read-only eligibility updates after window expiry')
# Two distinct orders can be prepared, but only one may pay in the same window.
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Race Buyer','email':f'v5-race-{suffix}@example.test','password':'V5Test123!'})
check(code==201,'race buyer register'); race=body['access_token']
race_orders=[]
for _ in range(2):
    code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},race)
    check(code==201,'race cart add')
    code,body=req('POST','/api/v1/orders',{},race)
    check(code==201,'race order prepared')
    race_orders.append(body['data']['id'])
with ThreadPoolExecutor(max_workers=2) as pool:
    outcomes=list(pool.map(lambda oid:req('POST',f'/api/v1/orders/{oid}/pay',{},race)[0],race_orders))
check(sorted(outcomes)==[200,409],'concurrent separate orders cannot exceed limit')
# Explicit synthetic/mock prescription fixtures, not OCR results or clinical data.
def ai_fixture(email, token, medicine_id=2):
    user_id=int(test_sql(f"SELECT id FROM users WHERE email='{email}'"))
    name,price,sale_unit=test_sql(f'SELECT name,price,unit FROM medicines WHERE id={int(medicine_id)}').split('\t')
    test_sql(f"INSERT INTO prescriptions (user_id,status,ai_schema_version,ai_engine) VALUES ({user_id},'CONFIRMED','2.0','mock-test-fixture')")
    prescription_id=int(test_sql(f'SELECT MAX(id) FROM prescriptions WHERE user_id={user_id}'))
    test_sql(f"INSERT INTO prescription_items (prescription_id,detected_name,detected_unit,detected_quantity,medicine_id,confirmed_quantity,status,raw_text) VALUES ({prescription_id},'{name}','{sale_unit}',1,{int(medicine_id)},1,'CONFIRMED','TEST_FIXTURE_NOT_AI')")
    code,body=req('POST',f'/api/v1/prescriptions/{prescription_id}/create-order',{},token)
    check(code==201,'mock AI result creates draft')
    return body['data']['id']
ai_email=f'v5-ai-{suffix}@example.test'
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 AI Buyer','email':ai_email,'password':'V5Test123!'})
check(code==201,'AI buyer register'); ai_buyer=body['access_token']
ai_order=ai_fixture(ai_email,ai_buyer)
code,_=req('POST',f'/api/v1/orders/{ai_order}/checkout',{},ai_buyer)
check(code==200,'mock AI draft checkout')
code,_=req('POST',f'/api/v1/orders/{ai_order}/pay',{},ai_buyer)
check(code==200,'mock AI draft payment')
code,body=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},ai_buyer)
check(code==409 and body['error']['code']=='PURCHASE_LIMIT_REACHED','AI purchase consumes cart limit')
cross_email=f'v5-cross-{suffix}@example.test'
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Cross Buyer','email':cross_email,'password':'V5Test123!'})
check(code==201,'cross-flow buyer register'); cross=body['access_token']
cross_order=ai_fixture(cross_email,cross)
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},cross)
check(code==201,'cross-flow cart add')
code,body=req('POST','/api/v1/orders',{},cross)
check(code==201,'cross-flow cart order'); cart_order=body['data']['id']
code,_=req('POST',f'/api/v1/orders/{cart_order}/pay',{},cross)
check(code==200,'cross-flow cart payment')
code,body=req('POST',f'/api/v1/orders/{cross_order}/checkout',{},cross)
check(code==409 and body['error']['code']=='PURCHASE_LIMIT_REACHED','cart purchase consumes AI draft limit')
# Failed checkout/payment attempts must leave order, payment and stock intact.
rollback_email=f'v5-rollback-{suffix}@example.test'
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Rollback Buyer','email':rollback_email,'password':'V5Test123!'})
check(code==201,'rollback buyer register'); rollback_buyer=body['access_token']
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},rollback_buyer)
check(code==201,'rollback cart add')
code,body=req('POST','/api/v1/orders',{},rollback_buyer)
check(code==201,'rollback order prepared'); rollback_order=int(body['data']['id'])
original_price=test_sql('SELECT price FROM medicines WHERE id=2')
original_stock=int(test_sql('SELECT quantity FROM inventory WHERE medicine_id=2'))
def unchanged_after_failure(label):
    status,paid_count,stock=test_sql(f"SELECT o.status,(SELECT COUNT(*) FROM payments WHERE order_id={rollback_order} AND status='SUCCESS'),(SELECT quantity FROM inventory WHERE medicine_id=2) FROM orders o WHERE o.id={rollback_order}").split('\t')
    check(status=='PENDING_PAYMENT' and int(paid_count)==0 and int(stock)==original_stock,label)
try:
    test_sql('UPDATE medicines SET price=price+1000 WHERE id=2')
    code,body=req('POST',f'/api/v1/orders/{rollback_order}/pay',{},rollback_buyer)
    check(code==409 and body['error']['code']=='PRICE_CHANGED','changed price blocks payment')
finally:
    test_sql(f'UPDATE medicines SET price={original_price} WHERE id=2')
unchanged_after_failure('price failure rolls back order/payment/stock')
try:
    test_sql('UPDATE inventory SET quantity=0 WHERE medicine_id=2')
    code,body=req('POST',f'/api/v1/orders/{rollback_order}/pay',{},rollback_buyer)
    check(code==422 and body['error']['code']=='INSUFFICIENT_STOCK','insufficient stock blocks payment')
finally:
    test_sql(f'UPDATE inventory SET quantity={original_stock} WHERE medicine_id=2')
unchanged_after_failure('stock failure rolls back order/payment/stock')
code,body=req('POST',f'/api/v1/orders/{rollback_order}/pay',{'method':'BANK'},rollback_buyer)
check(code==400 and body['error']['code']=='UNSUPPORTED_PAYMENT_METHOD','unsupported payment method blocked')
unchanged_after_failure('payment method failure leaves state unchanged')
code,body=req('PUT','/api/v1/medicines/2',{'purchase_limit_enabled':True,'max_purchase_quantity':2,'purchase_limit_days':7},admin)
check(code==200,'admin configures 2 units per 7 days')
weekly_email=f'v5-weekly-{suffix}@example.test'
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Weekly Buyer','email':weekly_email,'password':'V5Test123!'})
check(code==201,'weekly buyer register'); weekly=body['access_token']
weekly_orders=[]
for _ in range(2):
    code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},weekly)
    check(code==201,'weekly cart add')
    code,body=req('POST','/api/v1/orders',{},weekly)
    check(code==201,'weekly order created'); weekly_orders.append(int(body['data']['id']))
    code,_=req('POST',f'/api/v1/orders/{weekly_orders[-1]}/pay',{},weekly)
    check(code==200,'weekly order paid')
code,body=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},weekly)
check(code==409 and body['error']['code']=='PURCHASE_LIMIT_REACHED','third purchase blocked at 2-unit cap')
test_sql(f"UPDATE payments SET created_at=DATE_SUB(NOW(),INTERVAL 8 DAY) WHERE order_id={weekly_orders[0]} AND status='SUCCESS'")
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},weekly)
check(code==201,'7-day policy releases one expired purchase')
try:
    test_sql("UPDATE medicines SET unit='Vỉ' WHERE id=2")
    code,body=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},ai_buyer)
    check(code==409 and body['error']['code']=='PURCHASE_UNIT_CHANGED','changed sale unit fails closed')
finally:
    test_sql(f"UPDATE medicines SET unit='{unit}' WHERE id=2")
# A prepared order must be rechecked when policy changes before payment.
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Stale Buyer','email':f'v5-stale-{suffix}@example.test','password':'V5Test123!'})
check(code==201,'stale buyer register'); stale=body['access_token']
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},stale)
check(code==201,'stale cart add')
code,body=req('POST','/api/v1/orders',{},stale)
check(code==201,'stale order prepared'); stale_order=body['data']['id']
stale_ai_email=f'v5-stale-ai-{suffix}@example.test'
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Stale AI Buyer','email':stale_ai_email,'password':'V5Test123!'})
check(code==201,'stale AI buyer register'); stale_ai=body['access_token']
stale_ai_order=ai_fixture(stale_ai_email,stale_ai)
code,_=req('PUT','/api/v1/medicines/2',{'online_sale_allowed':False,'restriction_reason':'TEST_POLICY_OFF'},admin)
check(code==200,'admin disables online sale')
code,body=req('POST',f'/api/v1/orders/{stale_order}/pay',{},stale)
check(code==409 and body['error']['code']=='ONLINE_SALE_PROHIBITED','stale order payment rechecks policy')
code,body=req('POST',f'/api/v1/orders/{stale_ai_order}/checkout',{},stale_ai)
check(code==409 and body['error']['code']=='ONLINE_SALE_PROHIBITED','stale AI draft checkout rechecks policy')
code,body=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},user)
check(code==409 and body['error']['code']=='ONLINE_SALE_PROHIBITED','online sale disabled blocks cart')
code,body=req('POST','/api/v1/auth/login',{'email':'pharmacist@aipharmacy.vn','password':'Password123'})
check(code==200,'legacy pharmacist login'); legacy=body.get('data',body)['access_token']
code,_=req('PUT','/api/v1/medicines/2',{'online_sale_allowed':True},legacy)
check(code==403,'legacy pharmacist cannot configure policy')
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},legacy)
check(code==403,'legacy pharmacist cannot start new purchase')
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},admin)
check(code==403,'admin cannot act as customer')
code,_=req('PUT','/api/v1/medicines/2',{'online_sale_allowed':True},user)
check(code==403,'customer cannot configure purchase policy')
code,body=req('POST','/api/v1/pharmacist/prescriptions/1/review',{'decision':'APPROVED','content_version':1},legacy)
check(code==410 and body['error']['code']=='REVIEW_WORKFLOW_RETIRED','legacy pharmacist review write retired')
code,body=req('PUT','/api/v1/medicines/1',{'sale_classification':'RX','classification_source':'TEST_FIXTURE_NOT_CLINICAL'},admin)
check(code==200,'classify RX fixture')
code,body=req('POST','/api/v1/cart/items',{'medicine_id':1,'quantity':1},user)
check(code==409 and body['error']['code']=='RX_ONLINE_PURCHASE_PROHIBITED','RX blocked regardless of review')
historic_email=f'v5-historic-{suffix}@example.test'
code,body=req('POST','/api/v1/auth/register',{'full_name':'V5 Historic Buyer','email':historic_email,'password':'V5Test123!'})
check(code==201,'historic buyer register'); historic=body['access_token']
historic_uid=int(test_sql(f"SELECT id FROM users WHERE email='{historic_email}'"))
pharmacist_id=int(test_sql("SELECT id FROM users WHERE email='pharmacist@aipharmacy.vn'"))
rx_name,rx_price,rx_unit=test_sql('SELECT name,price,unit FROM medicines WHERE id=1').split('\t')
test_sql(f"INSERT INTO prescriptions (user_id,status,review_status,content_version,reviewed_version,reviewed_by,reviewed_at,ai_schema_version,ai_engine) VALUES ({historic_uid},'CONFIRMED','APPROVED',1,1,{pharmacist_id},NOW(),'2.0','mock-test-fixture')")
historic_prescription=int(test_sql(f'SELECT MAX(id) FROM prescriptions WHERE user_id={historic_uid}'))
test_sql(f"INSERT INTO orders (user_id,prescription_id,status,total_amount) VALUES ({historic_uid},{historic_prescription},'PENDING_PAYMENT',{rx_price})")
historic_order=int(test_sql(f'SELECT MAX(id) FROM orders WHERE user_id={historic_uid}'))
test_sql(f"INSERT INTO order_items (order_id,medicine_id,medicine_name,quantity,unit_price,total_price,unit_snapshot,classification_snapshot) VALUES ({historic_order},1,'{rx_name}',1,{rx_price},{rx_price},'{rx_unit}','RX')")
code,body=req('POST',f'/api/v1/orders/{historic_order}/pay',{},historic)
check(code==409 and body['error']['code']=='RX_ONLINE_PURCHASE_PROHIBITED','historically approved RX order still cannot pay')
check(test_sql(f'SELECT status FROM orders WHERE id={historic_order}')=='PENDING_PAYMENT','historic RX order preserved')
test_sql(f"UPDATE orders SET status='DRAFT' WHERE id={historic_order}")
code,body=req('POST',f'/api/v1/orders/{historic_order}/checkout',{},historic)
check(code==409 and body['error']['code']=='RX_ONLINE_PURCHASE_PROHIBITED','historically approved RX draft cannot checkout')
check(test_sql(f'SELECT status FROM orders WHERE id={historic_order}')=='DRAFT','historic RX draft remains intact')
code,body=req('POST','/api/v1/cart/items',{'medicine_id':3,'quantity':1},user)
check(code==409 and body['error']['code']=='MEDICINE_CLASSIFICATION_UNKNOWN','UNKNOWN blocked')
# Controlled SQL timestamps exercise the exact exclusive cutoff used by
# PurchasePolicy: paid_at > now - INTERVAL policy_days DAY.
for days in (7,30,45):
    cutoff=f"DATE_SUB(CAST('2026-11-29 12:00:00' AS DATETIME), INTERVAL {days} DAY)"
    before,exact,after=test_sql(f"SELECT TIMESTAMPADD(SECOND,1,{cutoff})>{cutoff}, {cutoff}>{cutoff}, TIMESTAMPADD(SECOND,-1,{cutoff})>{cutoff}").split('\t')
    check((before,exact,after)==('1','0','0'),f'exact {days}-day rolling cutoff')
tz=test_sql("SELECT @@session.time_zone,@@system_time_zone").split('\t')
check(len(tz)==2,'database timezone recorded')
print('V5_POLICY_SMOKE_PASS; unit=',unit)
