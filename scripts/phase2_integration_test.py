"""Phase 2 business checks with labelled DB fixtures, test DB only."""
import json
import os
from pathlib import Path
import subprocess
import urllib.error
import urllib.request
import uuid
from PIL import Image, ImageDraw

import assert_test_database

ROOT = Path(__file__).resolve().parents[1]
API = os.environ.get('API', 'http://127.0.0.1:8081').rstrip('/')
assert_test_database.main()
values = {}
for line in (ROOT/'backend/.env').read_text().splitlines():
    if '=' in line and not line.lstrip().startswith('#'):
        k,v=line.split('=',1); values[k.strip()]=v.strip().strip('"').strip("'")
env=os.environ.copy();env['MYSQL_PWD']=values['MYSQL_PASSWORD']
mysql=['mysql','--protocol=tcp','-h','127.0.0.1','-P','3306','-u','aipharmacy',
       'ai_pharmacy_test','--batch','--skip-column-names']
def sql(q):
    result=subprocess.run(mysql+['-e',q],env=env,text=True,capture_output=True,check=True)
    return result.stdout.strip()
def req(method,path,body=None,token=None):
    headers={'content-type':'application/json'}
    if token: headers['authorization']='Bearer '+token
    request=urllib.request.Request(API+path,method=method,headers=headers,
        data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.urlopen(request,timeout=25) as response:
            return response.status,json.load(response)
    except urllib.error.HTTPError as error:
        return error.code,json.load(error)
def check(ok,label):
    if not ok: raise AssertionError(label)
    print('PASS',label,flush=True)
def login(email):
    code,body=req('POST','/api/v1/auth/login',{'email':email,'password':'Password123'})
    check(code==200,'login '+email.split('@')[0]);return body.get('data',body)['access_token']
admin=login('admin@aipharmacy.vn')
pharmacist=login('pharmacist@aipharmacy.vn')
user=login('user@aipharmacy.vn')
suffix=uuid.uuid4().hex[:12]

code,_=req('PUT','/api/v1/medicines/2',{'sale_classification':'OTC',
    'classification_source':'TEST_FIXTURE_NOT_CLINICAL'},pharmacist)
check(code==403,'pharmacist cannot classify catalog')
for med,classification in [(1,'RX'),(2,'OTC')]:
    code,body=req('PUT',f'/api/v1/medicines/{med}',{
        'sale_classification':classification,
        'classification_source':'TEST_FIXTURE_NOT_CLINICAL',
        'online_sale_allowed':classification=='OTC',
        'purchase_limit_enabled':False},admin)
    check(code==200 and body['data']['sale_classification']==classification,
          f'admin classifies fixture {med} as {classification}')
code,body=req('GET','/api/v1/medicines/3')
check(code==200 and body['data']['sale_classification']=='UNKNOWN',
      'unclassified medicine remains UNKNOWN')

# No test trigger exists (ERROR 1419); repository must maintain search_key.
fixture_name=f'PhaseTwoSearch{suffix}'
code,body=req('POST','/api/v1/medicines',{
    'name':fixture_name,'price':1000,'stock':0,'unit':'Hộp'},admin)
check(code==201 and body['data']['sale_classification']=='UNKNOWN',
      'new medicine defaults to UNKNOWN')
fixture_med=body['data']['id']
check(sql(f'SELECT search_key FROM medicines WHERE id={fixture_med}')==fixture_name.lower(),
      'create maintains search_key without trigger')
code,_=req('PUT',f'/api/v1/medicines/{fixture_med}',{'name':fixture_name+'Renamed'},admin)
check(code==200 and sql(f'SELECT search_key FROM medicines WHERE id={fixture_med}')==
      (fixture_name+'Renamed').lower(),'rename maintains search_key without trigger')

# Fresh users avoid modifying the seeded user's cart.
code,body=req('POST','/api/v1/auth/register',{'full_name':'Phase Two OTC',
    'email':f'phase2-otc-{suffix}@example.test','password':'Phase2Test123!'})
check(code==201,'create OTC buyer')
otc_token=body['access_token']
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},otc_token)
check(code==201,'add OTC to manual cart')
code,body=req('POST','/api/v1/orders',{},otc_token)
check(code==201,'manual OTC order created')
otc_order=body['data']['id']
code,_=req('POST',f'/api/v1/orders/{otc_order}/pay',{},otc_token)
check(code==200,'manual OTC mock payment')

