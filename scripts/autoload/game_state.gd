extends Node

## Central GameManager / runtime state for Lumber Toycoon.
## Tracks 4 currencies (Cash, Wood inventory, Gems, XP Level), boosts, era,
## stats, and delegates specialized logic to modular manager autoloads.

const SAVE_VERSION: int = 5
const MAX_ACTIVE_ORDERS: int = 3
const STARTER_MACHINES: Array[StringName] = [&"axe", &"truck"]
const STATION_WORKER_MACHINES: Array[StringName] = [
	&"debarker", &"sawmill", &"planer", &"workshop", &"boiler", &"sawdust_press"
]

var cash: int = 0
var lifetime_earned: int = 0
var gems: int = 5
var xp: int = 0
var company_level: int = 1
var reputation: int = 0
var prestige_count: int = 0

var warehouse_level: int = 1
var log_yard_level: int = 1
var profit_bonus_level: int = 1
var current_era: StringName = &"early"
var tutorial_step: int = 0

var active_wood_tier: StringName = &"pine"
var unlocked_zones: Array[StringName] = [&"pine"]
var active_recipe: StringName = &"crate"

var inventory: Dictionary = {}
var machine_levels: Dictionary = {}
var machine_worker_levels: Dictionary = {}
var worker_levels: Dictionary = {}
var stats: Dictionary = {}

var boiler_timer: float = 0.0
var boiler_duration: float = 15.0
var speed_boost_timer: float = 0.0
var speed_boost_cooldown: float = 0.0

var eco_ratio: float = 1.0
var eco_certified: bool = true

var active_weather: StringName = &"clear"
var weather_timer: float = 0.0

var active_orders: Array[Dictionary] = []
var next_order_id: int = 1

var muted: bool = false
var hold_for_orders: bool = false
var last_saved_unix: int = 0


func _ready() -> void:
	reset_state(false)


func _process(delta: float) -> void:
	if boiler_timer > 0.0:
		boiler_timer = maxf(0.0, boiler_timer - delta)
		EventBus.boiler_boost_changed.emit(boiler_timer > 0.0, boiler_timer, boiler_duration)

	if speed_boost_timer > 0.0:
		speed_boost_timer = maxf(0.0, speed_boost_timer - delta)
		EventBus.speed_boost_changed.emit(speed_boost_timer > 0.0, speed_boost_timer, speed_boost_cooldown)
	elif speed_boost_cooldown > 0.0:
		speed_boost_cooldown = maxf(0.0, speed_boost_cooldown - delta)
		EventBus.speed_boost_changed.emit(false, 0.0, speed_boost_cooldown)

	if active_weather != &"clear" and weather_timer > 0.0:
		weather_timer = maxf(0.0, weather_timer - delta)
		if weather_timer <= 0.0:
			active_weather = &"clear"
		EventBus.weather_changed.emit(active_weather, weather_timer)

	# Tick rush order timers
	var changed: bool = false
	for i in range(active_orders.size()):
		var order: Dictionary = active_orders[i]
		if bool(order.get("is_rush", false)):
			var rem: float = maxf(0.0, float(order.get("time_remaining", 0.0)) - delta)
			order["time_remaining"] = rem
			if rem <= 0.0:
				active_orders[i] = OrderManager.generate_order(true, &"rush")
				changed = true
	if changed:
		EventBus.orders_updated.emit()


