import os,sys
from datetime import timedelta
sys.path.insert(0,os.path.dirname(os.path.dirname(__file__)))
from fastapi.testclient import TestClient
from backend.main import app,GoldMine,LegionResearch,TroopResearch,Commander,SessionLocal,now,gold_mine_upgrade_crystal_cost,free_workers_for_castle_level,base_workers_for_castle_level,construction_time_multiplier,construction_duration_seconds
import uuid
from sqlalchemy import select

client=TestClient(app)

def account():
 email=f'{uuid.uuid4().hex}@example.com'
 password='Persia-test-password-2026'
 r=client.post('/v1/auth/register',json={'email':email,'password':password})
 assert r.status_code==201
 return {'Authorization':'Bearer '+r.json()['access_token']}

def test_health():
 r=client.get('/health')
 assert r.status_code==200 and r.json()['status']=='ok'

def test_register_and_state():
 h=account()
 r=client.get('/v1/player/state',headers=h)
 assert r.status_code==200 and r.json()['resources']['coins']==500
 assert len(r.json()['gold_mines'])==5
 assert all(m['level']==1 and m['daily_coins']==30 for m in r.json()['gold_mines'])

def test_purchase_open_and_idempotency():
 h=account()
 h['Idempotency-Key']='purchase-one'
 a=client.post('/v1/market/buy',json={'item_code':'wood_crate'},headers=h)
 b=client.post('/v1/market/buy',json={'item_code':'wood_crate'},headers=h)
 assert a.status_code==200 and a.json()==b.json() and a.json()['state']['resources']['coins']==410
 h['Idempotency-Key']='open-one'
 c=client.post('/v1/inventory/open',json={'item_code':'wood_crate'},headers=h)
 assert c.status_code==200 and c.json()['state']['resources']['wood']==500

def test_market_and_inventory_idempotency_keys_cannot_be_reused_for_other_actions():
 h=account()
 h['Idempotency-Key']='reuse-buy-key'
 bought=client.post('/v1/market/buy',json={'item_code':'wood_crate'},headers=h)
 assert bought.status_code==200
 different_item=client.post('/v1/market/buy',json={'item_code':'stone_crate'},headers=h)
 wrong_action=client.post('/v1/inventory/open',json={'item_code':'wood_crate'},headers=h)
 assert different_item.status_code==409
 assert wrong_action.status_code==409
 state=client.get('/v1/player/state',headers=h).json()
 assert state['resources']['coins']==410
 assert state['inventory']['wood_crate']==1

def test_inventory_idempotency_key_cannot_open_a_different_bundle():
 h=account()
 for code,key in [('wood_crate','buy-wood-for-idem'),('stone_crate','buy-stone-for-idem')]:
  h['Idempotency-Key']=key
  assert client.post('/v1/market/buy',json={'item_code':code},headers=h).status_code==200
 h['Idempotency-Key']='open-one-bundle-only'
 first=client.post('/v1/inventory/open',json={'item_code':'wood_crate'},headers=h)
 retry=client.post('/v1/inventory/open',json={'item_code':'stone_crate'},headers=h)
 assert first.status_code==200
 assert retry.status_code==409
 state=client.get('/v1/player/state',headers=h).json()
 assert state['resources']['wood']==500
 assert state['resources']['stone']==0
 assert state['inventory']['stone_crate']==1

