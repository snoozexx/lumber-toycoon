extends Node

## Single source of truth for runtime game state and atomic economy mutations.

const SAVE_VERSION: int = 1
const MAX_ACTIVE_ORDERS: int = 3

var cash: int = 0
var lifetime_earned: int = 0
var reputation: int = 0
var prestige_count: int = 0

var active_wood_tier: StringName = &"pine"
var unlocked_zones: Array[StringName] = [&"pine"]
var active_recipe: StringName = &"crate"

var inventory: Dictionary = {}
var machine_levels: Dictionary = {}
var worker_levels: Dictionary = {}

var boiler_timer: float = 0.0
var boiler_duration: float = 15.0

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
				active_orders[i] = _generate_order(bool(randf() < 0.35))
				changed = true
	if changed:
		EventBus.orders_updated.emit()


func reset_state(keep_prestige: bool) -> void:
	var kept_prestige: int = prestige_count if keep_prestige else 0

	cash = 0
	lifetime_earned = 0
	reputation = 0
	prestige_count = kept_prestige

	active_wood_tier = &"pine"
	unlocked_zones = [&"pine"]
	active_recipe = &"crate"

	inventory.clear()
	for item_id: StringName in EconomyDB.ITEMS.keys():
		inventory[item_id] = 0

	machine_levels.clear()
	for machine_id: StringName in EconomyDB.MACHINE_ORDER:
		machine_levels[machine_id] = 1

	worker_levels.clear()
	for worker_id: StringName in EconomyDB.WORKER_ORDER:
		worker_levels[worker_id] = 1 if worker_id == &"lumberjack" else 0

	hold_for_orders = false

	boiler_timer = 0.0
	boiler_duration = EconomyDB.get_boiler_duration(1)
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
	EventBus.reputation_changed.emit(reputation)
	EventBus.orders_updated.emit()


func get_item_count(item_id: StringName) -> int:
	return int(inventory.get(item_id, 0))


func add_item(item_id: StringName, amount: int = 1) -> void:
	if amount <= 0:
		return
	var next_val: int = get_item_count(item_id) + amount
	inventory[item_id] = next_val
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


