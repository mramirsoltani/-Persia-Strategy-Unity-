from __future__ import annotations
import base64,hashlib,hmac,json,os,secrets,time,uuid,math
from collections import Counter
from datetime import datetime,timedelta,timezone
from typing import Any
from fastapi import FastAPI,Depends,Header,HTTPException
from fastapi.security import HTTPBearer,HTTPAuthorizationCredentials
from pydantic import BaseModel,EmailStr,Field
from sqlalchemy import create_engine,select,String,Integer,BigInteger,DateTime,ForeignKey,JSON,UniqueConstraint,inspect,text
from sqlalchemy.orm import DeclarativeBase,Mapped,mapped_column,Session,sessionmaker

URL=os.getenv("DATABASE_URL","sqlite:///./persia_dev.db")
if URL.startswith("postgres://"): URL=URL.replace("postgres://","postgresql+psycopg://",1)
elif URL.startswith("postgresql://"): URL=URL.replace("postgresql://","postgresql+psycopg://",1)
SECRET=os.getenv("JWT_SECRET","")
if os.getenv("APP_ENV")=="production" and len(SECRET)<32: raise RuntimeError("JWT_SECRET must be at least 32 characters")
if not SECRET: SECRET="LOCAL-ONLY-"+secrets.token_urlsafe(32)
engine=create_engine(URL,pool_pre_ping=True,connect_args={"check_same_thread":False} if URL.startswith("sqlite") else {})
SessionLocal=sessionmaker(engine,expire_on_commit=False)

class Base(DeclarativeBase): pass

class Player(Base):
 __tablename__="players"
 id:Mapped[str]=mapped_column(String(36),primary_key=True,default=lambda:str(uuid.uuid4()))
 email:Mapped[str]=mapped_column(String(254),unique=True,index=True)
 password_hash:Mapped[str]=mapped_column(String(256))
 coins:Mapped[int]=mapped_column(BigInteger,default=500)
 crystals:Mapped[int]=mapped_column(BigInteger,default=0)
 gold:Mapped[int]=mapped_column(BigInteger,default=0)
 wood:Mapped[int]=mapped_column(BigInteger,default=0)
 stone:Mapped[int]=mapped_column(BigInteger,default=0)
 iron:Mapped[int]=mapped_column(BigInteger,default=0)
 food:Mapped[int]=mapped_column(BigInteger,default=500)
 shield_until:Mapped[datetime|None]=mapped_column(DateTime(timezone=True),nullable=True)
 vip_points:Mapped[int]=mapped_column(BigInteger,default=0)
 vip_level:Mapped[int]=mapped_column(Integer,default=0)
 last_daily_login_date:Mapped[str|None]=mapped_column(String(10),nullable=True)
 last_free_gold_card_claim_at:Mapped[datetime|None]=mapped_column(DateTime(timezone=True),nullable=True)
 monthly_login_step:Mapped[int]=mapped_column(Integer,default=0)
 castle_level:Mapped[int]=mapped_column(Integer,default=1)
 bonus_workers:Mapped[int]=mapped_column(Integer,default=0)
 city_layout:Mapped[list[dict[str,Any]]]=mapped_column(JSON,default=list)

class LegionResearch(Base):
 __tablename__="legion_researches"
 __table_args__=(UniqueConstraint("player_id","slot",name="uq_legion_research_player_slot"),)
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 player_id:Mapped[str]=mapped_column(ForeignKey("players.id"),index=True)
 slot:Mapped[int]=mapped_column(Integer)
 completed:Mapped[bool]=mapped_column(default=False)

class TroopResearch(Base):
 __tablename__="troop_researches"
 __table_args__=(UniqueConstraint("player_id","troop_class",name="uq_troop_research_player_class"),)
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 player_id:Mapped[str]=mapped_column(ForeignKey("players.id"),index=True)
 troop_class:Mapped[str]=mapped_column(String(24))
 attack_level:Mapped[int]=mapped_column(Integer,default=0)
 defense_level:Mapped[int]=mapped_column(Integer,default=0)
 hp_level:Mapped[int]=mapped_column(Integer,default=0)

class Commander(Base):
 __tablename__="commanders"
 __table_args__=(
  UniqueConstraint("player_id","commander_id",name="uq_commander_player_id"),
  UniqueConstraint("player_id","troop_class",name="uq_commander_player_class"),
 )
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 player_id:Mapped[str]=mapped_column(ForeignKey("players.id"),index=True)
 commander_id:Mapped[str]=mapped_column(String(40))
 troop_class:Mapped[str]=mapped_column(String(24))
 rank:Mapped[str]=mapped_column(String(8),default="S")
 cards:Mapped[int]=mapped_column(Integer,default=0)
 unlocked:Mapped[bool]=mapped_column(default=False)
 stars:Mapped[int]=mapped_column(Integer,default=0)
 feather_level:Mapped[int]=mapped_column(Integer,default=0)

class GoldMine(Base):
 __tablename__="gold_mines"
 __table_args__=(UniqueConstraint("player_id","slot",name="uq_gold_mine_player_slot"),)
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 player_id:Mapped[str]=mapped_column(ForeignKey("players.id"),index=True)
 slot:Mapped[int]=mapped_column(Integer)
 level:Mapped[int]=mapped_column(Integer,default=1)
 last_paid_at:Mapped[datetime]=mapped_column(DateTime(timezone=True),default=lambda:datetime.now(timezone.utc))