code,body=req('POST','/api/v1/auth/register',{'full_name':'Phase Two RX',
    'email':f'phase2-rx-{suffix}@example.test','password':'Phase2Test123!'})
check(code==201,'create RX buyer')
rx_uid=body['user']['id'];rx_token=body['access_token']
code,_=req('POST','/api/v1/cart/items',{'medicine_id':1,'quantity':1},rx_token)
check(code==409,'V5 RX cannot enter online cart')
code,_=req('POST','/api/v1/cart/items',{'medicine_id':3,'quantity':1},rx_token)
check(code==409,'V5 UNKNOWN cannot enter online cart')

# Explicit test fixture; this is not an AI recognition result.
name,dosage,unit=sql('SELECT name,dosage,unit FROM medicines WHERE id=1').split('\t')
image_dir=ROOT/'backend/storage/prescriptions';image_dir.mkdir(parents=True,exist_ok=True)
image=image_dir/f'phase2_fixture_{suffix}.png'
fixture=Image.new('RGB',(900,300),'white')
canvas=ImageDraw.Draw(fixture)
canvas.text((30,30),'TEST FIXTURE - PRINTED PRESCRIPTION',fill='black')
canvas.text((30,100),f'{name}  SL: 2 {unit}',fill='black')
fixture.save(image)
relative=f'storage/prescriptions/{image.name}'
sql(f"INSERT INTO prescriptions (user_id,image_url,status,ai_schema_version,ai_engine) "
    f"VALUES ({rx_uid},'{relative}','PROCESSED','2.0','mock-test-fixture')")
rx_id=int(sql(f'SELECT MAX(id) FROM prescriptions WHERE user_id={rx_uid}'))
def image_status(token):
    request=urllib.request.Request(API+f'/api/v1/prescriptions/{rx_id}/image',
        headers={'authorization':'Bearer '+token})
    try:
        with urllib.request.urlopen(request,timeout=20) as response:
            return response.status,response.headers.get('cache-control')
    except urllib.error.HTTPError as error:
        return error.code,None
check(image_status(rx_token)==(200,'private, no-store'),'owner can privately read source image')
check(image_status(pharmacist)==(200,'private, no-store'),'pharmacist can privately read source image')
check(image_status(admin)[0]==403,'admin cannot read clinical image')
check(image_status(otc_token)[0]==404,'other user cannot read clinical image')
sql(f"INSERT INTO prescription_items "
    f"(prescription_id,detected_name,detected_strength,detected_unit,detected_quantity,raw_text,status) "
    f"VALUES ({rx_id},'{name}','{dosage}','{unit}',2,'TEST_FIXTURE_NOT_AI','NOT_FOUND')")
item_id=int(sql(f'SELECT MAX(id) FROM prescription_items WHERE prescription_id={rx_id}'))
code,_=req('POST',f'/api/v1/prescriptions/{rx_id}/confirm',{'items':[
    {'item_id':item_id,'medicine_id':1,'quantity':2}]},rx_token)
check(code==200,'user confirms exact RX fixture')
code,body=req('POST',f'/api/v1/prescriptions/{rx_id}/create-order',{},rx_token)
check(code==409 and body['error']['code']=='RX_ONLINE_PURCHASE_PROHIBITED',
      'V5 confirmed RX cannot create a new payable draft')
check(int(sql(f'SELECT COUNT(*) FROM orders WHERE prescription_id={rx_id}'))==0,
      'blocked RX creates no order')
code,_=req('GET','/api/v1/pharmacist/prescriptions',token=admin)
check(code==403,'ADMIN cannot access pharmacist queue')
code,_=req('POST',f'/api/v1/pharmacist/prescriptions/{rx_id}/review',
           {'decision':'APPROVED','content_version':2},admin)
check(code==410,'V5 retired review endpoint rejects ADMIN')
code,_=req('POST',f'/api/v1/pharmacist/prescriptions/{rx_id}/review',
           {'decision':'APPROVED','content_version':1},pharmacist)
check(code==410,'V5 retired review endpoint rejects legacy PHARMACIST')
check(int(sql(f'SELECT COUNT(*) FROM prescription_review_audit WHERE prescription_id={rx_id}'))==0,
      'retired review writes no audit row')

# A wrong strength must never become an automatically selected product.
sql(f"INSERT INTO prescriptions (user_id,status,ai_schema_version,ai_engine) "
    f"VALUES ({rx_uid},'PROCESSED','2.0','mock-test-fixture')")
