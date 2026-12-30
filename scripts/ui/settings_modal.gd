extends Control

## Settings Modal (Offline Local / SQLite only):
## Audio toggle, Save Now, Reset Camera, Replay Tutorial, Base64 Backup, and Return to Menu.

signal closed()
signal reset_camera_requested()
signal replay_tutorial_requested()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var backdrop: ColorRect = $Backdrop
@onready var card: PanelContainer = $Center/Card
@onready var close_btn: Button = $Center/Card/VBox/Header/CloseBtn
@onready var audio_btn: Button = $Center/Card/VBox/QuickGrid/AudioBtn
@onready var save_btn: Button = $Center/Card/VBox/QuickGrid/SaveBtn
@onready var reset_cam_btn: Button = $Center/Card/VBox/QuickGrid/ResetCamBtn
@onready var tutorial_btn: Button = $Center/Card/VBox/QuickGrid/TutorialBtn
@onready var storage_label: Label = $Center/Card/VBox/StorageLabel
@onready var code_edit: LineEdit = $Center/Card/VBox/BackupBox/CodeEdit
@onready var export_btn: Button = $Center/Card/VBox/BackupBox/BtnRow/ExportBtn
@onready var import_btn: Button = $Center/Card/VBox/BackupBox/BtnRow/ImportBtn
@onready var status_label: Label = $Center/Card/VBox/BackupBox/StatusLabel
@onready var menu_btn: Button = $Center/Card/VBox/MenuBtn


func _ready() -> void:
	visible = false
	card.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#8f6b43"), 3, 16))
	UiTheme.style_button(close_btn, Color("#64748b"))
	UiTheme.style_button(save_btn, Color("#16a34a"))
	UiTheme.style_button(reset_cam_btn, Color("#0284c7"))
	UiTheme.style_button(tutorial_btn, Color("#7c3aed"))
	UiTheme.style_button(export_btn, Color("#2563eb"))
	UiTheme.style_button(import_btn, Color("#0d9488"))
	UiTheme.style_button(menu_btn, Color("#475569"))

	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_modal()
	)
	close_btn.pressed.connect(close_modal)
	audio_btn.pressed.connect(func() -> void:
		AudioManager.toggle_mute()
		_refresh_audio_btn()
		EventBus.play_sfx.emit(&"click")
	)
	save_btn.pressed.connect(func() -> void:
		if SaveManager.save_game():
			status_label.text = "Progress tersimpan ke perangkat!"
			status_label.add_theme_color_override("font_color", Color("#15803d"))
		else:
			status_label.text = "Gagal menyimpan progress."
			status_label.add_theme_color_override("font_color", Color("#dc2626"))
	)
	reset_cam_btn.pressed.connect(func() -> void:
		reset_camera_requested.emit()
		close_modal()
	)
	tutorial_btn.pressed.connect(func() -> void:
		GameState.tutorial_step = 0
		replay_tutorial_requested.emit()
		close_modal()
	)
	export_btn.pressed.connect(func() -> void:
		var code: String = SaveManager.export_save_code()
		code_edit.text = code
		DisplayServer.clipboard_set(code)
		status_label.text = "Kode save disalin ke clipboard!"
		status_label.add_theme_color_override("font_color", Color("#15803d"))
	)
	import_btn.pressed.connect(func() -> void:
		if SaveManager.import_save_code(code_edit.text):
			status_label.text = "Save berhasil dimuat!"
			status_label.add_theme_color_override("font_color", Color("#15803d"))
			EventBus.toast_requested.emit("Save backup berhasil dimuat!", Color("#4ade80"))
		else:
			status_label.text = "Kode save tidak valid."
			status_label.add_theme_color_override("font_color", Color("#dc2626"))
	)
	menu_btn.pressed.connect(func() -> void:
		SaveManager.save_game()
		SaveManager.set_auto_save_enabled(false)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)


func open_modal() -> void:
	status_label.text = ""
	storage_label.text = "Penyimpanan: " + SaveManager.get_storage_backend()
	_refresh_audio_btn()
	visible = true


func close_modal() -> void:
	if visible:
		visible = false
		closed.emit()


func _refresh_audio_btn() -> void:
	audio_btn.text = "Audio: OFF" if GameState.muted else "Audio: ON"
	UiTheme.style_button(audio_btn, Color("#64748b") if GameState.muted else Color("#16a34a"))
