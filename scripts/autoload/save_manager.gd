extends Node

## Versioned JSON persistence (user://save_data.json -> IndexedDB on Web exports),
## auto-save every 10s, offline progress (cap 8h), and Base64 export/import codes.

const SAVE_PATH: String = "user://save_data.json"
const AUTO_SAVE_INTERVAL: float = 10.0
const MAX_OFFLINE_SECONDS: int = 28800

var pending_offline_cash: int = 0
var pending_offline_seconds: int = 0
var _auto_timer: float = 0.0
var _save_enabled: bool = false


func _ready() -> void:
	EventBus.machine_upgraded.connect(func(_id: StringName, _l: int) -> void: _save_if_active())
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void: _save_if_active())
	EventBus.order_completed.connect(func(_o: Dictionary, _c: int, _r: int) -> void: _save_if_active())
	EventBus.zone_unlocked.connect(func(_z: StringName) -> void: _save_if_active())
	EventBus.prestige_completed.connect(func(_n: int) -> void: _save_if_active())


func _process(delta: float) -> void:
	if not _save_enabled:
		return
	_auto_timer += delta
	if _auto_timer >= AUTO_SAVE_INTERVAL:
		_auto_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if not _save_enabled:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func set_auto_save_enabled(enabled: bool) -> void:
	_save_enabled = enabled
	_auto_timer = 0.0


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var data: Dictionary = GameState.to_dict()
	var json_text: String = JSON.stringify(data)
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(json_text)
	file.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return false
	var raw: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false

	var data: Dictionary = parsed
	var saved_unix: int = int(data.get("last_saved_unix", 0))
	GameState.from_dict(data)
	_compute_offline_progress(saved_unix)
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)
	pending_offline_cash = 0
	pending_offline_seconds = 0


func export_save_code() -> String:
	var json_text: String = JSON.stringify(GameState.to_dict())
	return Marshalls.utf8_to_base64(json_text)


func import_save_code(code: String) -> bool:
	var trimmed: String = code.strip_edges()
	if trimmed.is_empty():
		return false
	var json_text: String = Marshalls.base64_to_utf8(trimmed)
	if json_text.is_empty():
		return false
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return false
	GameState.from_dict(parsed)
	save_game()
	return true


func consume_offline_summary() -> Dictionary:
	var out: Dictionary = {
		"cash": pending_offline_cash,
		"seconds": pending_offline_seconds
	}
	pending_offline_cash = 0
	pending_offline_seconds = 0
	return out


func _compute_offline_progress(saved_unix: int) -> void:
	pending_offline_cash = 0
	pending_offline_seconds = 0
	if saved_unix <= 0:
		return
	var lumberjack_lvl: int = GameState.get_worker_level(&"lumberjack")
	if lumberjack_lvl <= 0:
		return
	var now_unix: int = int(Time.get_unix_time_from_system())
	var elapsed: int = clampi(now_unix - saved_unix, 0, MAX_OFFLINE_SECONDS)
	if elapsed < 30:
		return
	var rate_per_sec: float = float(lumberjack_lvl) * 0.8 * GameState.get_sell_multiplier(false, false)
	var earned: int = maxi(1, int(round(float(elapsed) * rate_per_sec)))
	GameState.earn_cash(earned)
	pending_offline_cash = earned
	pending_offline_seconds = elapsed


func _save_if_active() -> void:
	if _save_enabled:
		save_game()
