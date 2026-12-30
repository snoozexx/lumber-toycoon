extends Node

## Local-first persistent save manager:
## - Inside Godot Editor (laptop dev): writes to res://data/ (visible in project folder).
## - Exported Mobile (Android/iOS) & Web: writes to user:// (private sandbox, wiped on uninstall).
## Uses native SQLite (lumber_toycoon.db via godot-sqlite GDExtension) when installed,
## and seamlessly falls back to save_data.json otherwise.

const SQLITE_FILENAME: String = "lumber_toycoon.db"
const SAVE_FILENAME: String = "save_data.json"
const AUTO_SAVE_INTERVAL: float = 10.0

var pending_offline_summary: Dictionary = {
	"cash": 0,
	"wood_produced": 0,
	"seconds": 0,
	"capped_by_warehouse": false
}
var _auto_timer: float = 0.0
var _save_enabled: bool = false
var _db: Object = null
var _use_sqlite: bool = false
var _storage_dir: String = "user://"


func _ready() -> void:
	_storage_dir = "res://data" if OS.has_feature("editor") else "user://"
	if _storage_dir == "res://data":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_storage_dir))
	_init_sqlite_if_available()

	EventBus.machine_upgraded.connect(func(_id: StringName, _l: int) -> void: _save_if_active())
	EventBus.machine_worker_upgraded.connect(func(_id: StringName, _l: int) -> void: _save_if_active())
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void: _save_if_active())
	EventBus.manager_upgraded.connect(func(_id: StringName, _l: int) -> void: _save_if_active())
	EventBus.achievement_claimed.connect(func(_id: StringName) -> void: _save_if_active())
	EventBus.order_completed.connect(func(_o: Dictionary, _c: int, _r: int) -> void: _save_if_active())
	EventBus.zone_unlocked.connect(func(_z: StringName) -> void: _save_if_active())
	EventBus.log_yard_upgraded.connect(func(_l: int, _c: int) -> void: _save_if_active())
	EventBus.prestige_completed.connect(func(_n: int) -> void: _save_if_active())


func _exit_tree() -> void:
	if _use_sqlite and _db != null:
		_db.call("close_db")
		_db = null


func _get_sqlite_path() -> String:
	return _storage_dir.path_join(SQLITE_FILENAME)


func _get_save_path() -> String:
	return _storage_dir.path_join(SAVE_FILENAME)


func _init_sqlite_if_available() -> void:
	if not ClassDB.class_exists("SQLite"):
		_use_sqlite = false
		return
	var instance: Variant = ClassDB.instantiate("SQLite")
	if not (instance is Object):
		_use_sqlite = false
		return
	_db = instance as Object
	_db.set("path", _get_sqlite_path())
	var opened: bool = bool(_db.call("open_db"))
	if not opened:
		_db = null
		_use_sqlite = false
		return
	var create_sql: String = "CREATE TABLE IF NOT EXISTS game_save (slot INTEGER PRIMARY KEY, save_version INTEGER NOT NULL, payload TEXT NOT NULL, updated_at INTEGER NOT NULL);"
	_use_sqlite = bool(_db.call("query", create_sql))
	if not _use_sqlite:
		_db.call("close_db")
		_db = null


func is_using_sqlite() -> bool:
	return _use_sqlite


func get_storage_backend() -> String:
	if _use_sqlite:
		return "SQLite (%s)" % _get_sqlite_path()
	return "Memori Lokal (%s)" % _get_save_path()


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
	if _use_sqlite and _db != null:
		if bool(_db.call("query", "SELECT slot FROM game_save WHERE slot = 1 LIMIT 1;")):
			var rows: Variant = _db.get("query_result")
			if rows is Array and (rows as Array).size() > 0:
				return true
	return FileAccess.file_exists(_get_save_path())


func save_game() -> bool:
	var data: Dictionary = GameState.to_dict()
	var json_text: String = JSON.stringify(data)

	if _use_sqlite and _db != null:
		var now_unix: int = int(Time.get_unix_time_from_system())
		var upsert_sql: String = "INSERT INTO game_save (slot, save_version, payload, updated_at) VALUES (1, ?, ?, ?) ON CONFLICT(slot) DO UPDATE SET save_version = excluded.save_version, payload = excluded.payload, updated_at = excluded.updated_at;"
		var ok: bool = bool(_db.call("query_with_bindings", upsert_sql, [GameState.SAVE_VERSION, json_text, now_unix]))
		if ok:
			return true

	var file: FileAccess = FileAccess.open(_get_save_path(), FileAccess.WRITE)
	if not file:
		return false
	file.store_string(json_text)
	file.close()
	return true


func load_game() -> bool:
	var raw: String = ""
	if _use_sqlite and _db != null:
		if bool(_db.call("query", "SELECT payload FROM game_save WHERE slot = 1 LIMIT 1;")):
			var rows: Variant = _db.get("query_result")
			if rows is Array and (rows as Array).size() > 0:
				var first_row: Variant = (rows as Array)[0]
				if first_row is Dictionary:
					raw = String((first_row as Dictionary).get("payload", ""))

	# Migrate legacy JSON save into SQLite if SQLite row is not created yet
	var save_path: String = _get_save_path()
	if raw.is_empty() and FileAccess.file_exists(save_path):
		var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
		if file:
			raw = file.get_as_text()
			file.close()
			if _use_sqlite and not raw.is_empty():
				var legacy_parsed: Variant = JSON.parse_string(raw)
				if legacy_parsed is Dictionary:
					var now_unix: int = int(Time.get_unix_time_from_system())
					var upsert_sql: String = "INSERT INTO game_save (slot, save_version, payload, updated_at) VALUES (1, ?, ?, ?) ON CONFLICT(slot) DO UPDATE SET save_version = excluded.save_version, payload = excluded.payload, updated_at = excluded.updated_at;"
					_db.call("query_with_bindings", upsert_sql, [GameState.SAVE_VERSION, raw, now_unix])

	if raw.is_empty():
		return false

	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false

	var data: Dictionary = parsed
	var saved_unix: int = int(data.get("last_saved_unix", 0))
	GameState.from_dict(data)
	pending_offline_summary = IdleManager.calculate_offline_reward(saved_unix)
	return true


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
	var out: Dictionary = pending_offline_summary.duplicate()
	pending_offline_summary = {
		"cash": 0,
		"wood_produced": 0,
		"seconds": 0,
		"capped_by_warehouse": false
	}
	return out


func _save_if_active() -> void:
	if _save_enabled:
		save_game()