func reset_state(keep_prestige: bool) -> void:
	var kept_prestige: int = prestige_count if keep_prestige else 0

	cash = 0
	lifetime_earned = 0
	gems = 5 if not keep_prestige else gems
	xp = 0 if not keep_prestige else xp
	company_level = 1 if not keep_prestige else company_level
	reputation = 0
	prestige_count = kept_prestige

	warehouse_level = 1
	log_yard_level = 1
	profit_bonus_level = 1
	current_era = &"early"
	if not keep_prestige:
		tutorial_step = 0

	active_wood_tier = &"pine"
	unlocked_zones = [&"pine"]
	active_recipe = &"crate"

	inventory.clear()
	for item_id: StringName in EconomyDB.ITEMS.keys():
		inventory[item_id] = 0

	machine_levels.clear()
	for machine_id: StringName in EconomyDB.MACHINE_ORDER:
		machine_levels[machine_id] = 1 if STARTER_MACHINES.has(machine_id) else 0

	machine_worker_levels.clear()
	for machine_id: StringName in STATION_WORKER_MACHINES:
		machine_worker_levels[machine_id] = 0

	worker_levels.clear()
	for worker_id: StringName in EconomyDB.WORKER_ORDER:
		worker_levels[worker_id] = 1 if (worker_id == &"lumberjack" or worker_id == &"carrier") else 0

	if not keep_prestige:
		stats = {
			"logs_chopped": 0,
			"items_crafted": 0,
			"orders_completed": 0,
			"byproducts_pressed": 0
		}
		WorkerManager.reset_managers()
		AchievementManager.reset()

	hold_for_orders = false
	boiler_timer = 0.0
	boiler_duration = EconomyDB.get_boiler_duration(1)
	speed_boost_timer = 0.0
	speed_boost_cooldown = 0.0
	eco_ratio = 1.0
	eco_certified = true
	active_weather = &"clear"
	weather_timer = 0.0
	next_order_id = 1
	last_saved_unix = int(Time.get_unix_time_from_system())

	active_orders.clear()
	_refill_orders()

	EventBus.state_loaded.emit()
	EventBus.cash_changed.emit(cash)
	EventBus.gems_changed.emit(gems)
	EventBus.xp_changed.emit(xp, EconomyDB.xp_for_level(company_level), company_level)
	EventBus.reputation_changed.emit(reputation)
	EventBus.orders_updated.emit()


func get_item_count(item_id: StringName) -> int:
	return int(inventory.get(item_id, 0))


func add_item(item_id: StringName, amount: int = 1) -> void:
	if amount <= 0:
		return
	var next_val: int = get_item_count(item_id) + amount
	inventory[item_id] = next_val
	if item_id == &"raw_log":
		record_stat(&"logs_chopped", amount)
	elif EconomyDB.RECIPES.has(item_id):
		record_stat(&"items_crafted", amount)
	EventBus.inventory_changed.emit(item_id, next_val)


func has_items(requirements: Dictionary) -> bool:
	for req_key in requirements.keys():
		var item_id: StringName = StringName(String(req_key))
		var needed: int = int(requirements[req_key])
		if get_item_count(item_id) < needed:
			return false
	return true


func consume_items(requirements: Dictionary) -> bool:
	if not has_items(requirements):
		return false
	for req_key in requirements.keys():
		var item_id: StringName = StringName(String(req_key))
		var needed: int = int(requirements[req_key])
		var next_val: int = maxi(0, get_item_count(item_id) - needed)
		inventory[item_id] = next_val
		EventBus.inventory_changed.emit(item_id, next_val)
	return true


func record_stat(stat_key: StringName, delta_val: int = 1) -> void:
	var k: String = String(stat_key)
	stats[k] = int(stats.get(k, 0)) + delta_val


func get_stat(stat_key: StringName) -> int:
	return int(stats.get(String(stat_key), 0))