wrong_rx=int(sql(f'SELECT MAX(id) FROM prescriptions WHERE user_id={rx_uid}'))
sql(f"INSERT INTO prescription_items "
    f"(prescription_id,detected_name,detected_strength,detected_quantity,status) "
    f"VALUES ({wrong_rx},'{name}','999mg',2,'NOT_FOUND')")
wrong_item=int(sql(f'SELECT MAX(id) FROM prescription_items WHERE prescription_id={wrong_rx}'))
code,_=req('POST',f'/api/v1/prescriptions/{wrong_rx}/confirm',{'items':[
    {'item_id':wrong_item,'medicine_id':1,'quantity':2}]},rx_token)
check(code==409,'wrong strength cannot be confirmed as same medicine')

# Missing AI quantity stays nullable until the user supplies a value.
sql(f"INSERT INTO prescriptions (user_id,status,ai_schema_version,ai_engine) "
    f"VALUES ({rx_uid},'PROCESSED','2.0','mock-test-fixture')")
null_rx=int(sql(f'SELECT MAX(id) FROM prescriptions WHERE user_id={rx_uid}'))
sql(f"INSERT INTO prescription_items "
    f"(prescription_id,detected_name,detected_strength,detected_quantity,status) "
    f"VALUES ({null_rx},'{name}','{dosage}',NULL,'NOT_FOUND')")
null_item=int(sql(f'SELECT MAX(id) FROM prescription_items WHERE prescription_id={null_rx}'))
code,body=req('GET',f'/api/v1/prescriptions/{null_rx}',token=rx_token)
check(code==200 and body['data']['items'][0]['detected_quantity'] is None,
      'missing AI quantity remains null in API')
code,_=req('POST',f'/api/v1/prescriptions/{null_rx}/confirm',{'items':[
    {'item_id':null_item,'medicine_id':1,'quantity':0}]},rx_token)
check(code==400,'missing quantity cannot be confirmed as zero')
code,_=req('POST',f'/api/v1/prescriptions/{null_rx}/confirm',{'items':[
    {'item_id':null_item,'medicine_id':1,'quantity':2}]},rx_token)
check(code==200,'user can explicitly supply missing quantity')
sql(f"UPDATE prescriptions SET image_url='{relative}' WHERE id={null_rx}")
code,body=req('POST',f'/api/v1/prescriptions/{null_rx}/create-order',{},rx_token)
check(code==409 and body['error']['code']=='RX_ONLINE_PURCHASE_PROHIBITED',
      'V5 clarified RX still cannot create online draft')
code,body=req('POST',f'/api/v1/pharmacist/prescriptions/{null_rx}/review',
    {'decision':'NEEDS_CLARIFICATION','content_version':2,
     'reason':'TEST_FIXTURE: verify dispensed quantity'},pharmacist)
check(code==410,'V5 retired pharmacist clarification write')
code,body=req('POST',f'/api/v1/prescriptions/{null_rx}/confirm',{'items':[
    {'item_id':null_item,'medicine_id':1,'quantity':3}]},rx_token)
check(code==409 and body['error']['code']=='INVALID_PRESCRIPTION_STATUS',
      'confirmed RX cannot re-enter retired pharmacist clarification flow')
check(int(sql(f'SELECT COUNT(*) FROM orders WHERE prescription_id={null_rx}'))==0,
      'RX revision does not create a new order')

# Classification changes after order creation must also block direct pay.
code,body=req('POST','/api/v1/auth/register',{'full_name':'Phase Two Change',
    'email':f'phase2-change-{suffix}@example.test','password':'Phase2Test123!'})
check(code==201,'create classification-change buyer')
change_token=body['access_token']
code,_=req('POST','/api/v1/cart/items',{'medicine_id':2,'quantity':1},change_token)
check(code==201,'prepare OTC order before classification change')
code,body=req('POST','/api/v1/orders',{},change_token)
check(code==201,'create OTC order before classification change')
change_order=body['data']['id']
try:
    code,_=req('PUT','/api/v1/medicines/2',{'sale_classification':'RX',
        'classification_source':'TEST_FIXTURE_NOT_CLINICAL'},admin)
    check(code==200,'test classification change to RX')
    code,_=req('POST',f'/api/v1/orders/{change_order}/pay',{},change_token)
    check(code==409,'direct pay blocked after OTC becomes RX')
finally:
    req('PUT','/api/v1/medicines/2',{'sale_classification':'OTC',
        'classification_source':'TEST_FIXTURE_NOT_CLINICAL'},admin)
print('PHASE2_INTEGRATION_PASS',flush=True)
