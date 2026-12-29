extends Node3D

## Live 3D Isometric Main Menu with gently drifting camera over SawmillIsland.

const GAME_SCENE_PATH: String = "res://scenes/game_world_3d.tscn"

@onready var island: Node3D = $SawmillIsland
@onready var continue_btn: Button = $MenuLayer/Center/Card/VBox/ContinueBtn
@onready var new_game_btn: Button = $MenuLayer/Center/Card/VBox/NewGameBtn
@onready var audio_btn: Button = $MenuLayer/Center/Card/VBox/AudioBtn

var _cam_rig: Node3D = null
var _drift_time: float = 0.0


func _ready() -> void:
	SaveManager.set_auto_save_enabled(false)

	var old_overlay: Node = island.get_node_or_null("Overlay")
	if old_overlay is CanvasLayer:
		(old_overlay as CanvasLayer).visible = false

	_cam_rig = island.get_node_or_null("IsoCamera") as Node3D

	continue_btn.visible = SaveManager.has_save()
	continue_btn.pressed.connect(_on_continue)
	new_game_btn.pressed.connect(_on_new_game)
	audio_btn.pressed.connect(_on_toggle_audio)
	_refresh_audio_btn()


func _process(delta: float) -> void:
	if _cam_rig:
		_drift_time += delta
		var offset: Vector3 = Vector3(sin(_drift_time * 0.25) * 1.8, 0.0, cos(_drift_time * 0.18) * 1.1)
		_cam_rig.set("_target_pos", offset)
		_cam_rig.set("_target_zoom", 24.5 + sin(_drift_time * 0.2) * 1.2)


func _on_continue() -> void:
	EventBus.play_sfx.emit(&"click")
	SaveManager.load_game()
	SaveManager.set_auto_save_enabled(true)
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_new_game() -> void:
	EventBus.play_sfx.emit(&"click")
	SaveManager.delete_save()
	GameState.reset_state(false)
	SaveManager.set_auto_save_enabled(true)
	SaveManager.save_game()
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_toggle_audio() -> void:
	AudioManager.toggle_mute()
	_refresh_audio_btn()
	EventBus.play_sfx.emit(&"click")


func _refresh_audio_btn() -> void:
	audio_btn.text = "Audio: OFF" if GameState.muted else "Audio: ON"