func earn_cash(amount: int, world_pos: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0:
		return
	cash += amount
	lifetime_earned += amount
	EventBus.cash_changed.emit(cash)
	EventBus.lifetime_earned_changed.emit(lifetime_earned)
	_check_era_progression()
	if world_pos != Vector2.ZERO:
		EventBus.floating_cash_requested.emit(world_pos, "+$%d" % amount, Color("#4ade80"))


func try_spend(amount: int) -> bool:
	if amount < 0 or cash < amount:
		return false
	cash -= amount
	EventBus.cash_changed.emit(cash)
	return true


func add_gems(amount: int) -> void:
	if amount <= 0:
		return
	gems += amount
	EventBus.gems_changed.emit(gems)


func try_spend_gems(amount: int) -> bool:
	if amount < 0 or gems < amount:
		return false
	gems -= amount
	EventBus.gems_changed.emit(gems)
	return true


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	var needed: int = EconomyDB.xp_for_level(company_level)
	while xp >= needed:
		xp -= needed
		company_level += 1
		var bonus_cash: int = 60 * company_level
		var bonus_gems: int = 2 + int(floor(float(company_level) * 0.5))
		earn_cash(bonus_cash)
		add_gems(bonus_gems)
		EventBus.level_up.emit(company_level, bonus_cash, bonus_gems)
		EventBus.toast_requested.emit(
			"Level Up! Lv.%d (+$%d & +%d Gem)" % [company_level, bonus_cash, bonus_gems],
			Color("#38bdf8")
		)
		EventBus.play_sfx.emit(&"upgrade")
		needed = EconomyDB.xp_for_level(company_level)
	EventBus.xp_changed.emit(xp, needed, company_level)


func add_reputation(amount: int) -> void:
	if amount <= 0:
		return
	reputation += amount
	EventBus.reputation_changed.emit(reputation)
	_check_era_progression()


func _check_era_progression() -> void:
	var best_era: StringName = &"early"
	for era_id: StringName in EconomyDB.ERA_ORDER:
		var info: Dictionary = EconomyDB.ERAS[era_id]
		if lifetime_earned >= int(info.get("min_lifetime", 0)) and reputation >= int(info.get("min_rep", 0)):
			best_era = era_id
	if best_era != current_era:
		current_era = best_era
		var info: Dictionary = EconomyDB.ERAS[best_era]
		var rc: int = int(info.get("reward_cash", 0))
		var rg: int = int(info.get("reward_gems", 0))
		if rc > 0:
			cash += rc
			EventBus.cash_changed.emit(cash)
		if rg > 0:
			add_gems(rg)
		EventBus.era_changed.emit(best_era)
		EventBus.toast_requested.emit(
			"Era Baru: %s! (+$%d & +%d Gem)" % [String(info.get("name", best_era)), rc, rg],
			Color("#facc15")
		)


func get_machine_level(machine_id: StringName) -> int:
	return int(machine_levels.get(machine_id, 1 if STARTER_MACHINES.has(machine_id) else 0))


func is_machine_built(machine_id: StringName) -> bool:
	return get_machine_level(machine_id) >= 1


func is_machine_unlockable(machine_id: StringName) -> bool:
	var req: StringName = EconomyDB.get_machine_requirement(machine_id)
	if req == &"":
		return true
	return is_machine_built(req)


func get_machine_worker_level(machine_id: StringName) -> int:
	return int(machine_worker_levels.get(machine_id, 0))


func has_machine_worker(machine_id: StringName) -> bool:
	return get_machine_worker_level(machine_id) >= 1


func upgrade_machine_worker(machine_id: StringName) -> bool:
	if not STATION_WORKER_MACHINES.has(machine_id):
		return false
	if not is_machine_built(machine_id):
		EventBus.toast_requested.emit("Bangun mesin terlebih dahulu!", Color("#fbbf24"))
		return false
	var current: int = get_machine_worker_level(machine_id)
	if current >= 5:
		return false
	var cost: int = EconomyDB.get_machine_worker_cost(machine_id, current)
	if not try_spend(cost):
		return false
	var next_lvl: int = current + 1
	machine_worker_levels[machine_id] = next_lvl
	add_xp(12 + next_lvl * 3)
	var m_name: String = String(EconomyDB.MACHINES.get(machine_id, {}).get("name", machine_id))
	EventBus.machine_worker_upgraded.emit(machine_id, next_lvl)
	EventBus.toast_requested.emit(
		("Pekerja %s direkrut!" % m_name) if current == 0 else ("Pekerja %s naik ke Lv.%d!" % [m_name, next_lvl]),
		Color("#4ade80")
	)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func get_worker_level(worker_id: StringName) -> int:
	return int(worker_levels.get(worker_id, 0))


func get_global_speed_multiplier() -> float:
	var mult: float = 1.0
	if boiler_timer > 0.0:
		mult += EconomyDB.BOILER_BOOST_BONUS
	var carrier_lvl: int = get_worker_level(&"carrier")
	if carrier_lvl > 0:
		mult += 0.12 * float(carrier_lvl)
	var op_lvl: int = get_worker_level(&"operator")
	if op_lvl > 0:
		mult *= WorkerManager.get_operator_bonus()
	if speed_boost_timer > 0.0:
		mult *= EconomyDB.SPEED_BOOST_MULTIPLIER
	return mult


func get_sell_multiplier(for_contract: bool = false, is_toy_product: bool = false) -> float:
	var mult: float = EconomyDB.get_wood_multiplier(active_wood_tier)
	mult *= (1.0 + float(prestige_count) * EconomyDB.PRESTIGE_BONUS_PER_LEVEL)
	mult *= (1.0 + float(max(0, profit_bonus_level - 1)) * EconomyDB.PROFIT_BONUS_PER_LEVEL)
	if for_contract and eco_certified:
		mult *= (1.0 + EconomyDB.ECO_CERTIFIED_BONUS)
	if is_toy_product and active_weather == &"toy_fever":
		var ev: Dictionary = EconomyDB.WEATHER_EVENTS.get(&"toy_fever", {})
		mult *= float(ev.get("toy_price_mult", 1.5))
	return mult


func get_item_sell_price(item_id: StringName, for_contract: bool = false) -> int:
	var base: int = EconomyDB.get_item_base_price(item_id)
	var is_toy: bool = item_id == &"toy_truck" or item_id == &"toy_train"
	return maxi(1, int(round(float(base) * get_sell_multiplier(for_contract, is_toy))))


func sell_item(item_id: StringName, amount: int = 1, world_pos: Vector2 = Vector2.ZERO) -> int:
	if amount <= 0 or not consume_items({item_id: amount}):
		return 0
	var earned: int = get_item_sell_price(item_id, false) * amount
	earn_cash(earned, world_pos)
	add_xp(maxi(1, amount * 2))
	EventBus.play_sfx.emit(&"coin")
	return earned


func set_active_recipe(product_id: StringName) -> bool:
	if not EconomyDB.is_recipe_unlocked(product_id, reputation, unlocked_zones):
		return false
	if active_recipe == product_id:
		return true
	active_recipe = product_id
	EventBus.active_recipe_changed.emit(active_recipe)
	return true


func upgrade_machine(machine_id: StringName) -> bool:
	var info: Dictionary = EconomyDB.MACHINES.get(machine_id, {})
	if info.is_empty():
		return false
	var current: int = get_machine_level(machine_id)
	var max_lvl: int = int(info.get("max_level", 10))
	if current >= max_lvl:
		return false
	if current <= 0 and not is_machine_unlockable(machine_id):
		var req: StringName = EconomyDB.get_machine_requirement(machine_id)
		var req_name: String = String(EconomyDB.MACHINES.get(req, {}).get("name", req))
		EventBus.toast_requested.emit("Bangun %s terlebih dahulu!" % req_name, Color("#fbbf24"))
		return false
	var cost: int = EconomyDB.get_machine_upgrade_cost(machine_id, current)
	if not try_spend(cost):
		return false
	var next_lvl: int = current + 1
	machine_levels[machine_id] = next_lvl
	if current <= 0:
		add_xp(20)
		EventBus.toast_requested.emit("%s berhasil dibangun!" % String(info.get("name", machine_id)), Color("#4ade80"))
	else:
		add_xp(10 + next_lvl * 2)
	EventBus.machine_upgraded.emit(machine_id, next_lvl)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func upgrade_worker(worker_id: StringName) -> bool:
	var info: Dictionary = EconomyDB.WORKERS.get(worker_id, {})
	if info.is_empty():
		return false
	var current: int = get_worker_level(worker_id)
	var max_lvl: int = int(info.get("max_level", 8))
	if current >= max_lvl:
		return false
	var cost: int = EconomyDB.get_worker_hire_cost(worker_id, current)
	if not try_spend(cost):
		return false
	var next_lvl: int = current + 1
	worker_levels[worker_id] = next_lvl
	add_xp(15 + next_lvl * 3)
	EventBus.worker_upgraded.emit(worker_id, next_lvl)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func upgrade_profit_bonus() -> bool:
	var cost: int = EconomyDB.get_profit_bonus_cost(profit_bonus_level)
	if not try_spend(cost):
		return false
	profit_bonus_level += 1
	add_xp(18)
	EventBus.toast_requested.emit(
		"Profit Bonus naik ke +%d%%!" % int((profit_bonus_level - 1) * EconomyDB.PROFIT_BONUS_PER_LEVEL * 100.0),
		Color("#facc15")
	)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func get_log_yard_capacity() -> int:
	return EconomyDB.get_log_yard_capacity(log_yard_level)


func upgrade_log_yard() -> bool:
	var max_lvl: int = EconomyDB.LOG_YARD_CAPS.size()
	if log_yard_level >= max_lvl:
		return false
	var cost: int = EconomyDB.get_log_yard_upgrade_cost(log_yard_level)
	if not try_spend(cost):
		return false
	log_yard_level += 1
	var new_cap: int = get_log_yard_capacity()
	add_xp(15)
	EventBus.log_yard_upgraded.emit(log_yard_level, new_cap)
	EventBus.toast_requested.emit("Batas Tumpukan Jalan naik ke %d kayu!" % new_cap, Color("#4ade80"))
	EventBus.play_sfx.emit(&"upgrade")
	return true


func activate_speed_boost() -> bool:
	if speed_boost_timer > 0.0 or speed_boost_cooldown > 0.0:
		return false
	speed_boost_timer = EconomyDB.SPEED_BOOST_DURATION
	speed_boost_cooldown = EconomyDB.SPEED_BOOST_COOLDOWN
	EventBus.speed_boost_changed.emit(true, speed_boost_timer, speed_boost_cooldown)
	EventBus.toast_requested.emit("Speed Boost 2× aktif selama 30 detik!", Color("#38bdf8"))
	EventBus.play_sfx.emit(&"boost")
	return true


func activate_boiler_boost() -> bool:
	if not is_machine_built(&"boiler"):
		EventBus.toast_requested.emit("Bangun Steam Boiler terlebih dahulu!", Color("#fbbf24"))
		return false
	if not consume_items({&"bark": EconomyDB.BOILER_BARK_COST}):
		return false
	boiler_duration = EconomyDB.get_boiler_duration(get_machine_level(&"boiler"))
	boiler_timer = boiler_duration
	EventBus.boiler_boost_changed.emit(true, boiler_timer, boiler_duration)
	EventBus.toast_requested.emit("Steam Overdrive aktif! (+25%% kecepatan)", Color("#fb923c"))
	EventBus.play_sfx.emit(&"boost")
	return true


func press_briquette() -> bool:
	if not consume_items({&"bark": EconomyDB.BRIQUETTE_BARK_COST}):
		return false
	add_item(&"briquette", 1)
	record_stat(&"byproducts_pressed", 1)
	EventBus.play_sfx.emit(&"craft")
	return true


func press_mdf() -> bool:
	if not is_machine_built(&"sawdust_press"):
		EventBus.toast_requested.emit("Bangun Press MDF terlebih dahulu!", Color("#fbbf24"))
		return false
	if not consume_items({&"sawdust": EconomyDB.MDF_SAWDUST_COST}):
		return false
	add_item(&"mdf", 1)
	record_stat(&"byproducts_pressed", 1)
	EventBus.play_sfx.emit(&"craft")
	return true


func update_eco_ratio(ratio: float) -> void:
	eco_ratio = clampf(ratio, 0.0, 1.0)
	var next_cert: bool = eco_ratio >= EconomyDB.ECO_CERTIFIED_THRESHOLD
	if next_cert != eco_certified:
		eco_certified = next_cert
		if eco_certified:
			EventBus.toast_requested.emit("Eco Certified aktif! (+20%% harga kontrak)", Color("#4ade80"))
	EventBus.eco_status_changed.emit(eco_ratio, eco_certified)


func unlock_wood_zone(tier_id: StringName) -> bool:
	if unlocked_zones.has(tier_id):
		active_wood_tier = tier_id
		EventBus.active_wood_tier_changed.emit(tier_id)
		return true
	var info: Dictionary = EconomyDB.WOOD_TIERS.get(tier_id, {})
	if info.is_empty():
		return false
	if reputation < int(info.get("min_rep", 0)):
		return false
	var cost: int = int(info.get("unlock_cost", 999999))
	if not try_spend(cost):
		return false
	unlocked_zones.append(tier_id)
	active_wood_tier = tier_id
	add_xp(40)
	EventBus.zone_unlocked.emit(tier_id)
	EventBus.active_wood_tier_changed.emit(tier_id)
	EventBus.toast_requested.emit("Zona %s terbuka!" % String(info.get("name", tier_id)), Color("#60a5fa"))
	EventBus.play_sfx.emit(&"upgrade")
	return true


func set_weather(event_id: StringName) -> void:
	var info: Dictionary = EconomyDB.WEATHER_EVENTS.get(event_id, EconomyDB.WEATHER_EVENTS[&"clear"])
	active_weather = event_id
	weather_timer = float(info.get("duration", 0.0))
	EventBus.weather_changed.emit(active_weather, weather_timer)
	if event_id != &"clear":
		EventBus.toast_requested.emit("Event: %s" % String(info.get("name", event_id)), Color("#38bdf8"))


func can_prestige() -> bool:
	return lifetime_earned >= EconomyDB.PRESTIGE_MIN_LIFETIME and reputation >= EconomyDB.PRESTIGE_MIN_REP


func do_prestige() -> bool:
	if not can_prestige():
		return false
	prestige_count += 1
	add_gems(10)
	reset_state(true)
	EventBus.prestige_completed.emit(prestige_count)
	EventBus.toast_requested.emit(
		"Ekspansi Cabang #%d! (+%d%% nilai jual permanen)" % [prestige_count, int(prestige_count * EconomyDB.PRESTIGE_BONUS_PER_LEVEL * 100.0)],
		Color("#facc15")
	)
	return true


func _refill_orders() -> void:
	while active_orders.size() < MAX_ACTIVE_ORDERS:
		var slot: int = active_orders.size()
		var kind: StringName = &"standard"
		if slot == 1:
			kind = &"rush"
		elif slot == 2:
			kind = &"bulk"
		active_orders.append(OrderManager.generate_order(kind == &"rush", kind))


func get_reserved_count(item_id: StringName) -> int:
	if not hold_for_orders:
		return 0
	for order: Dictionary in active_orders:
		if StringName(String(order.get("item_id", ""))) == item_id:
			return int(order.get("qty", 0))
	return 0


func count_claimable_orders() -> int:
	var ready_count: int = 0
	for order: Dictionary in active_orders:
		var item_id: StringName = StringName(String(order.get("item_id", "")))
		var qty: int = int(order.get("qty", 1))
		if get_item_count(item_id) >= qty:
			ready_count += 1
	return ready_count


func complete_order(index: int, world_pos: Vector2 = Vector2.ZERO) -> bool:
	if index < 0 or index >= active_orders.size():
		return false
	var order: Dictionary = active_orders[index]
	var item_id: StringName = StringName(String(order.get("item_id", "crate")))
	var qty: int = int(order.get("qty", 1))
	if not consume_items({item_id: qty}):
		return false

	var is_toy: bool = item_id == &"toy_truck" or item_id == &"toy_train"
	var reward_cash: int = int(round(float(order.get("reward_cash", 10)) * get_sell_multiplier(true, is_toy)))
	var reward_rep: int = int(order.get("reward_rep", 2))
	var reward_xp: int = int(order.get("reward_xp", qty * 8))
	var reward_gems: int = int(order.get("reward_gems", 0))

	earn_cash(reward_cash, world_pos)
	add_reputation(reward_rep)
	add_xp(reward_xp)
	if reward_gems > 0:
		add_gems(reward_gems)
	record_stat(&"orders_completed", 1)
	EventBus.order_completed.emit(order, reward_cash, reward_rep)
	EventBus.play_sfx.emit(&"coin")

	var kind: StringName = StringName(String(order.get("kind", "rush" if bool(order.get("is_rush", false)) else "standard")))
	active_orders[index] = OrderManager.generate_order(bool(order.get("is_rush", false)), kind)
	EventBus.orders_updated.emit()
	return true


func to_dict() -> Dictionary:
	var inv_out: Dictionary = {}
	for k in inventory.keys():
		inv_out[String(k)] = int(inventory[k])

	var mach_out: Dictionary = {}
	for k in machine_levels.keys():
		mach_out[String(k)] = int(machine_levels[k])

	var mwork_out: Dictionary = {}
	for k in machine_worker_levels.keys():
		mwork_out[String(k)] = int(machine_worker_levels[k])

	var work_out: Dictionary = {}
	for k in worker_levels.keys():
		work_out[String(k)] = int(worker_levels[k])

	var zones_out: Array[String] = []
	for z: StringName in unlocked_zones:
		zones_out.append(String(z))

	var orders_out: Array[Dictionary] = []
	for o: Dictionary in active_orders:
		orders_out.append({
			"id": int(o.get("id", 0)),
			"item_id": String(o.get("item_id", "crate")),
			"qty": int(o.get("qty", 1)),
			"kind": String(o.get("kind", "standard")),
			"reward_cash": int(o.get("reward_cash", 10)),
			"reward_rep": int(o.get("reward_rep", 2)),
			"reward_xp": int(o.get("reward_xp", 12)),
			"reward_gems": int(o.get("reward_gems", 0)),
			"is_rush": bool(o.get("is_rush", false)),
			"time_remaining": float(o.get("time_remaining", 0.0))
		})

	return {
		"save_version": SAVE_VERSION,
		"cash": cash,
		"lifetime_earned": lifetime_earned,
		"gems": gems,
		"xp": xp,
		"company_level": company_level,
		"reputation": reputation,
		"prestige_count": prestige_count,
		"warehouse_level": warehouse_level,
		"log_yard_level": log_yard_level,
		"profit_bonus_level": profit_bonus_level,
		"current_era": String(current_era),
		"tutorial_step": tutorial_step,
		"hold_for_orders": hold_for_orders,
		"active_wood_tier": String(active_wood_tier),
		"unlocked_zones": zones_out,
		"active_recipe": String(active_recipe),
		"inventory": inv_out,
		"machine_levels": mach_out,
		"machine_worker_levels": mwork_out,
		"worker_levels": work_out,
		"stats": stats.duplicate(),
		"managers": WorkerManager.to_dict(),
		"achievements": AchievementManager.to_dict(),
		"boiler_timer": boiler_timer,
		"boiler_duration": boiler_duration,
		"muted": muted,
		"next_order_id": next_order_id,
		"active_orders": orders_out,
		"last_saved_unix": int(Time.get_unix_time_from_system())
	}


func from_dict(data: Dictionary) -> void:
	# Backward-compatible migration from save_version 1 -> 2
	cash = int(data.get("cash", 0))
	lifetime_earned = int(data.get("lifetime_earned", 0))
	gems = int(data.get("gems", 5))
	xp = int(data.get("xp", 0))
	company_level = maxi(1, int(data.get("company_level", 1)))
	reputation = int(data.get("reputation", 0))
	prestige_count = int(data.get("prestige_count", 0))
	warehouse_level = maxi(1, int(data.get("warehouse_level", 1)))
	log_yard_level = clampi(int(data.get("log_yard_level", 1)), 1, EconomyDB.LOG_YARD_CAPS.size())
	profit_bonus_level = maxi(1, int(data.get("profit_bonus_level", 1)))
	current_era = StringName(String(data.get("current_era", "early")))
	tutorial_step = int(data.get("tutorial_step", 0))
	hold_for_orders = bool(data.get("hold_for_orders", false))
	active_wood_tier = StringName(String(data.get("active_wood_tier", "pine")))
	active_recipe = StringName(String(data.get("active_recipe", "crate")))
	boiler_timer = float(data.get("boiler_timer", 0.0))
	boiler_duration = float(data.get("boiler_duration", EconomyDB.get_boiler_duration(1)))
	muted = bool(data.get("muted", false))
	next_order_id = int(data.get("next_order_id", 1))
	last_saved_unix = int(data.get("last_saved_unix", int(Time.get_unix_time_from_system())))

	unlocked_zones.clear()
	var zones_in: Array = data.get("unlocked_zones", ["pine"])
	for z in zones_in:
		var zname: StringName = StringName(String(z))
		if EconomyDB.WOOD_TIERS.has(zname) and not unlocked_zones.has(zname):
			unlocked_zones.append(zname)
	if unlocked_zones.is_empty():
		unlocked_zones.append(&"pine")

	var inv_in: Dictionary = data.get("inventory", {})
	for item_id: StringName in EconomyDB.ITEMS.keys():
		inventory[item_id] = int(inv_in.get(String(item_id), 0))

	var mach_in: Dictionary = data.get("machine_levels", {})
	for machine_id: StringName in EconomyDB.MACHINE_ORDER:
		var default_lvl: int = 1 if STARTER_MACHINES.has(machine_id) else 0
		machine_levels[machine_id] = maxi(default_lvl, int(mach_in.get(String(machine_id), default_lvl)))

	var mwork_in: Dictionary = data.get("machine_worker_levels", {})
	for machine_id: StringName in STATION_WORKER_MACHINES:
		machine_worker_levels[machine_id] = maxi(0, int(mwork_in.get(String(machine_id), 0)))

	var work_in: Dictionary = data.get("worker_levels", {})
	for worker_id: StringName in EconomyDB.WORKER_ORDER:
		var default_lvl: int = 1 if (worker_id == &"lumberjack" or worker_id == &"carrier") else 0
		worker_levels[worker_id] = maxi(default_lvl, int(work_in.get(String(worker_id), default_lvl)))

	var stats_in: Dictionary = data.get("stats", {})
	stats = {
		"logs_chopped": int(stats_in.get("logs_chopped", 0)),
		"items_crafted": int(stats_in.get("items_crafted", 0)),
		"orders_completed": int(stats_in.get("orders_completed", 0)),
		"byproducts_pressed": int(stats_in.get("byproducts_pressed", 0))
	}

	var mgr_in: Dictionary = data.get("managers", {})
	WorkerManager.from_dict(mgr_in)

	var ach_in: Dictionary = data.get("achievements", {})
	AchievementManager.from_dict(ach_in)

	active_orders.clear()
	var orders_in: Array = data.get("active_orders", [])
	for o in orders_in:
		if o is Dictionary:
			active_orders.append({
				"id": int(o.get("id", 0)),
				"item_id": StringName(String(o.get("item_id", "crate"))),
				"qty": int(o.get("qty", 1)),
				"kind": String(o.get("kind", "rush" if bool(o.get("is_rush", false)) else "standard")),
				"reward_cash": int(o.get("reward_cash", 10)),
				"reward_rep": int(o.get("reward_rep", 2)),
				"reward_xp": int(o.get("reward_xp", 12)),
				"reward_gems": int(o.get("reward_gems", 0)),
				"is_rush": bool(o.get("is_rush", false)),
				"time_remaining": float(o.get("time_remaining", 0.0))
			})
	_refill_orders()

	EventBus.state_loaded.emit()
	EventBus.cash_changed.emit(cash)
	EventBus.gems_changed.emit(gems)
	EventBus.xp_changed.emit(xp, EconomyDB.xp_for_level(company_level), company_level)
	EventBus.reputation_changed.emit(reputation)
	EventBus.orders_updated.emit()