class Inventory(Base):
 __tablename__="inventory"
 __table_args__=(UniqueConstraint("player_id","code",name="uq_inventory_player_code"),)
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 player_id:Mapped[str]=mapped_column(ForeignKey("players.id"),index=True)
 code:Mapped[str]=mapped_column(String(40))
 qty:Mapped[int]=mapped_column(Integer,default=0)

class Operation(Base):
 __tablename__="operations"
 __table_args__=(UniqueConstraint("player_id","key",name="uq_player_idempotency"),)
 id:Mapped[int]=mapped_column(Integer,primary_key=True)
 player_id:Mapped[str]=mapped_column(ForeignKey("players.id"),index=True)
 key:Mapped[str]=mapped_column(String(80))
 kind:Mapped[str]=mapped_column(String(40))
 result:Mapped[dict[str,Any]]=mapped_column(JSON)
 created_at:Mapped[datetime]=mapped_column(DateTime(timezone=True),default=lambda:datetime.now(timezone.utc))

Base.metadata.create_all(engine)

# Lightweight forward migration for existing installations; create_all alone does not add columns.
def ensure_player_columns()->None:
 existing={column["name"] for column in inspect(engine).get_columns("players")}
 additions={
  "vip_points":"BIGINT NOT NULL DEFAULT 0",
  "crystals":"BIGINT NOT NULL DEFAULT 0",
  "vip_level":"INTEGER NOT NULL DEFAULT 0",
  "last_daily_login_date":"VARCHAR(10)",
  "last_free_gold_card_claim_at":"TIMESTAMP WITH TIME ZONE",
  "monthly_login_step":"INTEGER NOT NULL DEFAULT 0",
  "castle_level":"INTEGER NOT NULL DEFAULT 1",
  "bonus_workers":"INTEGER NOT NULL DEFAULT 0",
  "city_layout":"JSON NOT NULL DEFAULT '[]'",
 }
 with engine.begin() as connection:
  for name,definition in additions.items():
   if name not in existing:
    connection.execute(text(f"ALTER TABLE players ADD COLUMN {name} {definition}"))

ensure_player_columns()

app=FastAPI(title="Persia Strategy API",version="0.3.0")
auth=HTTPBearer(auto_error=False)
SILVER_COMMANDER_CARD_PRICE_COINS=350
ITEMS={"silver_commander_card":{"kind":"commander_card","amount":1,"price":SILVER_COMMANDER_CARD_PRICE_COINS},"wood_crate":{"kind":"bundle","resource":"wood","amount":500,"price":90},"stone_crate":{"kind":"bundle","resource":"stone","amount":350,"price":110},"iron_crate":{"kind":"bundle","resource":"iron","amount":200,"price":150},"food_crate":{"kind":"bundle","resource":"food","amount":600,"price":85},"peace_8":{"kind":"shield","hours":8,"price":120},"peace_12":{"kind":"shield","hours":12,"price":165},"peace_24":{"kind":"shield","hours":24,"price":300},"peace_48":{"kind":"shield","hours":48,"price":560},"peace_72":{"kind":"shield","hours":72,"price":800}}

DAILY_LOGIN_VIP_POINTS=300
MAX_CASTLE_LEVEL=30
GOLD_MINE_COUNT=5
GOLD_MINE_LEVEL_ONE_DAILY_COINS=30
GOLD_MINE_DAILY_INCREASE_PER_LEVEL=35
GOLD_MINE_UPGRADE_CRYSTAL_COSTS=(15,35,50,70,90,120,150,170,200,220,240,260,300,310,320)
# Free workforce progression. Levels 25+ use 40 workers as the neutral build-time baseline.
FREE_WORKERS_BY_CASTLE_LEVEL={
 1:10,2:10,3:10,4:10,
 5:12,6:14,7:16,8:18,9:20,10:22,11:24,12:26,13:28,14:29,15:30,
 16:31,17:32,18:33,19:34,20:35,
 21:36,22:37,23:38,24:39,25:40,26:43,27:47,28:50,29:50,30:50,
}
MAX_FREE_WORKERS=50
WORKER_PACK_SIZE=10
WORKER_TIME_CHANGE_PER_WORKER=0.02
MIN_CONSTRUCTION_TIME_SECONDS=1
MONTHLY_LOGIN_TRACK_LENGTH=30
# Monthly reward contents are intentionally not invented; configure after the player supplies
# the exact 30 rewards and quantities for the active month.
COMMANDER_CATALOG=(
 ("s_rustam","infantry","رستم"),
 ("s_sorana","cavalry","سورنا"),
 ("s_ariobarzan","archers","آریوبرزن"),
 ("s_babak_khorramdin","war_machines","بابک خرمدین"),
)
COMMANDER_CARDS_TO_UNLOCK=10
COMMANDER_STAR_CARD_COSTS=(20,30,40,50,60)
FIRST_FEATHER_CARD_COST=70

class Credentials(BaseModel):
 email:EmailStr
 password:str=Field(min_length=10,max_length=128)

class ItemRequest(BaseModel):
 item_code:str=Field(min_length=1,max_length=40)


class CityLayoutRequest(BaseModel):
 buildings:list[dict[str,Any]]=Field(max_length=128)

def now(): return datetime.now(timezone.utc)
def gold_mine_daily_rate(level:int)->int:
 return GOLD_MINE_LEVEL_ONE_DAILY_COINS+max(0,level-1)*GOLD_MINE_DAILY_INCREASE_PER_LEVEL

def gold_mine_upgrade_crystal_cost(current_level:int)->int|None:
 if current_level<1 or current_level>len(GOLD_MINE_UPGRADE_CRYSTAL_COSTS): return None
 return GOLD_MINE_UPGRADE_CRYSTAL_COSTS[current_level-1]

