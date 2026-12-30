extends Node

## Decoupled production metrics, warehouse capacity tracker, and bottleneck status hub.
## Keeps simulation state independent from 3D visuals and animations (PRD Hal. 5 & 10).

const STATUS_OK: StringName = &"ok"
const STATUS_WAIT_INPUT: StringName = &"wait_input"
const STATUS_WAIT_WORKER: StringName = &"wait_worker"
const STATUS_WAREHOUSE_FULL: StringName = &"warehouse_full"
const STATUS_NOT_BUILT: StringName = &"not_built"

var machine_status: Dictionary = {}
var machine_progress: Dictionary = {}
var _last_used: int = -1
var _last_cap: int = -1


func _ready() -> void:
	_sync_machine_statuses()
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _notify_warehouse())
	EventBus.state_loaded.connect(func() -> void:
		_sync_machine_statuses()
		_notify_warehouse(true)
	)


func _sync_machine_statuses() -> void:
	for mid: StringName in EconomyDB.MACHINE_ORDER:
		if not GameState.is_machine_built(mid):
			machine_status[mid] = STATUS_NOT_BUILT
			machine_progress[mid] = 0.0
		elif not machine_status.has(mid) or machine_status[mid] == STATUS_NOT_BUILT:
			machine_status[mid] = STATUS_OK
			machine_progress[mid] = 0.0


func get_warehouse_capacity() -> int:
	return EconomyDB.get_warehouse_capacity(GameState.warehouse_level)


func get_warehouse_used() -> int:
	var total: int = 0
	for item_id: StringName in EconomyDB.ITEMS.keys():
		total += GameState.get_item_count(item_id)
	return total


func get_warehouse_remaining() -> int:
	return maxi(0, get_warehouse_capacity() - get_warehouse_used())


func is_warehouse_full() -> bool:
	return get_warehouse_used() >= get_warehouse_capacity()


func get_warehouse_fill_ratio() -> float:
	var cap: int = get_warehouse_capacity()
	if cap <= 0:
		return 1.0
	return clampf(float(get_warehouse_used()) / float(cap), 0.0, 1.0)


func can_store(amount: int = 1) -> bool:
	return (get_warehouse_used() + amount) <= get_warehouse_capacity()


func upgrade_warehouse() -> bool:
	var cost: int = EconomyDB.get_warehouse_upgrade_cost(GameState.warehouse_level)
	if not GameState.try_spend(cost):
		return false
	GameState.warehouse_level += 1
	_notify_warehouse(true)
	EventBus.toast_requested.emit(
		"Kapasitas Gudang naik ke %d!" % get_warehouse_capacity(),
		Color("#4ade80")
	)
	EventBus.play_sfx.emit(&"upgrade")
	return true


func set_machine_status(machine_id: StringName, status: StringName, progress: float = 0.0) -> void:
	machine_progress[machine_id] = clampf(progress, 0.0, 1.0)
	var prev: StringName = StringName(String(machine_status.get(machine_id, STATUS_OK)))
	if prev != status:
		machine_status[machine_id] = status
		EventBus.bottleneck_changed.emit(machine_id, status)


func get_machine_status(machine_id: StringName) -> StringName:
	return StringName(String(machine_status.get(machine_id, STATUS_OK)))


func get_machine_rate_per_min(machine_id: StringName, level_override: int = -1) -> float:
	var lvl: int = GameState.get_machine_level(machine_id) if level_override < 0 else level_override
	if lvl <= 0:
		return 0.0
	var speed_mult: float = GameState.get_global_speed_multiplier() * WorkerManager.get_machine_manager_bonus(machine_id)
	return EconomyDB.get_production_rate_per_min(machine_id, lvl, speed_mult)


func _notify_warehouse(force: bool = false) -> void:
	var used: int = get_warehouse_used()
	var cap: int = get_warehouse_capacity()
	if force or used != _last_used or cap != _last_cap:
		_last_used = used
		_last_cap = cap
		EventBus.warehouse_changed.emit(used, cap)
