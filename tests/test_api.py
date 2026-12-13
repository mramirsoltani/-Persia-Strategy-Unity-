import os,sys
sys.path.insert(0,os.path.dirname(os.path.dirname(__file__)))
from fastapi.testclient import TestClient
from backend.main import app
import uuid
client=TestClient(app)
def account():
 email=f'{uuid.uuid4().hex}@example.com'; password='Persia-test-password-2026'
 r=client.post('/v1/auth/register',json={'email':email,'password':password}); assert r.status_code==201
 return {'Authorization':'Bearer '+r.json()['access_token']}
def test_health():
 r=client.get('/health'); assert r.status_code==200 and r.json()['status']=='ok'
def test_register_and_state():
 h=account(); r=client.get('/v1/player/state',headers=h); assert r.status_code==200 and r.json()['resources']['coins']==500
def test_purchase_open_and_idempotency():
 h=account(); h['Idempotency-Key']='purchase-one'
 a=client.post('/v1/market/buy',json={'item_code':'wood_crate'},headers=h); b=client.post('/v1/market/buy',json={'item_code':'wood_crate'},headers=h)
 assert a.status_code==200 and a.json()==b.json() and a.json()['state']['resources']['coins']==410
 h['Idempotency-Key']='open-one'; c=client.post('/v1/inventory/open',json={'item_code':'wood_crate'},headers=h)
 assert c.status_code==200 and c.json()['state']['resources']['wood']==500