def test_manual_gold_card_claim_is_one_card_and_uses_rolling_24_hours():
 h=account()
 before=client.get('/v1/player/state',headers=h).json()
 assert before['daily_free_gold_card']['available'] is True
 h['Idempotency-Key']='manual-card-claim-1'
 first=client.post('/v1/events/daily-commander-cards/claim',headers=h)
 assert first.status_code==200
 assert first.json()['rewards']=={'gold_commander_card':1,'silver_commander_card':5}
 assert first.json()['next_claim_at']
 # A retry with the same idempotency key returns the original reward without duplication.
 second=client.post('/v1/events/daily-commander-cards/claim',headers=h)
 assert second.status_code==200 and second.json()==first.json()
 h['Idempotency-Key']='manual-card-claim-too-soon'
 blocked=client.post('/v1/events/daily-commander-cards/claim',headers=h)
 assert blocked.status_code==429
 state=client.get('/v1/player/state',headers=h).json()
 assert state['inventory']['gold_commander_card']==1
 assert state['inventory']['silver_commander_card']==5
 assert state['daily_free_gold_card']['available'] is False


def test_daily_login_vip_claim_is_once_per_server_day():
 h=account()
 first=client.post('/v1/player/daily-login',headers=h)
 second=client.post('/v1/player/daily-login',headers=h)
 assert first.status_code==200 and second.status_code==200
 assert first.json()['vip_points_awarded']==300
 assert first.json()['vip']['points']==300
 assert first.json()['daily_login']['monthly_reward_step']==1
 assert second.json()==first.json()
 state=client.get('/v1/player/state',headers=h)
 assert state.status_code==200
 assert state.json()['vip']['points']==300
 assert state.json()['daily_login']['monthly_reward_step']==1

def test_five_gold_mines_accrue_offline_using_server_time():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 player_id=state['player_id']
 db=SessionLocal()
 try:
  mines=db.scalars(select(GoldMine).where(GoldMine.player_id==player_id)).all()
  assert len(mines)==5
  for mine in mines:
   mine.last_paid_at=now()-timedelta(days=2)
  db.commit()
 finally:
  db.close()
 claim=client.post('/v1/player/daily-login',headers=h)
 assert claim.status_code==200
 payload=claim.json()['gold_mine_production']
 assert payload['coins_awarded']==300
 assert len(payload['mines'])==5
 assert all(m['days_accrued']==2 and m['coins_awarded']==60 for m in payload['mines'])
 final=client.get('/v1/player/state',headers=h).json()
 assert final['resources']['coins']==800


def test_gold_mine_upgrade_crystal_cost_schedule():
 expected=[15,35,50,70,90,120,150,170,200,220,240,260,300,310,320]
 assert [gold_mine_upgrade_crystal_cost(level) for level in range(1,16)]==expected
 assert gold_mine_upgrade_crystal_cost(16) is None
 h=account()
 state=client.get('/v1/player/state',headers=h)
 assert state.status_code==200
 assert all(m['next_upgrade_crystals']==15 for m in state.json()['gold_mines'])


def test_gold_mine_upgrade_spends_server_balance_atomically():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 player_id=state['player_id']
 db=SessionLocal()
 try:
  from backend.main import Player
  player=db.get(Player,player_id)
  player.crystals=15
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-upgrade-1'
 first=client.post('/v1/gold-mines/1/upgrade',headers=h)
 second=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert first.status_code==200
 assert first.json()==second.json()
 assert first.json()['level']==2
 assert first.json()['crystals_spent']==15
 assert first.json()['crystals_remaining']==0
 state=client.get('/v1/player/state',headers=h).json()
 assert state['resources']['crystals']==0
 assert state['gold_mines'][0]['level']==2
 assert state['gold_mines'][0]['daily_coins']==65

def test_gold_mine_upgrade_rejects_missing_crystals_and_bad_slot():
 h=account()
 h['Idempotency-Key']='mine-upgrade-no-crystals'
 insufficient=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert insufficient.status_code==400
 h['Idempotency-Key']='mine-upgrade-bad-slot'
 missing=client.post('/v1/gold-mines/6/upgrade',headers=h)
 assert missing.status_code==404
 state=client.get('/v1/player/state',headers=h).json()
 assert state['gold_mines'][0]['level']==1


