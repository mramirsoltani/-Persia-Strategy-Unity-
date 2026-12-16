class_name PersiaGameRules
extends RefCounted
## Centralized, data-only rules agreed with the player.
## These values are design configuration, not proof of server-side enforcement.
## Online rewards, inventory mutations, purchases and shard allocation must be validated by the backend.

const MAX_LEGIONS: int = 5
const STARTING_LEGIONS: int = 1
const DAILY_LOGIN_VIP_POINTS: int = 300
const MONTHLY_LOGIN_REWARD_STEPS: int = 30
const MONTHLY_LOGIN_MAX_SILVER_CARDS: int = 10
const MONTHLY_LOGIN_MAX_GOLD_CARDS: int = 1

const MAX_CASTLE_LEVEL: int = 30
const MAX_CITADEL_LEVEL: int = 35
const MAX_STANDARD_BUILDING_LEVEL: int = 18
const MAX_RESOURCE_NODE_LEVEL: int = 10
const CITY_SHARD_TARGET_CAPACITY: int = 2000

## Free workers by castle level. At castle 25+, 40 is the neutral build-time baseline.
const FREE_WORKERS_BY_CASTLE_LEVEL: Dictionary = {
	1: 10, 2: 10, 3: 10, 4: 10,
	5: 12, 6: 14, 7: 16, 8: 18, 9: 20, 10: 22,
	11: 24, 12: 26, 13: 28, 14: 29, 15: 30,
	16: 31, 17: 32, 18: 33, 19: 34, 20: 35,
	21: 36, 22: 37, 23: 38, 24: 39, 25: 40,
	26: 43, 27: 47, 28: 50, 29: 50, 30: 50,
}
const MAX_FREE_WORKERS: int = 50
const WORKER_PACK_SIZE: int = 10
const WORKER_TIME_CHANGE_PER_WORKER: float = 0.02
const MIN_CONSTRUCTION_TIME_SECONDS: int = 1

const LEGION_RESEARCH_UNLOCKS: Array[Dictionary] = [
	{"legion": 2, "castle_level": 5, "research_id": "legion_2"},
	{"legion": 3, "castle_level": 18, "research_id": "legion_3"},
	{"legion": 4, "castle_level": 24, "research_id": "legion_4"},
]
const VIP_LEGION_UNLOCK_LEVEL: int = 8
const VIP_LEGION_NUMBER: int = 5

const GOLD_MINE_BASE_DAILY_COINS: int = 30
const GOLD_MINE_DAILY_INCREASE_PER_LEVEL: int = 35
## Cost for each transition: level 1->2 through level 15->16.
const GOLD_MINE_UPGRADE_CRYSTAL_COSTS: Array[int] = [15, 35, 50, 70, 90, 120, 150, 170, 200, 220, 240, 260, 300, 310, 320]
const GOLD_MINES_IN_CITY: int = 5

const RESOURCE_BUNDLE_STEPS: Array[int] = [1000, 10000, 100000, 500000, 1500000]
const RESOURCE_BUNDLE_MAXIMUMS: Dictionary = {
	"food": 1500000,
	"wood": 1500000,
	"iron": 300000,
	"silver": 100000,
	"stone": 250000,
}
const RESOURCE_BUNDLE_RATIOS: Dictionary = {
	"food": 1.0,
	"wood": 1.0,
	"iron": 0.2,
	"silver": 1.0 / 15.0,
	"stone": 1.0 / 6.0,
}

const SPEEDUP_SECONDS: Array[int] = [300, 1800, 3600, 7200, 28800]
const SHIELD_SECONDS: Array[int] = [14400, 28800, 43200, 86400, 172800]
const COIN_BUNDLE_AMOUNTS: Array[int] = [10, 100, 1000, 2000, 5000]
const ITEM_RARITY_KEYS: Array[String] = ["gray", "green", "blue", "purple", "gold"]

const MARKET_MINIMUM_PRICE_COINS: int = 50
const SILVER_COMMANDER_CARD_PRICE_COINS: int = 350
const GOLDEN_CARD_MARKET_SALE_ALLOWED: bool = false
const PIGEON_MARKET_CURRENCY: String = "coins"
const PIGEON_ONLY_SAME_RARITY_TRANSFER: bool = true

const COMMANDER_CLASSES: Array[String] = ["infantry", "cavalry", "archers", "war_machines"]
const COMMANDER_CROSS_CLASS_BONUS: Dictionary = {
	"infantry": "cavalry",
	"cavalry": "war_machines",
	"war_machines": "archers",
	"archers": "infantry",
}
const TOTAL_S_RANK_COMMANDERS: int = 4
## Active commander slot count is intentionally unset until the player confirms it.
const COMMANDER_CARDS_TO_UNLOCK: int = 10
const COMMANDER_STAR_CARD_COSTS: Array[int] = [20, 30, 40, 50, 60]
const FIRST_FEATHER_CARD_COST: int = 70
const GOLDEN_CARD_PITY_INTERVAL: int = 10
const GOLDEN_CARD_PITY_REWARD_CARDS: int = 10
const DAILY_MISSION_GOLD_CARD_REWARD: int = 1
const MANUAL_GOLD_CARD_CLAIM_INTERVAL_SECONDS: int = 86400