func earn_cash(amount: int, world_pos: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0:
		return
	cash += amount
	lifetime_earned += amount
	EventBus.cash_changed.emit(cash)
	EventBus.lifetime_earned_changed.emit(lifetime_earned)
	if world_pos != Vector2.ZERO:
		EventBus.floating_cash_requested.emit(world_pos, "+$%d" % amount, Color("#4ade80"))


func try_spend(amount: int) -> bool:
	if amount < 0 or cash < amount:
		return false
	cash -= amount
	EventBus.cash_changed.emit(cash)
	return true


func add_reputation(amount: int) -> void:
	if amount <= 0:
		return
	reputation += amount
	EventBus.reputation_changed.emit(reputation)


func get_machine_level(machine_id: StringName) -> int:
	return int(machine_levels.get(machine_id, 1))


func get_worker_level(worker_id: StringName) -> int:
	return int(worker_levels.get(worker_id, 0))


func get_global_speed_multiplier() -> float:
	var mult: float = 1.0
	if boiler_timer > 0.0:
		mult += EconomyDB.BOILER_BOOST_BONUS
	var carrier_lvl: int = get_worker_level(&"carrier")
	if carrier_lvl > 0:
		mult += 0.12 * float(carrier_lvl)
	return mult


func get_sell_multiplier(for_contract: bool = false, is_toy_product: bool = false) -> float:
	var mult: float = EconomyDB.get_wood_multiplier(active_wood_tier)
	mult *= (1.0 + float(prestige_count) * EconomyDB.PRESTIGE_BONUS_PER_LEVEL)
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
	var cost: int = EconomyDB.get_machine_upgrade_cost(machine_id, current)
	if not try_spend(cost):
		return false
	var next_lvl: int = current + 1
	machine_levels[machine_id] = next_lvl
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
	EventBus.worker_upgraded.emit(worker_id, next_lvl)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func activate_boiler_boost() -> bool:
	if not consume_items({&"bark": EconomyDB.BOILER_BARK_COST}):
		return false
	boiler_duration = EconomyDB.get_boiler_duration(get_machine_level(&"boiler"))
	boiler_timer = boiler_duration
	EventBus.boiler_boost_changed.emit(true, boiler_timer, boiler_duration)
	EventBus.toast_requested.emit("Steam Overdrive aktif! (+25% kecepatan)", Color("#fb923c"))
	EventBus.play_sfx.emit(&"boost")
	return true


func press_briquette() -> bool:
	if not consume_items({&"bark": EconomyDB.BRIQUETTE_BARK_COST}):
		return false
	add_item(&"briquette", 1)
	EventBus.play_sfx.emit(&"craft")
	return true


func press_mdf() -> bool:
	if not consume_items({&"sawdust": EconomyDB.MDF_SAWDUST_COST}):
		return false
	add_item(&"mdf", 1)
	EventBus.play_sfx.emit(&"craft")
	return true


func update_eco_ratio(ratio: float) -> void:
	eco_ratio = clampf(ratio, 0.0, 1.0)
	var next_cert: bool = eco_ratio >= EconomyDB.ECO_CERTIFIED_THRESHOLD
	if next_cert != eco_certified:
		eco_certified = next_cert
		if eco_certified:
			EventBus.toast_requested.emit("Eco Certified aktif! (+20% harga kontrak)", Color("#4ade80"))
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
		active_orders.append(_generate_order(kind == &"rush", kind))


func get_reserved_count(item_id: StringName) -> int:
	if not hold_for_orders:
		return 0
	# Reserve at most the single lowest-qty matching order so cash keeps flowing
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


func _generate_order(is_rush: bool, kind: StringName = &"standard") -> Dictionary:
	var candidates: Array[StringName] = []
	if kind == &"bulk":
		candidates.append(&"briquette")
		candidates.append(&"mdf")
		candidates.append(&"crate")
	else:
		for pid: StringName in EconomyDB.RECIPE_ORDER:
			if EconomyDB.is_recipe_unlocked(pid, reputation, unlocked_zones):
				candidates.append(pid)
	if candidates.is_empty():
		candidates.append(&"crate")

	var pick: StringName = candidates[randi() % candidates.size()]
	var qty: int = randi_range(3, 6) if kind == &"bulk" else randi_range(2, 4)
	var base_total: int = EconomyDB.get_item_base_price(pick) * qty
	var mult: float = EconomyDB.RUSH_ORDER_BONUS if is_rush else (1.25 if kind == &"bulk" else 1.15)
	var reward_cash: int = maxi(12, int(round(float(base_total) * mult)))
	var recipe: Dictionary = EconomyDB.get_recipe(pick)
	var reward_rep: int = maxi(3, int(recipe.get("rep_reward", 2)) * qty)

	var order: Dictionary = {
		"id": next_order_id,
		"item_id": pick,
		"qty": qty,
		"kind": String(kind),
		"reward_cash": reward_cash,
		"reward_rep": reward_rep,
		"is_rush": is_rush,
		"time_remaining": EconomyDB.RUSH_ORDER_DURATION if is_rush else 0.0
	}
	next_order_id += 1
	return order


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
	earn_cash(reward_cash, world_pos)
	add_reputation(reward_rep)
	EventBus.order_completed.emit(order, reward_cash, reward_rep)
	EventBus.play_sfx.emit(&"coin")

	var kind: StringName = StringName(String(order.get("kind", "rush" if bool(order.get("is_rush", false)) else "standard")))
	active_orders[index] = _generate_order(bool(order.get("is_rush", false)), kind)
	EventBus.orders_updated.emit()
	return true


func to_dict() -> Dictionary:
	var inv_out: Dictionary = {}
	for k in inventory.keys():
		inv_out[String(k)] = int(inventory[k])

	var mach_out: Dictionary = {}
	for k in machine_levels.keys():
		mach_out[String(k)] = int(machine_levels[k])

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
			"reward_cash": int(o.get("reward_cash", 10)),
			"reward_rep": int(o.get("reward_rep", 2)),
			"is_rush": bool(o.get("is_rush", false)),
			"time_remaining": float(o.get("time_remaining", 0.0))
		})

	return {
		"save_version": SAVE_VERSION,
		"cash": cash,
		"lifetime_earned": lifetime_earned,
		"reputation": reputation,
		"prestige_count": prestige_count,
		"active_wood_tier": String(active_wood_tier),
		"unlocked_zones": zones_out,
		"active_recipe": String(active_recipe),
		"inventory": inv_out,
		"machine_levels": mach_out,
		"worker_levels": work_out,
		"boiler_timer": boiler_timer,
		"boiler_duration": boiler_duration,
		"muted": muted,
		"next_order_id": next_order_id,
		"active_orders": orders_out,
		"last_saved_unix": int(Time.get_unix_time_from_system())
	}


func from_dict(data: Dictionary) -> void:
	cash = int(data.get("cash", 0))
	lifetime_earned = int(data.get("lifetime_earned", 0))
	reputation = int(data.get("reputation", 0))
	prestige_count = int(data.get("prestige_count", 0))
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
		machine_levels[machine_id] = maxi(1, int(mach_in.get(String(machine_id), 1)))

	var work_in: Dictionary = data.get("worker_levels", {})
	for worker_id: StringName in EconomyDB.WORKER_ORDER:
		worker_levels[worker_id] = maxi(0, int(work_in.get(String(worker_id), 0)))

	active_orders.clear()
	var orders_in: Array = data.get("active_orders", [])
	for o in orders_in:
		if o is Dictionary:
			active_orders.append({
				"id": int(o.get("id", 0)),
				"item_id": StringName(String(o.get("item_id", "crate"))),
				"qty": int(o.get("qty", 1)),
				"reward_cash": int(o.get("reward_cash", 10)),
				"reward_rep": int(o.get("reward_rep", 2)),
				"is_rush": bool(o.get("is_rush", false)),
				"time_remaining": float(o.get("time_remaining", 0.0))
			})
	_refill_orders()

	EventBus.state_loaded.emit()
	EventBus.cash_changed.emit(cash)
	EventBus.reputation_changed.emit(reputation)
	EventBus.orders_updated.emit()