def free_workers_for_castle_level(castle_level:int)->int:
 level=max(1,min(MAX_CASTLE_LEVEL, int(castle_level)))
 return FREE_WORKERS_BY_CASTLE_LEVEL[level]

def base_workers_for_castle_level(castle_level:int)->int:
 # The neutral build-time baseline stays at 40 from castle level 25 onward,
 # even though free workforce continues growing to 50 by level 28.
 return min(40,free_workers_for_castle_level(castle_level))

def construction_time_multiplier(castle_level:int,assigned_workers:int)->float:
 if isinstance(assigned_workers,bool) or assigned_workers<0:
  raise ValueError("assigned_workers must be a non-negative integer")
 baseline=base_workers_for_castle_level(castle_level)
 multiplier=1.0+(baseline-assigned_workers)*WORKER_TIME_CHANGE_PER_WORKER
 return max(0.01,multiplier)

def construction_duration_seconds(base_duration_seconds:int,castle_level:int,assigned_workers:int)->int:
 if isinstance(base_duration_seconds,bool) or base_duration_seconds<1:
  raise ValueError("base_duration_seconds must be a positive integer")
 raw_duration=base_duration_seconds*construction_time_multiplier(castle_level,assigned_workers)
 adjusted=math.ceil(raw_duration-1e-9)
 return max(MIN_CONSTRUCTION_TIME_SECONDS,adjusted)

LEGION_RESEARCH_CASTLE_REQUIREMENTS={2:5,3:18,4:24}

def ensure_legion_researches(db:Session,player_id:str)->list[LegionResearch]:
 rows=db.scalars(select(LegionResearch).where(LegionResearch.player_id==player_id).order_by(LegionResearch.slot)).all()
 by_slot={row.slot:row for row in rows}
 for slot in (2,3,4):
  if slot not in by_slot:
   row=LegionResearch(player_id=player_id,slot=slot,completed=False)
   db.add(row); by_slot[slot]=row
 return [by_slot[slot] for slot in (2,3,4)]

TROOP_CLASSES=("infantry","cavalry","archers","war_machines")

def ensure_troop_researches(db:Session,player_id:str)->list[TroopResearch]:
 rows=db.scalars(select(TroopResearch).where(TroopResearch.player_id==player_id).order_by(TroopResearch.troop_class)).all()
 by_class={row.troop_class:row for row in rows}
 for troop_class in TROOP_CLASSES:
  if troop_class not in by_class:
   row=TroopResearch(player_id=player_id,troop_class=troop_class,attack_level=0,defense_level=0,hp_level=0)
   db.add(row); by_class[troop_class]=row
 return [by_class[name] for name in TROOP_CLASSES]

def troop_research_state(db:Session,p:Player)->list[dict[str,Any]]:
 rows=ensure_troop_researches(db,p.id)
 return [{"troop_class":row.troop_class,"attack_level":row.attack_level,"defense_level":row.defense_level,"hp_level":row.hp_level} for row in rows]

def ensure_commanders(db:Session,player_id:str)->list[Commander]:
 rows=db.scalars(select(Commander).where(Commander.player_id==player_id).order_by(Commander.troop_class)).all()
 by_class={row.troop_class:row for row in rows}
 for commander_id,troop_class,commander_name in COMMANDER_CATALOG:
  if troop_class not in by_class:
   row=Commander(player_id=player_id,commander_id=commander_id,troop_class=troop_class,rank="S",cards=0,unlocked=False,stars=0,feather_level=0)
   db.add(row); by_class[troop_class]=row
  else:
   # Keep existing player progress while migrating placeholder IDs to named Iranian commanders.
   by_class[troop_class].commander_id=commander_id
   by_class[troop_class].rank="S"
 return [by_class[troop_class] for _,troop_class,_ in COMMANDER_CATALOG]

def resolve_commander_id(requested_id:str)->str|None:
 # Public slot aliases prevent locked commander IDs from disclosing their identities.
 if requested_id in {row[0] for row in COMMANDER_CATALOG}:
  return requested_id
 slots={f"commander_slot_{index+1}":row[0] for index,row in enumerate(COMMANDER_CATALOG)}
 return slots.get(requested_id)

def commander_state(db:Session,p:Player)->list[dict[str,Any]]:
 rows=ensure_commanders(db,p.id)
 names={commander_id:name for commander_id,_,name in COMMANDER_CATALOG}
 return [{
  # Locked heroes share one anonymous portrait and opaque public slot ID.
  "commander_id":row.commander_id if row.unlocked else f"commander_slot_{index+1}",
  "display_name":names[row.commander_id] if row.unlocked else "فرمانده ناشناس",
  "identity_hidden":not row.unlocked,
  "portrait_key":f"commanders/{row.commander_id}" if row.unlocked else "commanders/unknown_silhouette",
  "troop_class":row.troop_class if row.unlocked else "unknown",
  "rank":row.rank if row.unlocked else "unknown",
  "cards":row.cards,"unlocked":row.unlocked,"stars":row.stars,
  "feather_level":row.feather_level,
  "next_star_card_cost":COMMANDER_STAR_CARD_COSTS[row.stars] if row.unlocked and row.stars<len(COMMANDER_STAR_CARD_COSTS) else None,
  "next_feather_card_cost":FIRST_FEATHER_CARD_COST if row.unlocked and row.stars==5 and row.feather_level==0 else None,
 } for index,row in enumerate(rows)]