def test_gold_mine_upgrade_preserves_partial_day_production_time():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 player_id=state['player_id']
 from backend.main import Player
 db=SessionLocal()
 try:
  player=db.get(Player,player_id)
  player.crystals=15
  mine=db.scalar(select(GoldMine).where(GoldMine.player_id==player_id,GoldMine.slot==1))
  started=now()-timedelta(hours=12)
  mine.last_paid_at=started
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-upgrade-preserve-remainder'
 upgraded=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert upgraded.status_code==200
 db=SessionLocal()
 try:
  mine=db.scalar(select(GoldMine).where(GoldMine.player_id==player_id,GoldMine.slot==1))
  persisted=mine.last_paid_at
  if persisted.tzinfo is None and started.tzinfo is not None:
   started=started.replace(tzinfo=None)
  assert abs((persisted-started).total_seconds())<2
 finally:
  db.close()


def test_gold_mine_upgrade_rejects_idempotency_key_used_by_market():
 h=account()
 h['Idempotency-Key']='shared-operation-key'
 purchase=client.post('/v1/market/buy',json={'item_code':'wood_crate'},headers=h)
 assert purchase.status_code==200
 upgrade=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert upgrade.status_code==409
 state=client.get('/v1/player/state',headers=h).json()
 assert state['gold_mines'][0]['level']==1
 assert state['resources']['crystals']==0


def test_gold_mine_upgrade_rejects_level_above_maximum():
 h=account()
 player_id=client.get('/v1/player/state',headers=h).json()['player_id']
 db=SessionLocal()
 try:
  from backend.main import Player
  player=db.get(Player,player_id)
  player.crystals=1000
  mine=db.scalar(select(GoldMine).where(GoldMine.player_id==player_id,GoldMine.slot==1))
  mine.level=16
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-upgrade-at-cap'
 response=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert response.status_code==400
 state=client.get('/v1/player/state',headers=h).json()
 assert state['gold_mines'][0]['level']==16
 assert state['resources']['crystals']==1000


def test_legion_capacity_starts_with_one_and_researches_unlock_at_castle_levels():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 assert state['legions']['base_legions']==1
 assert state['legions']['max_active_legions']==1
 assert [r['required_castle_level'] for r in state['legions']['researches']]==[5,18,24]
 assert not any(r['available'] for r in state['legions']['researches'])
 player_id=state['player_id']
 from backend.main import Player
 db=SessionLocal()
 try:
  player=db.get(Player,player_id)
  player.castle_level=18
  db.commit()
 finally:
  db.close()
 state=client.get('/v1/player/state',headers=h).json()
 assert [r['available'] for r in state['legions']['researches']]==[True,False,False]


def test_legion_capacity_counts_only_completed_research_and_vip_eight():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 player_id=state['player_id']
 from backend.main import Player
 db=SessionLocal()
 try:
  player=db.get(Player,player_id)
  player.castle_level=24
  player.vip_level=8
  researches=db.scalars(select(LegionResearch).where(LegionResearch.player_id==player_id)).all()
  for row in researches:
   row.completed=True
  db.commit()
 finally:
  db.close()
 state=client.get('/v1/player/state',headers=h).json()
 assert state['legions']['vip_8_bonus_unlocked'] is True
 assert state['legions']['max_active_legions']==5
 assert all(r['completed'] for r in state['legions']['researches'])


def test_vip_eight_does_not_skip_required_legion_researches():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 player_id=state['player_id']
 from backend.main import Player
 db=SessionLocal()
 try:
  player=db.get(Player,player_id)
  player.castle_level=24
  player.vip_level=8
  researches=db.scalars(select(LegionResearch).where(LegionResearch.player_id==player_id)).all()
  researches[1].completed=True
  researches[2].completed=True
  db.commit()
 finally:
  db.close()
 state=client.get('/v1/player/state',headers=h).json()
 assert state['legions']['max_active_legions']==1
 assert state['legions']['vip_8_bonus_unlocked'] is False
 assert state['legions']['researches'][0]['available'] is True
 assert state['legions']['researches'][1]['available'] is False


