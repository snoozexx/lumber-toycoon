extends Node

## Manages the 5 Worker roles and 6 Division Managers (no gacha/paywall).
## Managers level up with Cash + free Gems earned from orders & achievements.

var manager_levels: Dictionary = {}


func _ready() -> void:
	reset_managers()


func reset_managers() -> void:
	manager_levels.clear()
	for mid: StringName in EconomyDB.MANAGER_ORDER:
		manager_levels[mid] = 0


func get_manager_level(manager_id: StringName) -> int:
	return int(manager_levels.get(manager_id, 0))


func get_total_worker_levels() -> int:
	var total: int = 0
	for wid: StringName in EconomyDB.WORKER_ORDER:
		total += GameState.get_worker_level(wid)
	return total


func get_operator_bonus() -> float:
	var lvl: int = GameState.get_worker_level(&"operator")
	return 1.0 + 0.15 * float(lvl)


func get_warehouse_handling_bonus() -> float:
	var lvl: int = GameState.get_worker_level(&"warehouse_worker")
	return 1.0 + 0.15 * float(lvl)


func get_machine_manager_bonus(machine_id: StringName) -> float:
	var mgr_key: StringName = machine_id
	if machine_id == &"axe":
		mgr_key = &"forest"
	elif machine_id == &"truck":
		mgr_key = &"logistics"
	var lvl: int = get_manager_level(mgr_key)
	if lvl <= 0:
		return 1.0
	var info: Dictionary = EconomyDB.MANAGERS.get(mgr_key, {})
	var per_lvl: float = float(info.get("speed_bonus_per_level", 0.3))
	return 1.0 + per_lvl * float(lvl)


func has_auto_claim_orders() -> bool:
	return get_manager_level(&"logistics") >= 3


func upgrade_manager(manager_id: StringName) -> bool:
	var info: Dictionary = EconomyDB.MANAGERS.get(manager_id, {})
	if info.is_empty():
		return false
	var current: int = get_manager_level(manager_id)
	var max_lvl: int = int(info.get("max_level", 5))
	if current >= max_lvl:
		return false
	var cash_cost: int = EconomyDB.get_manager_cash_cost(manager_id, current)
	var gem_cost: int = EconomyDB.get_manager_gem_cost(manager_id, current)
	if GameState.cash < cash_cost or GameState.gems < gem_cost:
		return false
	GameState.try_spend(cash_cost)
	GameState.try_spend_gems(gem_cost)
	var next_lvl: int = current + 1
	manager_levels[manager_id] = next_lvl
	EventBus.manager_upgraded.emit(manager_id, next_lvl)
	EventBus.toast_requested.emit(
		"%s Lv.%d aktif!" % [String(info.get("name", manager_id)), next_lvl],
		Color("#a78bfa")
	)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for mid: StringName in EconomyDB.MANAGER_ORDER:
		out[String(mid)] = get_manager_level(mid)
	return out


func from_dict(data: Dictionary) -> void:
	reset_managers()
	for mid: StringName in EconomyDB.MANAGER_ORDER:
		manager_levels[mid] = maxi(0, int(data.get(String(mid), 0)))
