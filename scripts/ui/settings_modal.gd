extends Control

## Settings Modal (Fase C): Audio toggle, Save Now, Reset Camera, Base64 Export/Import,
## Replay Tutorial, Return to Main Menu, and 2-step Reset Save confirmation.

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
@onready var name_edit: LineEdit = $Center/Card/VBox/CloudBox/NameEdit
@onready var cloud_save_btn: Button = $Center/Card/VBox/CloudBox/CloudBtnRow/CloudSaveBtn
@onready var cloud_load_btn: Button = $Center/Card/VBox/CloudBox/CloudBtnRow/CloudLoadBtn
@onready var leaderboard_btn: Button = $Center/Card/VBox/CloudBox/CloudBtnRow/LeaderboardBtn
@onready var code_edit: LineEdit = $Center/Card/VBox/BackupBox/CodeEdit
@onready var export_btn: Button = $Center/Card/VBox/BackupBox/BtnRow/ExportBtn
@onready var import_btn: Button = $Center/Card/VBox/BackupBox/BtnRow/ImportBtn
@onready var status_label: Label = $Center/Card/VBox/BackupBox/StatusLabel
@onready var menu_btn: Button = $Center/Card/VBox/FooterRow/MenuBtn
@onready var reset_save_btn: Button = $Center/Card/VBox/FooterRow/ResetSaveBtn

var _confirm_reset: bool = false
var _confirm_timer: float = 0.0


func _ready() -> void:
	visible = false
	card.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#8f6b43"), 3, 16))
	UiTheme.style_button(close_btn, Color("#64748b"))
	UiTheme.style_button(save_btn, Color("#16a34a"))
	UiTheme.style_button(reset_cam_btn, Color("#0284c7"))
	UiTheme.style_button(tutorial_btn, Color("#7c3aed"))
	UiTheme.style_button(export_btn, Color("#2563eb"))
	UiTheme.style_button(import_btn, Color("#0d9488"))
	UiTheme.style_button(cloud_save_btn, Color("#059669"))
	UiTheme.style_button(cloud_load_btn, Color("#0284c7"))
	UiTheme.style_button(leaderboard_btn, Color("#eab308"), Color("#1f2937"))
	UiTheme.style_button(menu_btn, Color("#475569"))
	UiTheme.style_button(reset_save_btn, Color("#dc2626"))

	cloud_save_btn.pressed.connect(func() -> void:
		CloudSaveManager.set_display_name(name_edit.text)
		status_label.text = "Menyimpan ke cloud..."
		status_label.add_theme_color_override("font_color", Color("#334155"))
		CloudSaveManager.save_to_cloud()
	)
	cloud_load_btn.pressed.connect(func() -> void:
		status_label.text = "Memuat dari cloud..."
		status_label.add_theme_color_override("font_color", Color("#334155"))
		CloudSaveManager.load_from_cloud()
	)
	leaderboard_btn.pressed.connect(func() -> void:
		status_label.text = "Mengambil Top 10..."
		status_label.add_theme_color_override("font_color", Color("#334155"))
		CloudSaveManager.fetch_leaderboard()
	)
	CloudSaveManager.cloud_save_finished.connect(func(ok: bool, msg: String) -> void:
		status_label.text = msg
		status_label.add_theme_color_override("font_color", Color("#15803d") if ok else Color("#b45309"))
	)
	CloudSaveManager.cloud_load_finished.connect(func(ok: bool, msg: String) -> void:
		status_label.text = msg
		status_label.add_theme_color_override("font_color", Color("#15803d") if ok else Color("#b45309"))
		if ok:
			name_edit.text = CloudSaveManager.display_name
	)
	CloudSaveManager.leaderboard_loaded.connect(func(ok: bool, entries: Array, msg: String) -> void:
		if not ok:
			status_label.text = msg
			status_label.add_theme_color_override("font_color", Color("#b45309"))
			return
		var lines: Array[String] = []
		for i in range(mini(5, entries.size())):
			var e: Dictionary = entries[i]
			lines.append("#%d %s — $%d (Lv.%d)" % [i + 1, String(e.get("display_name", "Pemain")), int(e.get("lifetime_earned", 0)), int(e.get("company_level", 1))])
		status_label.text = "Belum ada data leaderboard." if lines.is_empty() else "\n".join(lines)
		status_label.add_theme_color_override("font_color", Color("#1e293b"))
	)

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
			status_label.text = "Progress tersimpan!"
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
	reset_save_btn.pressed.connect(_on_reset_save_pressed)


func _process(delta: float) -> void:
	if _confirm_reset:
		_confirm_timer -= delta
		if _confirm_timer <= 0.0:
			_disarm_reset()


func open_modal() -> void:
	_disarm_reset()
	status_label.text = ""
	name_edit.text = CloudSaveManager.display_name
	_refresh_audio_btn()
	visible = true


func close_modal() -> void:
	_disarm_reset()
	if visible:
		visible = false
		closed.emit()


func _refresh_audio_btn() -> void:
	audio_btn.text = "Audio: OFF" if GameState.muted else "Audio: ON"
	UiTheme.style_button(audio_btn, Color("#64748b") if GameState.muted else Color("#16a34a"))


func _on_reset_save_pressed() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_confirm_timer = 4.0
		reset_save_btn.text = "Yakin Hapus? Klik Lagi"
		UiTheme.style_button(reset_save_btn, Color("#991b1b"))
		return
	SaveManager.delete_save()
	GameState.reset_state(false)
	SaveManager.save_game()
	status_label.text = "Save direset ke awal."
	EventBus.toast_requested.emit("Game direset ke awal!", Color("#fbbf24"))
	replay_tutorial_requested.emit()
	close_modal()


func _disarm_reset() -> void:
	_confirm_reset = false
	_confirm_timer = 0.0
	reset_save_btn.text = "Reset Save"
	UiTheme.style_button(reset_save_btn, Color("#dc2626"))