def legion_state(db:Session,p:Player)->dict[str,Any]:
 researches=ensure_legion_researches(db,p.id)
 research_data=[]
 unlocked=1
 previous_completed=True
 for research in researches:
  required=LEGION_RESEARCH_CASTLE_REQUIREMENTS[research.slot]
  available=p.castle_level>=required and previous_completed and not research.completed
  research_data.append({"slot":research.slot,"required_castle_level":required,"available":available,"completed":research.completed})
  if research.completed and previous_completed:
   unlocked+=1
  previous_completed=previous_completed and research.completed
 vip_bonus=p.vip_level>=8 and unlocked==4
 if vip_bonus: unlocked=5
 return {"base_legions":1,"researches":research_data,"vip_8_bonus_unlocked":vip_bonus,"max_active_legions":unlocked}

def ensure_gold_mines(db:Session,player_id:str,created_at:datetime|None=None)->list[GoldMine]:
 paid_at=created_at or now()
 rows=db.scalars(select(GoldMine).where(GoldMine.player_id==player_id).order_by(GoldMine.slot)).all()
 by_slot={row.slot:row for row in rows}
 for slot in range(1,GOLD_MINE_COUNT+1):
  if slot not in by_slot:
   row=GoldMine(player_id=player_id,slot=slot,level=1,last_paid_at=paid_at)
   db.add(row); by_slot[slot]=row
 return [by_slot[slot] for slot in range(1,GOLD_MINE_COUNT+1)]

def collect_gold_mine_production(db:Session,p:Player,at:datetime|None=None)->dict[str,Any]:
 current=at or now()
 mines=ensure_gold_mines(db,p.id,current)
 total=0; mine_results=[]
 for mine in mines:
  paid=mine.last_paid_at
  if paid.tzinfo is None: paid=paid.replace(tzinfo=timezone.utc)
  elapsed_seconds=max(0,int((current-paid).total_seconds()))
  full_days=elapsed_seconds//86400
  daily_rate=gold_mine_daily_rate(mine.level)
  awarded=int(full_days)*daily_rate
  if full_days>0:
   mine.last_paid_at=paid+timedelta(days=int(full_days))
   p.coins+=awarded
  total+=awarded
  mine_results.append({"slot":mine.slot,"level":mine.level,"daily_coins":daily_rate,"days_accrued":int(full_days),"coins_awarded":awarded})
 return {"coins_awarded":total,"mines":mine_results}

def pw_hash(p):
 salt=secrets.token_bytes(16); d=hashlib.pbkdf2_hmac("sha256",p.encode(),salt,310000)
 return f"pbkdf2_sha256:{salt.hex()}:{d.hex()}"
def pw_ok(p,saved):
 try:
  scheme,s,d=saved.split(":"); got=hashlib.pbkdf2_hmac("sha256",p.encode(),bytes.fromhex(s),310000).hex()
  return scheme=="pbkdf2_sha256" and hmac.compare_digest(got,d)
 except Exception: return False
def b64(b): return base64.urlsafe_b64encode(b).rstrip(b"=").decode()
def issue(uid):
 h=b64(b'{"alg":"HS256","typ":"JWT"}'); p=b64(json.dumps({"sub":uid,"exp":int(time.time())+86400},separators=(",",":")).encode())
 body=h+"."+p; return body+"."+b64(hmac.new(SECRET.encode(),body.encode(),hashlib.sha256).digest())
def decode(token):
 try:
  h,p,s=token.split("."); body=h+"."+p
  if not hmac.compare_digest(s,b64(hmac.new(SECRET.encode(),body.encode(),hashlib.sha256).digest())): raise ValueError()
  data=json.loads(base64.urlsafe_b64decode(p+"="*(-len(p)%4)))
  if int(data["exp"])<=int(time.time()): raise ValueError()
  return data["sub"]
 except Exception: raise HTTPException(401,"Invalid or expired token")
def db_dep():
 db=SessionLocal()
 try: yield db
 finally: db.close()
def player_dep(c:HTTPAuthorizationCredentials|None=Depends(auth),db:Session=Depends(db_dep)):
 if not c: raise HTTPException(401,"Bearer token required")
 p=db.get(Player,decode(c.credentials))
 if not p: raise HTTPException(401,"Player not found")
 return p
def inv_dict(db,uid): return {x.code:x.qty for x in db.scalars(select(Inventory).where(Inventory.player_id==uid)).all() if x.qty>0}
def state(db,p):

 sh=p.shield_until
 if sh and sh.tzinfo is None: sh=sh.replace(tzinfo=timezone.utc)
 mines=ensure_gold_mines(db,p.id)
 card_ready_at=(p.last_free_gold_card_claim_at.replace(tzinfo=timezone.utc) if p.last_free_gold_card_claim_at and p.last_free_gold_card_claim_at.tzinfo is None else p.last_free_gold_card_claim_at)
 card_next=card_ready_at+timedelta(hours=24) if card_ready_at else None
 return {"player_id":p.id,"daily_free_gold_card":{"available":card_next is None or card_next<=now(),"next_claim_at":card_next.isoformat() if card_next and card_next>now() else None},"resources":{"coins":p.coins,"crystals":p.crystals,"gold":p.gold,"wood":p.wood,"stone":p.stone,"iron":p.iron,"food":p.food},"inventory":inv_dict(db,p.id),"shield_until":sh.isoformat() if sh and sh>now() else None,"vip":{"points":p.vip_points,"level":p.vip_level},"daily_login":{"last_claim_date":p.last_daily_login_date,"monthly_reward_step":p.monthly_login_step},"workers":{"castle_level":p.castle_level,"free_workers":free_workers_for_castle_level(p.castle_level),"base_workers":base_workers_for_castle_level(p.castle_level),"bonus_workers":max(0,p.bonus_workers),"total_workers":free_workers_for_castle_level(p.castle_level)+max(0,p.bonus_workers),"max_free_workers":MAX_FREE_WORKERS,"purchase_pack_size":WORKER_PACK_SIZE,"time_change_per_worker_percent":2},"legions":legion_state(db,p),"troop_research":troop_research_state(db,p),"commanders":commander_state(db,p),"gold_mines":[{"slot":m.slot,"level":m.level,"daily_coins":gold_mine_daily_rate(m.level),"next_upgrade_crystals":gold_mine_upgrade_crystal_cost(m.level)} for m in mines],"city_layout":p.city_layout or [],"server_time":now().isoformat()}
