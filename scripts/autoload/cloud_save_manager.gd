extends Node

## Talks strictly to the HTTPS serverless API (/api/save & /api/leaderboard).
## DATABASE_URL never exists in Godot — only server-side .env / Vercel Environment Variables!

signal cloud_save_finished(ok: bool, message: String)
signal cloud_load_finished(ok: bool, message: String)
signal leaderboard_loaded(ok: bool, entries: Array, message: String)

const IDENTITY_PATH: String = "user://cloud_identity.json"

var player_id: String = ""
var player_secret: String = ""
var display_name: String = "Pemain"
var api_base_url: String = ""

var _http: HTTPRequest = null
var _pending_action: StringName = &""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

	_load_or_create_identity()
	_resolve_api_base_url()


func _resolve_api_base_url() -> void:
	var env_url: String = OS.get_environment("LUMBER_API_URL").strip_edges()
	if not env_url.is_empty():
		api_base_url = env_url.trim_suffix("/")
		return
	if OS.has_feature("web"):
		var origin: Variant = JavaScriptBridge.eval("window.location.origin")
		if origin is String:
			api_base_url = String(origin).trim_suffix("/")


func is_configured() -> bool:
	return not api_base_url.is_empty()


func is_busy() -> bool:
	return _pending_action != &""


func set_display_name(new_name: String) -> void:
	var cleaned: String = new_name.strip_edges().substr(0, 24)
	display_name = "Pemain" if cleaned.is_empty() else cleaned
	_save_identity()


func save_to_cloud() -> void:
	if is_busy():
		cloud_save_finished.emit(false, "Masih memproses permintaan cloud...")
		return
	if not is_configured():
		cloud_save_finished.emit(false, "Backend belum dikonfigurasi (set LUMBER_API_URL atau deploy).")
		return

	var payload: Dictionary = {
		"player_id": player_id,
		"display_name": display_name,
		"save_data": GameState.to_dict()
	}
	var headers: PackedStringArray = PackedStringArray([
		"Content-Type: application/json",
		"x-player-secret: " + player_secret
	])
	_pending_action = &"save"
	var err: Error = _http.request(api_base_url + "/api/save", headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		_pending_action = &""
		cloud_save_finished.emit(false, "Gagal memulai request cloud save.")


func load_from_cloud() -> void:
	if is_busy():
		cloud_load_finished.emit(false, "Masih memproses permintaan cloud...")
		return
	if not is_configured():
		cloud_load_finished.emit(false, "Backend belum dikonfigurasi (set LUMBER_API_URL atau deploy).")
		return

	var headers: PackedStringArray = PackedStringArray([
		"x-player-secret: " + player_secret
	])
	var url: String = "%s/api/save?player_id=%s" % [api_base_url, player_id.uri_encode()]
	_pending_action = &"load"
	var err: Error = _http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_pending_action = &""
		cloud_load_finished.emit(false, "Gagal memulai request cloud load.")


func fetch_leaderboard() -> void:
	if is_busy():
		leaderboard_loaded.emit(false, [], "Masih memproses permintaan cloud...")
		return
	if not is_configured():
		leaderboard_loaded.emit(false, [], "Backend belum dikonfigurasi (set LUMBER_API_URL atau deploy).")
		return

	_pending_action = &"leaderboard"
	var err: Error = _http.request(api_base_url + "/api/leaderboard", PackedStringArray(), HTTPClient.METHOD_GET)
	if err != OK:
		_pending_action = &""
		leaderboard_loaded.emit(false, [], "Gagal mengambil leaderboard.")


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var action: StringName = _pending_action
	_pending_action = &""

	var raw_text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(raw_text) if not raw_text.is_empty() else {}
	var data: Dictionary = parsed if parsed is Dictionary else {}
	var ok: bool = (result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300)

	match action:
		&"save":
			if ok:
				cloud_save_finished.emit(true, "Cloud save tersimpan ke Supabase!")
			else:
				cloud_save_finished.emit(false, String(data.get("error", "Gagal menyimpan ke cloud (%d)." % response_code)))
		&"load":
			if ok and data.has("save_data") and data["save_data"] is Dictionary:
				GameState.from_dict(data["save_data"])
				SaveManager.save_game()
				if data.has("display_name"):
					set_display_name(String(data["display_name"]))
				cloud_load_finished.emit(true, "Cloud save berhasil dimuat!")
			else:
				cloud_load_finished.emit(false, String(data.get("error", "Cloud save tidak ditemukan (%d)." % response_code)))
		&"leaderboard":
			if ok and data.has("entries") and data["entries"] is Array:
				leaderboard_loaded.emit(true, data["entries"], "Top 10 berhasil dimuat!")
			else:
				leaderboard_loaded.emit(false, [], String(data.get("error", "Gagal memuat leaderboard (%d)." % response_code)))


func _load_or_create_identity() -> void:
	if FileAccess.file_exists(IDENTITY_PATH):
		var f: FileAccess = FileAccess.open(IDENTITY_PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				player_id = String(parsed.get("player_id", ""))
				player_secret = String(parsed.get("player_secret", ""))
				display_name = String(parsed.get("display_name", "Pemain"))
	if player_id.length() < 12 or player_secret.length() < 24:
		var crypto: Crypto = Crypto.new()
		player_id = crypto.generate_random_bytes(12).hex_encode()
		player_secret = crypto.generate_random_bytes(24).hex_encode()
		_save_identity()


func _save_identity() -> void:
	var f: FileAccess = FileAccess.open(IDENTITY_PATH, FileAccess.WRITE)
	if not f:
		return
	f.store_string(JSON.stringify({
		"player_id": player_id,
		"player_secret": player_secret,
		"display_name": display_name
	}))
	f.close()