const TROOP_POWER_SHARE: Dictionary = {
	"base_troop_stats": 0.25,
	"active_commanders": 0.50,
	"research": 0.25,
}
const MONSTER_VARIETY_COUNT: int = 30
const CAMP_VARIETY_COUNT: int = 30
const MONSTER_MAX_LEVEL: int = 30
const MONSTER_VISUAL_STAGES: int = 5
const LEVELS_PER_MONSTER_STAGE: int = 6

## Levels 1-30 are grouped into five visual tiers; every six levels unlock a tier.
static func monster_visual_stage(level: int) -> int:
	return clampi(int(floor(float(clampi(level, 1, MONSTER_MAX_LEVEL) - 1) / LEVELS_PER_MONSTER_STAGE)), 0, MONSTER_VISUAL_STAGES - 1)

## Gradual combat growth: level 1 is baseline; each level increases power and health.
static func monster_power(level: int, base_power: float = 100.0) -> int:
	var safe_level: int = clampi(level, 1, MONSTER_MAX_LEVEL)
	return int(round(base_power * pow(1.13, safe_level - 1)))

static func monster_health(level: int, base_health: float = 500.0) -> int:
	var safe_level: int = clampi(level, 1, MONSTER_MAX_LEVEL)
	return int(round(base_health * pow(1.12, safe_level - 1)))

static func camp_defense(level: int, base_defense: float = 120.0) -> int:
	var safe_level: int = clampi(level, 1, MONSTER_MAX_LEVEL)
	return int(round(base_defense * pow(1.125, safe_level - 1)))
const MONTHLY_THRONE_EVENT_DURATION_SECONDS: int = 10800

const BUILDING_VISUAL_ERAS: Array[Dictionary] = [
	{"from": 1, "to": 3, "material": "raw_wood"},
	{"from": 4, "to": 6, "material": "finished_wood"},
	{"from": 7, "to": 8, "material": "adobe"},
	{"from": 9, "to": 11, "material": "rough_stone"},
	{"from": 12, "to": 13, "material": "smooth_stone"},
	{"from": 14, "to": 18, "material": "grand_stone"},
]


const STARTING_TRAINING_CAPACITY: int = 90
const CASTLE_TRAINING_CAPACITY_PER_LEVEL: int = 10
const TENT_TRAINING_CAPACITY_PER_UPGRADE: int = 5
const TENT_TRAINING_QUEUE_REDUCTION_SECONDS: int = 300
const MILITARY_TENT_FIRST_UNLOCK_CASTLE_LEVEL: int = 6
const MAX_MILITARY_TENTS: int = 7
const MAX_TROOP_TRAINING_SECONDS_PER_UNIT: int = 150

## Tent 1 unlocks at castle 6; one additional tent unlocks at each level through 12.
static func unlocked_military_tent_count(castle_level: int) -> int:
	return clampi(castle_level - MILITARY_TENT_FIRST_UNLOCK_CASTLE_LEVEL + 1, 0, MAX_MILITARY_TENTS)

static func is_military_tent_unlocked(castle_level: int, tent_number: int) -> bool:
	return tent_number >= 1 and tent_number <= unlocked_military_tent_count(castle_level)

## Per-unit training time: level 1=5s, level 2=10s, level 3=20s,
## then +10s per level until the 150s cap.
static func troop_training_seconds_per_unit(troop_level: int) -> int:
	var level: int = maxi(1, troop_level)
	if level == 1:
		return 5
	if level == 2:
		return 10
	return mini(MAX_TROOP_TRAINING_SECONDS_PER_UNIT, 20 + (level - 3) * 10)

## Capacity is a queue limit, not a limit on the player's total army.
static func training_queue_capacity(castle_level: int, tent_levels: Array[int]) -> int:
	var capacity: int = STARTING_TRAINING_CAPACITY + maxi(0, castle_level - 1) * CASTLE_TRAINING_CAPACITY_PER_LEVEL
	for tent_level in tent_levels:
		capacity += maxi(0, tent_level - 1) * TENT_TRAINING_CAPACITY_PER_UPGRADE
	return capacity

## Each tent level gained reduces the total queue duration by five minutes.
static func training_queue_duration_seconds(troop_level: int, unit_count: int, tent_levels: Array[int]) -> int:
	var raw_duration: int = troop_training_seconds_per_unit(troop_level) * maxi(0, unit_count)
	var tent_upgrades: int = 0
	for tent_level in tent_levels:
		tent_upgrades += maxi(0, tent_level - 1)
	return maxi(0, raw_duration - tent_upgrades * TENT_TRAINING_QUEUE_REDUCTION_SECONDS)