def lock_player(db,uid):
 p=db.scalar(select(Player).where(Player.id==uid).with_for_update())
 if not p: raise HTTPException(404,"Player not found")
 return p
def prior(db,uid,key):
 if not key or len(key)>80: raise HTTPException(400,"Valid Idempotency-Key header required")
 return db.scalar(select(Operation).where(Operation.player_id==uid,Operation.key==key))

def ensure_operation_match(old,kind,item_code=None):
 if old.kind!=kind:
  raise HTTPException(409,"Idempotency key was already used for a different operation")
 if item_code is not None:
  recorded=old.result.get("item_code",old.result.get("opened"))
  # Legacy shield results did not record the consumed item; preserve same-kind retries.
  if recorded is not None and recorded!=item_code:
   raise HTTPException(409,"Idempotency key was already used for a different item")

def commander_prior(db,uid,key,kind,commander_id):
 old=prior(db,uid,key)
 if old and (old.kind!=kind or old.result.get("commander_id")!=commander_id):
  raise HTTPException(409,"Idempotency key was already used for a different commander operation")
 return old

@app.get("/health")
def health(): return {"status":"ok","server_time":now().isoformat()}

@app.post("/v1/auth/register",status_code=201)
def register(body:Credentials,db:Session=Depends(db_dep)):
 email=body.email.lower().strip()
 if db.scalar(select(Player).where(Player.email==email)): raise HTTPException(409,"Email already registered")
 p=Player(email=email,password_hash=pw_hash(body.password)); db.add(p)
 try:
  db.flush()
  ensure_gold_mines(db,p.id,now())
  db.commit()
 except Exception:
  db.rollback()
  raise HTTPException(409,"Account could not be created")
 return {"access_token":issue(p.id),"token_type":"bearer"}

@app.post("/v1/auth/login")
def login(body:Credentials,db:Session=Depends(db_dep)):
 p=db.scalar(select(Player).where(Player.email==body.email.lower().strip()))
 if not p or not pw_ok(body.password,p.password_hash): raise HTTPException(401,"Invalid email or password")
 return {"access_token":issue(p.id),"token_type":"bearer"}

