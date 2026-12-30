extends Node

## Bottleneck-aware Offline Progress simulator (cap 8 hours).
## Takes into account Logger rate, slowest processing machine, and warehouse space.

const MAX_OFFLINE_SECONDS: int = 28800


func calculate_offline_reward(saved_unix: int) -> Dictionary:
	var empty: Dictionary = {
		"cash": 0,
		"wood_produced": 0,
		"seconds": 0,
		"capped_by_warehouse": false
	}
	if saved_unix <= 0:
		return empty

	var logger_lvl: int = GameState.get_worker_level(&"lumberjack")
	if logger_lvl <= 0:
		return empty

	var now_unix: int = int(Time.get_unix_time_from_system())
	var elapsed: int = clampi(now_unix - saved_unix, 0, MAX_OFFLINE_SECONDS)
	if elapsed < 30:
		return empty

	var minutes: float = float(elapsed) / 60.0
	var logger_rate_per_min: float = (60.0 / EconomyDB.get_worker_interval(&"lumberjack", logger_lvl)) * WorkerManager.get_machine_manager_bonus(&"forest")
	var effective_logs_per_min: float = logger_rate_per_min
	var sell_item_id: StringName = &"raw_log"

	if GameState.is_machine_built(&"debarker"):
		effective_logs_per_min = minf(effective_logs_per_min, ProductionManager.get_machine_rate_per_min(&"debarker"))
		sell_item_id = &"debarked_log"
	if GameState.is_machine_built(&"sawmill"):
		effective_logs_per_min = minf(effective_logs_per_min, maxf(1.0, ProductionManager.get_machine_rate_per_min(&"sawmill") * 0.5))
		sell_item_id = &"rough_plank"
	if GameState.is_machine_built(&"planer"):
		sell_item_id = &"smooth_plank"
	if GameState.is_machine_built(&"workshop"):
		sell_item_id = GameState.active_recipe

	var raw_wood_produced: int = maxi(1, int(floor(effective_logs_per_min * minutes)))
	var max_wh_gain: int = maxi(10, ProductionManager.get_warehouse_capacity() * 4)
	var capped: bool = raw_wood_produced > max_wh_gain
	var wood_produced: int = mini(raw_wood_produced, max_wh_gain)

	var value_per_log: float = float(GameState.get_item_sell_price(sell_item_id, false)) * 0.65
	var earned_cash: int = maxi(5, int(round(float(wood_produced) * value_per_log)))

	return {
		"cash": earned_cash,
		"wood_produced": wood_produced,
		"seconds": elapsed,
		"capped_by_warehouse": capped
	}