static func free_workers_for_castle_level(castle_level: int) -> int:
	var level: int = clampi(castle_level, 1, MAX_CASTLE_LEVEL)
	return int(FREE_WORKERS_BY_CASTLE_LEVEL[level])

static func base_workers_for_castle_level(castle_level: int) -> int:
	return mini(40, free_workers_for_castle_level(castle_level))

static func total_workers_for_castle_level(castle_level: int, bonus_workers: int = 0) -> int:
	return free_workers_for_castle_level(castle_level) + maxi(0, bonus_workers)

## Each worker below/above the castle's neutral baseline changes build time by 2%.
static func construction_time_multiplier(castle_level: int, assigned_workers: int) -> float:
	var baseline: int = base_workers_for_castle_level(castle_level)
	var multiplier: float = 1.0 + float(baseline - maxi(0, assigned_workers)) * WORKER_TIME_CHANGE_PER_WORKER
	return maxf(0.01, multiplier)

static func construction_duration_seconds(base_duration_seconds: int, castle_level: int, assigned_workers: int) -> int:
	if base_duration_seconds < 1:
		return 0
	var adjusted: int = ceili(float(base_duration_seconds) * construction_time_multiplier(castle_level, assigned_workers))
	return maxi(MIN_CONSTRUCTION_TIME_SECONDS, adjusted)

## The server must call this with its own authoritative day key and persist the claim.
static func daily_vip_reward_points() -> int:
	return DAILY_LOGIN_VIP_POINTS

## Daily output for one mine. Level 1 = 30; each additional level adds 35.
static func gold_mine_daily_coins(level: int) -> int:
	return GOLD_MINE_BASE_DAILY_COINS + maxi(0, level - 1) * GOLD_MINE_DAILY_INCREASE_PER_LEVEL

## Crystal cost to upgrade a mine from its current level to the next level.
static func gold_mine_upgrade_crystal_cost(current_level: int) -> int:
	if current_level < 1 or current_level > GOLD_MINE_UPGRADE_CRYSTAL_COSTS.size():
		return -1
	return GOLD_MINE_UPGRADE_CRYSTAL_COSTS[current_level - 1]

## Total daily output across the five separate gold mines.
static func all_gold_mines_daily_coins(levels: Array[int]) -> int:
	var total: int = 0
	for level in levels:
		total += gold_mine_daily_coins(level)
	return total

## Research IDs and castle thresholds are sequential; a player cannot skip a prior legion.
static func unlocked_legion_count(castle_level: int, completed_researches: Array[String], vip_level: int) -> int:
	var count: int = STARTING_LEGIONS
	for rule in LEGION_RESEARCH_UNLOCKS:
		if castle_level >= int(rule["castle_level"]) and completed_researches.has(str(rule["research_id"])):
			if count == int(rule["legion"]) - 1:
				count += 1
	if count == 4 and vip_level >= VIP_LEGION_UNLOCK_LEVEL:
		count = VIP_LEGION_NUMBER
	return mini(count, MAX_LEGIONS)

## A monthly track advances once per successful daily login claim, not by elapsed calendar days.
## Persist claimed_step on the server; do not infer it from the date.
static func next_monthly_login_step(claimed_step: int) -> int:
	return posmod(maxi(0, claimed_step), MONTHLY_LOGIN_REWARD_STEPS) + 1

static func commander_star_card_cost(star_number: int) -> int:
	if star_number < 1 or star_number > COMMANDER_STAR_CARD_COSTS.size():
		return -1
	return COMMANDER_STAR_CARD_COSTS[star_number - 1]

## Only the first feather cost has been specified by the player; later costs remain unset.
static func feather_card_cost(feather_number: int) -> int:
	if feather_number == 1:
		return FIRST_FEATHER_CARD_COST
	return -1

## Call with the count of golden-card uses after the current use has been recorded.
static func is_golden_card_pity_draw(use_count_after_draw: int) -> bool:
	return use_count_after_draw > 0 and use_count_after_draw % GOLDEN_CARD_PITY_INTERVAL == 0

static func resource_bundle_amount(resource_id: String, food_or_wood_amount: int) -> int:
	if not RESOURCE_BUNDLE_RATIOS.has(resource_id):
		return 0
	var amount: float = float(food_or_wood_amount) * float(RESOURCE_BUNDLE_RATIOS[resource_id])
	return int(round(amount))

static func is_valid_same_rarity_transfer(sender_rarity: String, receiver_rarity: String) -> bool:
	return sender_rarity == receiver_rarity and ITEM_RARITY_KEYS.has(sender_rarity)