@app.get("/v1/player/state")
def player_state(p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 payload=state(db,p)
 db.commit()
 return payload

@app.post("/v1/player/daily-login")
def claim_daily_login(p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 # Called when a game session successfully comes online. UTC date and idempotency key
 # are generated by the server, never trusted from the client.
 day_key=now().date().isoformat()
 operation_key=f"daily-login:{day_key}"
 old=prior(db,p.id,operation_key)
 if old: return old.result
 try:
  p=lock_player(db,p.id)
  old=prior(db,p.id,operation_key)
  if old:
   db.rollback()
   return old.result
  if p.last_daily_login_date==day_key:
   return {"ok":True,"already_claimed":True,"vip_points_awarded":0,"vip":{"points":p.vip_points,"level":p.vip_level},"daily_login":{"monthly_reward_step":p.monthly_login_step,"monthly_reward_status":"awaiting_reward_table"}}
  mine_production=collect_gold_mine_production(db,p)
  p.vip_points+=DAILY_LOGIN_VIP_POINTS
  p.last_daily_login_date=day_key
  p.monthly_login_step=(p.monthly_login_step%MONTHLY_LOGIN_TRACK_LENGTH)+1
  result={"ok":True,"already_claimed":False,"vip_points_awarded":DAILY_LOGIN_VIP_POINTS,"vip":{"points":p.vip_points,"level":p.vip_level},"gold_mine_production":mine_production,"daily_login":{"monthly_reward_step":p.monthly_login_step,"monthly_reward_status":"awaiting_reward_table"},"server_date":day_key}
  db.add(Operation(player_id=p.id,key=operation_key,kind="daily_login",result=result))
  db.commit()
  return result
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"Daily login claim conflict; retry")

@app.post("/v1/events/daily-commander-cards/claim")
def claim_daily_commander_cards(key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 # Manual tap reward: one gold card per rolling 24-hour period, measured by server time.
 old=prior(db,p.id,key)
 if old:
  if old.kind!="daily_commander_cards":
   raise HTTPException(409,"Idempotency key was already used for a different operation")
  return old.result
 try:
  p=lock_player(db,p.id)
  old=prior(db,p.id,key)
  if old:
   db.rollback()
   if old.kind!="daily_commander_cards":
    raise HTTPException(409,"Idempotency key was already used for a different operation")
   return old.result
  current=now()
  last=p.last_free_gold_card_claim_at
  if last and last.tzinfo is None: last=last.replace(tzinfo=timezone.utc)
  next_claim=last+timedelta(hours=24) if last else None
  if next_claim and current<next_claim:
   raise HTTPException(429,detail={"message":"Free gold card is not ready yet","next_claim_at":next_claim.isoformat()})
  rewards={"gold_commander_card":1,"silver_commander_card":5}
  for code,amount in rewards.items():
   row=db.scalar(select(Inventory).where(Inventory.player_id==p.id,Inventory.code==code))
   if not row:
    row=Inventory(player_id=p.id,code=code,qty=0)
    db.add(row)
   row.qty+=amount
  p.last_free_gold_card_claim_at=current
  result={"ok":True,"already_claimed":False,"claimed_at":current.isoformat(),"next_claim_at":(current+timedelta(hours=24)).isoformat(),"rewards":rewards,"inventory":inv_dict(db,p.id)}
  db.add(Operation(player_id=p.id,key=key,kind="daily_commander_cards",result=result))
  db.commit()
  return result
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"Daily commander-card event claim conflict; retry")


CITY_BUILDING_KINDS={
 "citadel","lumber","farm","gold_mine","silver_mine","iron_mine","well",
 "barracks","market","gate","tower","storehouse","academy"
}
CITY_LAYOUT_MAX_BUILDINGS=128

def validate_city_layout(buildings:list[dict[str,Any]])->list[dict[str,Any]]:
 if len(buildings)>CITY_LAYOUT_MAX_BUILDINGS:
  raise HTTPException(422,"City layout has too many buildings")
 normalized=[]
 citadels=0
 gold_mines=0
 gold_mine_slots:set[int]=set()
 for index,entry in enumerate(buildings):
  if not isinstance(entry,dict) or not {"kind","level","position"}.issubset(entry) or set(entry)-{"kind","level","position","slot"}:
   raise HTTPException(422,f"Invalid city building entry at index {index}")
  kind=entry.get("kind")
  level=entry.get("level")
  position=entry.get("position")
  slot=entry.get("slot")
  if kind=="gold_mine":
   if slot is not None and (isinstance(slot,bool) or not isinstance(slot,int) or slot<1 or slot>GOLD_MINE_COUNT or slot in gold_mine_slots):
    raise HTTPException(422,f"Invalid or duplicate gold mine slot at index {index}")
   if slot is not None: gold_mine_slots.add(slot)
  elif slot is not None:
   raise HTTPException(422,f"Only gold mines may define a slot at index {index}")
  if not isinstance(kind,str) or kind not in CITY_BUILDING_KINDS:
   raise HTTPException(422,f"Unsupported city building kind at index {index}")
  if isinstance(level,bool) or not isinstance(level,int):
   raise HTTPException(422,f"Invalid building level at index {index}")
  maximum=35 if kind=="citadel" else 16 if kind=="gold_mine" else 18
  if level<1 or level>maximum:
   raise HTTPException(422,f"Building level is outside the allowed range at index {index}")
  if not isinstance(position,list) or len(position)!=3:
   raise HTTPException(422,f"Invalid building position at index {index}")
  coords=[]
  for axis,value in enumerate(position):
   if isinstance(value,bool) or not isinstance(value,(int,float)) or not math.isfinite(float(value)):
    raise HTTPException(422,f"Invalid building coordinate at index {index}")
   bound=5.0 if axis==1 else 60.0
   if float(value)<-bound or float(value)>bound:
    raise HTTPException(422,f"Building coordinate is outside the city bounds at index {index}")
   coords.append(float(value))
  if kind=="citadel": citadels+=1
  if kind=="gold_mine": gold_mines+=1
  normalized_entry={"kind":kind,"level":level,"position":coords}
  if kind=="gold_mine":
   assigned_slot=slot
   if assigned_slot is None:
    if len(gold_mine_slots)>=GOLD_MINE_COUNT:
     raise HTTPException(422,"City layout cannot contain more than five gold mines")
    assigned_slot=next(candidate for candidate in range(1,GOLD_MINE_COUNT+1) if candidate not in gold_mine_slots)
    gold_mine_slots.add(assigned_slot)
   normalized_entry["slot"]=assigned_slot
  normalized.append(normalized_entry)
 if citadels!=1:
  raise HTTPException(422,"City layout must contain exactly one citadel")
 if gold_mines>GOLD_MINE_COUNT:
  raise HTTPException(422,"City layout cannot contain more than five gold mines")
 if gold_mines==GOLD_MINE_COUNT and gold_mine_slots!={1,2,3,4,5}:
  raise HTTPException(422,"Five gold mines must use unique slots 1 through 5")
 return normalized


@app.get("/v1/city/layout")
def get_city_layout(p:Player=Depends(player_dep)):
 return {"buildings":p.city_layout or [],"max_buildings":CITY_LAYOUT_MAX_BUILDINGS}


def city_building_inventory(buildings:list[dict[str,Any]])->Counter:
 return Counter((entry["kind"],entry["level"]) for entry in buildings)

@app.put("/v1/city/layout")
def save_city_layout(body:CityLayoutRequest,p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 # This endpoint persists presentation/layout metadata only. It never accepts resources,
 # building costs, inventory, castle progression, or other authoritative player state.
 normalized=validate_city_layout(body.buildings)
 try:
  locked=lock_player(db,p.id)
  current=locked.city_layout or []
  if not current:
   if any(entry["level"]!=1 for entry in normalized):
    raise HTTPException(422,"A new city layout must start with level-one buildings")
   if sum(1 for entry in normalized if entry["kind"]=="gold_mine")!=GOLD_MINE_COUNT:
    raise HTTPException(422,"A new city must contain exactly five gold mines")
  elif city_building_inventory(current)!=city_building_inventory(normalized):
   raise HTTPException(409,"Building creation, removal, and upgrades require their server-authoritative actions")
  locked.city_layout=normalized
  db.commit()
  return {"ok":True,"buildings":locked.city_layout,"max_buildings":CITY_LAYOUT_MAX_BUILDINGS}
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"City layout could not be saved; retry")

@app.get("/v1/commanders")
def get_commanders(p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 payload={"commanders":commander_state(db,p),"active_commander_slots":None,"active_commander_slots_status":"awaiting_design"}
 db.commit()
 return payload

@app.post("/v1/commanders/{commander_id}/unlock")
def unlock_commander(commander_id:str,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 old=commander_prior(db,p.id,key,"commander_unlock",commander_id)
 if old: return old.result
 try:
  p=lock_player(db,p.id)
  old=commander_prior(db,p.id,key,"commander_unlock",commander_id)
  if old:
   db.rollback()
   return old.result
  rows=ensure_commanders(db,p.id)
  resolved_id=resolve_commander_id(commander_id)
  commander=next((row for row in rows if row.commander_id==resolved_id),None)
  if not commander: raise HTTPException(404,"Commander not found")
  if commander.unlocked: raise HTTPException(409,"Commander is already unlocked")
  if commander.cards<COMMANDER_CARDS_TO_UNLOCK: raise HTTPException(400,"Not enough commander cards")
  commander.cards-=COMMANDER_CARDS_TO_UNLOCK
  commander.unlocked=True
  result={"ok":True,"commander_id":commander.commander_id,"cards_spent":COMMANDER_CARDS_TO_UNLOCK,"commander":{"commander_id":commander.commander_id,"troop_class":commander.troop_class,"rank":commander.rank,"cards":commander.cards,"unlocked":commander.unlocked,"stars":commander.stars,"feather_level":commander.feather_level}}
  db.add(Operation(player_id=p.id,key=key,kind="commander_unlock",result=result)); db.commit()
  return result
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"Commander unlock conflict; retry with same idempotency key")

@app.post("/v1/commanders/{commander_id}/upgrade-star")
def upgrade_commander_star(commander_id:str,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 old=commander_prior(db,p.id,key,"commander_star_upgrade",commander_id)
 if old: return old.result
 try:
  p=lock_player(db,p.id)
  old=commander_prior(db,p.id,key,"commander_star_upgrade",commander_id)
  if old:
   db.rollback()
   return old.result
  rows=ensure_commanders(db,p.id)
  commander=next((row for row in rows if row.commander_id==commander_id),None)
  if not commander: raise HTTPException(404,"Commander not found")
  if not commander.unlocked: raise HTTPException(400,"Commander must be unlocked first")
  if commander.stars>=len(COMMANDER_STAR_CARD_COSTS): raise HTTPException(400,"Commander has reached five stars")
  cost=COMMANDER_STAR_CARD_COSTS[commander.stars]
  if commander.cards<cost: raise HTTPException(400,"Not enough commander cards")
  commander.cards-=cost
  commander.stars+=1
  result={"ok":True,"commander_id":commander.commander_id,"stars":commander.stars,"cards_spent":cost,"cards_remaining":commander.cards}
  db.add(Operation(player_id=p.id,key=key,kind="commander_star_upgrade",result=result)); db.commit()
  return result
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"Commander star upgrade conflict; retry with same idempotency key")

@app.post("/v1/commanders/{commander_id}/upgrade-feather")
def upgrade_commander_feather(commander_id:str,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 old=commander_prior(db,p.id,key,"commander_feather_upgrade",commander_id)
 if old: return old.result
 try:
  p=lock_player(db,p.id)
  old=commander_prior(db,p.id,key,"commander_feather_upgrade",commander_id)
  if old:
   db.rollback()
   return old.result
  rows=ensure_commanders(db,p.id)
  commander=next((row for row in rows if row.commander_id==commander_id),None)
  if not commander: raise HTTPException(404,"Commander not found")
  if not commander.unlocked or commander.stars<5: raise HTTPException(400,"Five stars are required before feather upgrades")
  if commander.feather_level>=1: raise HTTPException(400,"Next feather cost has not been configured")
  if commander.cards<FIRST_FEATHER_CARD_COST: raise HTTPException(400,"Not enough commander cards")
  commander.cards-=FIRST_FEATHER_CARD_COST
  commander.feather_level=1
  result={"ok":True,"commander_id":commander.commander_id,"feather_level":1,"cards_spent":FIRST_FEATHER_CARD_COST,"cards_remaining":commander.cards,"next_feather_cost":"not_configured"}
  db.add(Operation(player_id=p.id,key=key,kind="commander_feather_upgrade",result=result)); db.commit()
  return result
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"Commander feather upgrade conflict; retry with same idempotency key")

@app.get("/v1/market/catalog")
def catalog(): return {"items":ITEMS}

def run_item(body,kind,key,p,db):
 item=ITEMS.get(body.item_code)
 if not item or item["kind"]!=kind: raise HTTPException(400,"Invalid item type")
 old=prior(db,p.id,key)
 if old:
  ensure_operation_match(old,kind,body.item_code)
  return old.result
 try:
  p=lock_player(db,p.id); old=prior(db,p.id,key)
  if old:
   db.rollback()
   ensure_operation_match(old,kind,body.item_code)
   return old.result
  row=db.scalar(select(Inventory).where(Inventory.player_id==p.id,Inventory.code==body.item_code))
  if not row or row.qty<1: raise HTTPException(400,"Item not in inventory")
  row.qty-=1
  if kind=="bundle":
   res=item["resource"]; setattr(p,res,getattr(p,res)+item["amount"])
   result={"ok":True,"opened":body.item_code,"added":{res:item["amount"]},"state":state(db,p)}
  else:
   sh=p.shield_until
   if sh and sh.tzinfo is None: sh=sh.replace(tzinfo=timezone.utc)
   start=sh if sh and sh>now() else now(); p.shield_until=start+timedelta(hours=item["hours"])
   result={"ok":True,"item_code":body.item_code,"shield_until":p.shield_until.isoformat(),"state":state(db,p)}
  db.add(Operation(player_id=p.id,key=key,kind=kind,result=result)); db.commit(); return result
 except HTTPException: db.rollback(); raise
 except Exception: db.rollback(); raise HTTPException(409,"Conflict; retry with same idempotency key")

@app.post("/v1/market/buy")
def buy(body:ItemRequest,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 item=ITEMS.get(body.item_code)
 if not item: raise HTTPException(404,"Unknown item")
 old=prior(db,p.id,key)
 if old:
  ensure_operation_match(old,"buy",body.item_code)
  return old.result
 try:
  p=lock_player(db,p.id); old=prior(db,p.id,key)
  if old:
   db.rollback()
   ensure_operation_match(old,"buy",body.item_code)
   return old.result
  if p.coins<item["price"]: raise HTTPException(400,"Not enough coins")
  p.coins-=item["price"]; row=db.scalar(select(Inventory).where(Inventory.player_id==p.id,Inventory.code==body.item_code))
  if not row: row=Inventory(player_id=p.id,code=body.item_code,qty=0); db.add(row)
  row.qty+=1; result={"ok":True,"item_code":body.item_code,"quantity":row.qty,"state":state(db,p)}
  db.add(Operation(player_id=p.id,key=key,kind="buy",result=result)); db.commit(); return result
 except HTTPException: db.rollback(); raise
 except Exception: db.rollback(); raise HTTPException(409,"Conflict; retry with same idempotency key")

@app.post("/v1/inventory/open")
def open_bundle(body:ItemRequest,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)): return run_item(body,"bundle",key,p,db)

@app.post("/v1/inventory/activate-shield")
def shield(body:ItemRequest,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)): return run_item(body,"shield",key,p,db)


@app.post("/v1/gold-mines/{slot}/upgrade")
def upgrade_gold_mine(slot:int,key:str=Header(alias="Idempotency-Key"),p:Player=Depends(player_dep),db:Session=Depends(db_dep)):
 # Crystal balance can only be increased by a future verified store-purchase flow.
 # The client cannot submit a balance or price; both are read from server data.
 old=prior(db,p.id,key)
 if old:
  if old.kind!="gold_mine_upgrade": raise HTTPException(409,"Idempotency key was already used for another operation")
  return old.result
 try:
  p=lock_player(db,p.id)
  old=prior(db,p.id,key)
  if old:
   db.rollback()
   if old.kind!="gold_mine_upgrade": raise HTTPException(409,"Idempotency key was already used for another operation")
   return old.result
  if slot<1 or slot>GOLD_MINE_COUNT:
   raise HTTPException(404,"Gold mine not found")
  mine=db.scalar(select(GoldMine).where(GoldMine.player_id==p.id,GoldMine.slot==slot))
  if not mine:
   raise HTTPException(404,"Gold mine not found")
  cost=gold_mine_upgrade_crystal_cost(mine.level)
  if cost is None:
   raise HTTPException(400,"Gold mine is already at maximum level")
  if p.crystals<cost:
   raise HTTPException(400,"Not enough crystals")
  # Validate the presentation snapshot before charging or settling production.
  # Empty layouts are allowed for accounts that have not synced their city yet.
  updated_layout=[dict(entry) for entry in (p.city_layout or [])]
  matching_mines=[entry for entry in updated_layout if entry.get("kind")=="gold_mine"]
  target=None
  if updated_layout:
   if len(matching_mines)!=GOLD_MINE_COUNT:
    raise HTTPException(409,"City layout is missing one or more gold mines; sync the city before upgrading")
   # One-time compatibility for the original schema, which had no explicit slot IDs.
   if all("slot" not in entry for entry in matching_mines):
    for legacy_slot,entry in enumerate(matching_mines, start=1):
     entry["slot"]=legacy_slot
   slots=[entry.get("slot") for entry in matching_mines]
   if sorted(slots)!=list(range(1,GOLD_MINE_COUNT+1)):
    raise HTTPException(409,"City gold-mine slots are inconsistent; sync the city before upgrading")
   target=next((entry for entry in matching_mines if entry.get("slot")==slot),None)
   if target is None:
    raise HTTPException(409,"Requested gold mine is missing from the city layout")
  # Settle completed production at the old level before changing its rate.
  production=collect_gold_mine_production(db,p)
  # Keep the fractional production remainder; the next full day pays at the new level.
  p.crystals-=cost
  mine.level+=1
  if target is not None:
   target["level"]=mine.level
   p.city_layout=updated_layout
  result={"ok":True,"slot":mine.slot,"level":mine.level,"crystals_spent":cost,"crystals_remaining":p.crystals,"old_level_production":production["coins_awarded"],"daily_coins":gold_mine_daily_rate(mine.level),"next_upgrade_crystals":gold_mine_upgrade_crystal_cost(mine.level),"state":state(db,p)}
  db.add(Operation(player_id=p.id,key=key,kind="gold_mine_upgrade",result=result))
  db.commit()
  return result
 except HTTPException:
  db.rollback()
  raise
 except Exception:
  db.rollback()
  raise HTTPException(409,"Gold mine upgrade conflict; retry with same idempotency key")