def test_troop_research_state_has_three_independent_stats_for_four_classes():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 research=state['troop_research']
 assert [r['troop_class'] for r in research]==['infantry','cavalry','archers','war_machines']
 assert all(r['attack_level']==0 and r['defense_level']==0 and r['hp_level']==0 for r in research)
 player_id=state['player_id']
 db=SessionLocal()
 try:
  row=db.scalar(select(TroopResearch).where(TroopResearch.player_id==player_id,TroopResearch.troop_class=='infantry'))
  row.attack_level=2
  row.defense_level=1
  row.hp_level=3
  db.commit()
 finally:
  db.close()
 refreshed=client.get('/v1/player/state',headers=h).json()['troop_research']
 infantry=next(r for r in refreshed if r['troop_class']=='infantry')
 assert (infantry['attack_level'],infantry['defense_level'],infantry['hp_level'])==(2,1,3)
 assert all(r['attack_level']==0 for r in refreshed if r['troop_class']!='infantry')


def test_monthly_login_track_advances_one_step_after_a_missed_day():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 from backend.main import Player
 db=SessionLocal()
 try:
  player=db.get(Player,state['player_id'])
  player.last_daily_login_date=(now()-timedelta(days=1)).date().isoformat()
  player.monthly_login_step=7
  db.commit()
 finally:
  db.close()
 claim=client.post('/v1/player/daily-login',headers=h)
 assert claim.status_code==200
 assert claim.json()['daily_login']['monthly_reward_step']==8
 refreshed=client.get('/v1/player/state',headers=h).json()
 assert refreshed['daily_login']['monthly_reward_step']==8


def test_monthly_login_track_wraps_after_step_thirty():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 from backend.main import Player
 db=SessionLocal()
 try:
  player=db.get(Player,state['player_id'])
  player.last_daily_login_date=(now()-timedelta(days=1)).date().isoformat()
  player.monthly_login_step=30
  db.commit()
 finally:
  db.close()
 claim=client.post('/v1/player/daily-login',headers=h)
 assert claim.status_code==200
 assert claim.json()['daily_login']['monthly_reward_step']==1


def test_commander_catalog_and_unlock_requires_ten_cards():
 h=account()
 payload=client.get('/v1/commanders',headers=h)
 assert payload.status_code==200
 commanders=payload.json()['commanders']
 assert len(commanders)==4
 assert all(c['display_name']=='فرمانده ناشناس' and not c['unlocked'] for c in commanders)
 assert payload.json()['active_commander_slots'] is None
 assert payload.json()['active_commander_slots_status']=='awaiting_design'
 assert all(c['identity_hidden'] is True for c in commanders)
 assert all(c['display_name']=='فرمانده ناشناس' for c in commanders)
 assert all(c['troop_class']=='unknown' and c['rank']=='unknown' for c in commanders)
 assert all(c['portrait_key']=='commanders/unknown_silhouette' for c in commanders)
 assert {c['commander_id'] for c in commanders}=={'commander_slot_1','commander_slot_2','commander_slot_3','commander_slot_4'}
 player_id=client.get('/v1/player/state',headers=h).json()['player_id']
 db=SessionLocal()
 try:
  commander=db.scalar(select(Commander).where(Commander.player_id==player_id,Commander.commander_id=='s_rustam'))
  commander.cards=9
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='commander-unlock-short'
 insufficient=client.post('/v1/commanders/commander_slot_1/unlock',headers=h)
 assert insufficient.status_code==400
 db=SessionLocal()
 try:
  commander=db.scalar(select(Commander).where(Commander.player_id==player_id,Commander.commander_id=='s_rustam'))
  commander.cards=10
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='commander-unlock-exact'
 first=client.post('/v1/commanders/commander_slot_1/unlock',headers=h)
 second=client.post('/v1/commanders/s_rustam/unlock',headers=h)
 assert first.status_code==200 and first.json()==second.json()
 assert first.json()['cards_spent']==10
 assert first.json()['commander']['unlocked'] is True
 assert first.json()['commander']['cards']==0
 unlocked_state=client.get('/v1/commanders',headers=h).json()['commanders']
 rustam=next(c for c in unlocked_state if c['commander_id']=='s_rustam')
 assert rustam['identity_hidden'] is False
 assert rustam['display_name']=='رستم'
 assert rustam['troop_class']=='infantry' and rustam['rank']=='S'
 assert rustam['portrait_key']=='commanders/s_rustam'
 h['Idempotency-Key']='commander-unlock-exact'
 reused_for_other=client.post('/v1/commanders/s_ariobarzan/unlock',headers=h)
 assert reused_for_other.status_code==409


