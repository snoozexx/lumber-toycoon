extends Node

## Tracks 12 Achievements and grants free Cash + XP + Gems rewards on claim.

var unlocked_ids: Array[StringName] = []
var claimed_ids: Array[StringName] = []


func _ready() -> void:
	EventBus.cash_changed.connect(func(_v: int) -> void: evaluate_all())
	EventBus.lifetime_earned_changed.connect(func(_v: int) -> void: evaluate_all())
	EventBus.reputation_changed.connect(func(_v: int) -> void: evaluate_all())
	EventBus.machine_upgraded.connect(func(_id: StringName, _l: int) -> void: evaluate_all())
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void: evaluate_all())
	EventBus.order_completed.connect(func(_o: Dictionary, _c: int, _r: int) -> void: evaluate_all())
	EventBus.level_up.connect(func(_l: int, _c: int, _g: int) -> void: evaluate_all())
	EventBus.prestige_completed.connect(func(_n: int) -> void: evaluate_all())
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: evaluate_all())


func reset() -> void:
	unlocked_ids.clear()
	claimed_ids.clear()


func get_metric_value(metric: StringName) -> int:
	match metric:
		&"logs_chopped": return GameState.get_stat(&"logs_chopped")
		&"items_crafted": return GameState.get_stat(&"items_crafted")
		&"orders_completed": return GameState.get_stat(&"orders_completed")
		&"byproducts_pressed": return GameState.get_stat(&"byproducts_pressed")
		&"lifetime_earned": return GameState.lifetime_earned
		&"sawmill_level": return GameState.get_machine_level(&"sawmill")
		&"reputation": return GameState.reputation
		&"total_worker_levels": return WorkerManager.get_total_worker_levels()
		&"company_level": return GameState.company_level
		&"prestige_count": return GameState.prestige_count
	return 0


func evaluate_all() -> void:
	for ach_id: StringName in EconomyDB.ACHIEVEMENT_ORDER:
		if unlocked_ids.has(ach_id):
			continue
		var info: Dictionary = EconomyDB.ACHIEVEMENTS.get(ach_id, {})
		var metric: StringName = StringName(String(info.get("metric", "")))
		var target: int = int(info.get("target", 1))
		if get_metric_value(metric) >= target:
			unlocked_ids.append(ach_id)
			EventBus.achievement_unlocked.emit(ach_id)
			EventBus.toast_requested.emit(
				"Prestasi terbuka: %s!" % String(info.get("name", ach_id)),
				Color("#facc15")
			)


func is_unlocked(ach_id: StringName) -> bool:
	return unlocked_ids.has(ach_id)


func is_claimed(ach_id: StringName) -> bool:
	return claimed_ids.has(ach_id)


func count_claimable() -> int:
	var n: int = 0
	for ach_id: StringName in unlocked_ids:
		if not claimed_ids.has(ach_id):
			n += 1
	return n


func claim_achievement(ach_id: StringName) -> bool:
	if not unlocked_ids.has(ach_id) or claimed_ids.has(ach_id):
		return false
	var info: Dictionary = EconomyDB.ACHIEVEMENTS.get(ach_id, {})
	claimed_ids.append(ach_id)
	var rc: int = int(info.get("cash", 50))
	var rx: int = int(info.get("xp", 25))
	var rg: int = int(info.get("gems", 2))
	GameState.earn_cash(rc)
	GameState.add_xp(rx)
	GameState.add_gems(rg)
	EventBus.achievement_claimed.emit(ach_id)
	EventBus.play_sfx.emit(&"upgrade")
	EventBus.toast_requested.emit(
		"Klaim Prestasi: +$%d • +%d XP • +%d Gem" % [rc, rx, rg],
		Color("#4ade80")
	)
	return true


func to_dict() -> Dictionary:
	var u: Array[String] = []
	for id: StringName in unlocked_ids:
		u.append(String(id))
	var c: Array[String] = []
	for id: StringName in claimed_ids:
		c.append(String(id))
	return {"unlocked": u, "claimed": c}


func from_dict(data: Dictionary) -> void:
	reset()
	var u: Array = data.get("unlocked", [])
	for id in u:
		var sn: StringName = StringName(String(id))
		if EconomyDB.ACHIEVEMENTS.has(sn) and not unlocked_ids.has(sn):
			unlocked_ids.append(sn)
	var c: Array = data.get("claimed", [])
	for id in c:
		var sn: StringName = StringName(String(id))
		if EconomyDB.ACHIEVEMENTS.has(sn) and not claimed_ids.has(sn):
			claimed_ids.append(sn)
