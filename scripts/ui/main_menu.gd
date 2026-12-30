extends Node3D

## Live 3D Isometric Main Menu with single Play button.
## Always resumes directly from local SQLite / device save (no New Game / Continue split).

const GAME_SCENE_PATH: String = "res://scenes/game_world_3d.tscn"

@onready var island: Node3D = $SawmillIsland
@onready var play_btn: Button = $MenuLayer/Center/Card/VBox/PlayBtn
@onready var audio_btn: Button = $MenuLayer/Center/Card/VBox/AudioBtn
@onready var storage_label: Label = $MenuLayer/Center/Card/VBox/StorageLabel

var _cam_rig: Node3D = null
var _drift_time: float = 0.0


func _ready() -> void:
	SaveManager.set_auto_save_enabled(false)

	var old_overlay: Node = island.get_node_or_null("Overlay")
	if old_overlay is CanvasLayer:
		(old_overlay as CanvasLayer).visible = false

	_cam_rig = island.get_node_or_null("IsoCamera") as Node3D

	play_btn.pressed.connect(_on_play)
	audio_btn.pressed.connect(_on_toggle_audio)
	_refresh_audio_btn()
	storage_label.text = "SQLite Lokal Aktif" if SaveManager.is_using_sqlite() else "Tersimpan otomatis di perangkat"


func _process(delta: float) -> void:
	if _cam_rig:
		_drift_time += delta
		var offset: Vector3 = Vector3(1.5 + sin(_drift_time * 0.22) * 2.2, 0.0, -0.5 + cos(_drift_time * 0.16) * 1.2)
		_cam_rig.set("_target_pos", offset)
		_cam_rig.set("_target_zoom", 32.0 + sin(_drift_time * 0.18) * 1.2)


func _on_play() -> void:
	EventBus.play_sfx.emit(&"click")
	if SaveManager.has_save():
		SaveManager.load_game()
	else:
		GameState.reset_state(false)
		SaveManager.save_game()
	SaveManager.set_auto_save_enabled(true)
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_toggle_audio() -> void:
	AudioManager.toggle_mute()
	_refresh_audio_btn()
	EventBus.play_sfx.emit(&"click")


func _refresh_audio_btn() -> void:
	audio_btn.text = "Audio: OFF" if GameState.muted else "Audio: ON"