def test_commander_star_costs_and_first_feather_cost():
 h=account()
 player_id=client.get('/v1/player/state',headers=h).json()['player_id']
 db=SessionLocal()
 try:
  commander=db.scalar(select(Commander).where(Commander.player_id==player_id,Commander.commander_id=='s_sorana'))
  commander.cards=210
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='commander-cavalry-unlock'
 unlocked=client.post('/v1/commanders/s_sorana/unlock',headers=h)
 assert unlocked.status_code==200 and unlocked.json()['commander']['cards']==200
 expected=[20,30,40,50,60]
 for index,cost in enumerate(expected,1):
  h['Idempotency-Key']=f'commander-cavalry-star-{index}'
  response=client.post('/v1/commanders/s_sorana/upgrade-star',headers=h)
  assert response.status_code==200
  assert response.json()['stars']==index
  assert response.json()['cards_spent']==cost
  assert response.json()['cards_remaining']==200-sum(expected[:index])
 h['Idempotency-Key']='commander-cavalry-star-six'
 capped=client.post('/v1/commanders/s_sorana/upgrade-star',headers=h)
 assert capped.status_code==400
 db=SessionLocal()
 try:
  commander=db.scalar(select(Commander).where(Commander.player_id==player_id,Commander.commander_id=='s_sorana'))
  commander.cards=69
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='commander-cavalry-feather-short'
 insufficient=client.post('/v1/commanders/s_sorana/upgrade-feather',headers=h)
 assert insufficient.status_code==400
 db=SessionLocal()
 try:
  commander=db.scalar(select(Commander).where(Commander.player_id==player_id,Commander.commander_id=='s_sorana'))
  commander.cards=70
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='commander-cavalry-feather-first'
 feather=client.post('/v1/commanders/s_sorana/upgrade-feather',headers=h)
 assert feather.status_code==200
 assert feather.json()['feather_level']==1
 assert feather.json()['cards_spent']==70
 assert feather.json()['cards_remaining']==0
 h['Idempotency-Key']='commander-cavalry-feather-next'
 next_feather=client.post('/v1/commanders/s_sorana/upgrade-feather',headers=h)
 assert next_feather.status_code==400


def test_new_research_and_commander_records_have_explicit_zero_defaults():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 assert all(r['attack_level']==0 and r['defense_level']==0 and r['hp_level']==0 for r in state['troop_research'])
 assert all(c['cards']==0 and c['unlocked'] is False and c['stars']==0 and c['feather_level']==0 for c in state['commanders'])


def test_silver_commander_card_can_be_bought_for_350_coins():
 h=account()
 catalog=client.get('/v1/market/catalog').json()['items']
 assert catalog['silver_commander_card']['price']==350
 h['Idempotency-Key']='buy-silver-card-once'
 first=client.post('/v1/market/buy',json={'item_code':'silver_commander_card'},headers=h)
 second=client.post('/v1/market/buy',json={'item_code':'silver_commander_card'},headers=h)
 assert first.status_code==200 and first.json()==second.json()
 assert first.json()['quantity']==1
 assert first.json()['state']['resources']['coins']==150
 assert first.json()['state']['inventory']['silver_commander_card']==1


def test_city_layout_is_private_to_authenticated_player_and_persists():
 h=account()
 payload={"buildings":[
  {"kind":"citadel","level":1,"position":[5,0,-8]},
  {"kind":"gold_mine","level":1,"position":[-5,0,-14]},
  {"kind":"gold_mine","level":1,"position":[1,0,-14]},
  {"kind":"gold_mine","level":1,"position":[9,0,-14]},
  {"kind":"gold_mine","level":1,"position":[15,0,-14]},
  {"kind":"gold_mine","level":1,"position":[-5,0,-8]},
  {"kind":"farm","level":1,"position":[-20,0,2]}
 ]}
 saved=client.put('/v1/city/layout',headers=h,json=payload)
 assert saved.status_code==200
 normalized=saved.json()['buildings']
 assert len(normalized)==len(payload['buildings'])
 assert [item['slot'] for item in normalized if item['kind']=='gold_mine']==[1,2,3,4,5]
 assert all(item['position']==[float(value) for value in original['position']] for item,original in zip(normalized,payload['buildings']))
 loaded=client.get('/v1/city/layout',headers=h)
 assert loaded.status_code==200 and loaded.json()['buildings']==normalized
 state=client.get('/v1/player/state',headers=h).json()
 assert state['city_layout']==normalized
 assert client.get('/v1/city/layout').status_code==401


def test_city_layout_rejects_missing_or_duplicate_citadel_and_too_many_mines():
 h=account()
 missing=client.put('/v1/city/layout',headers=h,json={"buildings":[{"kind":"farm","level":1,"position":[0,0,0]}]})
 assert missing.status_code==422
 duplicate=client.put('/v1/city/layout',headers=h,json={"buildings":[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  {"kind":"citadel","level":1,"position":[5,0,5]}
 ]})
 assert duplicate.status_code==422
 mines=[{"kind":"gold_mine","level":1,"position":[i,0,0]} for i in range(6)]
 mines.append({"kind":"citadel","level":1,"position":[0,0,0]})
 too_many=client.put('/v1/city/layout',headers=h,json={"buildings":mines})
 assert too_many.status_code==422


def test_city_layout_rejects_unknown_kinds_invalid_levels_and_out_of_bounds_positions():
 h=account()
 cases=[
  [{"kind":"unknown_building","level":1,"position":[0,0,0]},{"kind":"citadel","level":1,"position":[0,0,0]}],
  [{"kind":"citadel","level":36,"position":[0,0,0]}],
  [{"kind":"gold_mine","level":17,"position":[0,0,0]},{"kind":"citadel","level":1,"position":[0,0,0]}],
  [{"kind":"citadel","level":1,"position":[61,0,0]}],
  [{"kind":"citadel","level":1,"position":[0,0,0],"owner_id":"other"}],
 ]
 for buildings in cases:
  response=client.put('/v1/city/layout',headers=h,json={"buildings":buildings})
  assert response.status_code==422


def test_city_layout_cannot_change_server_owned_resources():
 h=account()
 before=client.get('/v1/player/state',headers=h).json()['resources']
 initial={"buildings":[
  {"kind":"citadel","level":1,"position":[5,0,-8]},
  *[{"kind":"gold_mine","level":1,"position":[i*5,0,-14]} for i in range(5)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=initial).status_code==200
 changed={"buildings":[{"kind":"citadel","level":35,"position":[5,0,-8]},*initial["buildings"][1:]]}
 response=client.put('/v1/city/layout',headers=h,json=changed)
 assert response.status_code==409
 after=client.get('/v1/player/state',headers=h).json()['resources']
 assert after==before


def test_city_layout_rejects_non_finite_coordinates_before_persistence():
 from backend.main import validate_city_layout
 from fastapi import HTTPException
 try:
  validate_city_layout([{"kind":"citadel","level":1,"position":[0,float("nan"),0]}])
  assert False, "non-finite coordinates must be rejected"
 except HTTPException as error:
  assert error.status_code==422


def test_city_layout_cannot_be_used_to_create_remove_or_upgrade_buildings():
 h=account()
 base={"buildings":[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  *[{"kind":"gold_mine","level":1,"position":[i,0,0]} for i in range(5)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=base).status_code==200
 upgraded={"buildings":[dict(item) for item in base["buildings"]]}
 upgraded["buildings"][1]["level"]=2
 assert client.put('/v1/city/layout',headers=h,json=upgraded).status_code==409
 removed={"buildings":base["buildings"][:-1]}
 assert client.put('/v1/city/layout',headers=h,json=removed).status_code==409
 added={"buildings":base["buildings"]+[{"kind":"farm","level":1,"position":[10,0,10]}]}
 assert client.put('/v1/city/layout',headers=h,json=added).status_code==409


def test_new_city_layout_cannot_seed_pre_upgraded_buildings_or_wrong_gold_mine_count():
 h=account()
 invalid_level={"buildings":[
  {"kind":"citadel","level":2,"position":[0,0,0]},
  *[{"kind":"gold_mine","level":1,"position":[i,0,0]} for i in range(5)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=invalid_level).status_code==422
 missing_mine={"buildings":[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  *[{"kind":"gold_mine","level":1,"position":[i,0,0]} for i in range(4)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=missing_mine).status_code==422


def test_authoritative_gold_mine_upgrade_updates_city_snapshot():
 h=account()
 payload={"buildings":[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  *[{"kind":"gold_mine","level":1,"position":[i,0,0]} for i in range(5)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=payload).status_code==200
 from backend.main import Player
 db=SessionLocal()
 try:
  player_id=client.get('/v1/player/state',headers=h).json()['player_id']
  player=db.get(Player,player_id)
  player.crystals=15
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-upgrade-slot-1-test'
 upgraded=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert upgraded.status_code==200
 layout=client.get('/v1/city/layout',headers=h).json()['buildings']
 mine=next(item for item in layout if item['kind']=='gold_mine')
 assert mine['level']==2


def test_gold_mine_slot_identity_survives_layout_reordering():
 h=account()
 original=[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  *[{"kind":"gold_mine","slot":slot,"level":1,"position":[slot*3,0,0]} for slot in range(1,6)]
 ]
 assert client.put('/v1/city/layout',headers=h,json={"buildings":original}).status_code==200
 # Reorder the presentation list while keeping each mine's explicit server slot.
 reordered=[original[0],original[3],original[5],original[1],original[4],original[2]]
 saved=client.put('/v1/city/layout',headers=h,json={"buildings":reordered})
 assert saved.status_code==200
 from backend.main import Player
 db=SessionLocal()
 try:
  player_id=client.get('/v1/player/state',headers=h).json()['player_id']
  player=db.get(Player,player_id)
  player.crystals=15
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-slot-identity-upgrade'
 upgraded=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert upgraded.status_code==200 and upgraded.json()['slot']==1
 mines=[entry for entry in client.get('/v1/city/layout',headers=h).json()['buildings'] if entry['kind']=='gold_mine']
 assert next(entry for entry in mines if entry['slot']==1)['level']==2
 assert all(entry['level']==1 for entry in mines if entry['slot']!=1)


def test_city_layout_rejects_duplicate_or_invalid_gold_mine_slots():
 h=account()
 buildings=[{"kind":"citadel","level":1,"position":[0,0,0]}]
 buildings += [{"kind":"gold_mine","slot":1,"level":1,"position":[i,0,0]} for i in range(5)]
 response=client.put('/v1/city/layout',headers=h,json={"buildings":buildings})
 assert response.status_code==422



def test_gold_mine_upgrade_rejects_incomplete_city_snapshot_without_charging():
 h=account()
 payload={"buildings":[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  *[{"kind":"gold_mine","slot":slot,"level":1,"position":[slot*3,0,0]} for slot in range(1,6)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=payload).status_code==200
 from backend.main import Player,GoldMine
 db=SessionLocal()
 try:
  player_id=client.get('/v1/player/state',headers=h).json()['player_id']
  player=db.get(Player,player_id)
  player.crystals=15
  player.city_layout=[entry for entry in player.city_layout if not (entry.get("kind")=="gold_mine" and entry.get("slot")==1)]
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-upgrade-missing-layout-slot'
 response=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert response.status_code==409
 db=SessionLocal()
 try:
  player=db.get(Player,player_id)
  mine=db.scalar(select(GoldMine).where(GoldMine.player_id==player_id,GoldMine.slot==1))
  assert player.crystals==15
  assert mine.level==1
 finally:
  db.close()



def test_legacy_gold_mine_layout_migrates_slots_during_upgrade():
 h=account()
 payload={"buildings":[
  {"kind":"citadel","level":1,"position":[0,0,0]},
  *[{"kind":"gold_mine","level":1,"position":[slot*3,0,0]} for slot in range(1,6)]
 ]}
 assert client.put('/v1/city/layout',headers=h,json=payload).status_code==200
 from backend.main import Player
 db=SessionLocal()
 try:
  player_id=client.get('/v1/player/state',headers=h).json()['player_id']
  player=db.get(Player,player_id)
  player.crystals=15
  player.city_layout=[{key:value for key,value in entry.items() if key!="slot"} for entry in player.city_layout]
  db.commit()
 finally:
  db.close()
 h['Idempotency-Key']='mine-upgrade-legacy-layout-migration'
 upgraded=client.post('/v1/gold-mines/1/upgrade',headers=h)
 assert upgraded.status_code==200 and upgraded.json()['level']==2
 mines=[entry for entry in client.get('/v1/city/layout',headers=h).json()['buildings'] if entry['kind']=='gold_mine']
 assert {entry['slot'] for entry in mines}=={1,2,3,4,5}
 assert next(entry for entry in mines if entry['slot']==1)['level']==2


def test_worker_progression_and_castle_level_baselines():
 expected={1:10,4:10,5:12,10:22,14:29,15:30,20:35,25:40,26:43,27:47,28:50,30:50}
 for level,workers in expected.items():
  assert free_workers_for_castle_level(level)==workers
 assert base_workers_for_castle_level(15)==30
 assert base_workers_for_castle_level(20)==35
 assert base_workers_for_castle_level(25)==40
 assert base_workers_for_castle_level(28)==40
 assert free_workers_for_castle_level(28)==50


def test_worker_count_changes_construction_time_by_two_percent_per_worker():
 assert construction_time_multiplier(1,10)==1.0
 assert construction_time_multiplier(1,8)==1.04
 assert construction_time_multiplier(15,30)==1.0
 assert construction_time_multiplier(20,40)==0.9
 assert construction_time_multiplier(25,35)==1.1
 assert construction_time_multiplier(25,50)==0.8
 assert construction_time_multiplier(28,60)==0.6
 assert construction_time_multiplier(25,1000)==0.01
 assert construction_duration_seconds(100,25,35)==110
 assert construction_duration_seconds(100,25,50)==80
 assert construction_duration_seconds(1,25,1000)==1


def test_worker_state_reports_free_and_bonus_workforce_without_purchase_grant_endpoint():
 h=account()
 state=client.get('/v1/player/state',headers=h).json()
 assert state['workers']=={
  'castle_level':1,
  'free_workers':10,
  'base_workers':10,
  'bonus_workers':0,
  'total_workers':10,
  'max_free_workers':50,
  'purchase_pack_size':10,
  'time_change_per_worker_percent':2
 }
