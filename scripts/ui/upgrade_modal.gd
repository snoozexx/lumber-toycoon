extends Control

## PRD 4.1 Upgrade Popup Modal: shows Level X -> Y, before -> after / min speed,
## buffer capacity, live status, big yellow Upgrade button, and quick Boost 2x button.

signal closed()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var backdrop: ColorRect = $Backdrop
@onready var card: PanelContainer = $Center/Card
@onready var title_label: Label = $Center/Card/VBox/Header/TitleLabel
@onready var close_btn: Button = $Center/Card/VBox/Header/CloseBtn
@onready var icon_badge: PanelContainer = $Center/Card/VBox/HeroRow/IconBadge
@onready var icon_label: Label = $Center/Card/VBox/HeroRow/IconBadge/IconLabel
@onready var level_label: Label = $Center/Card/VBox/HeroRow/StatsBox/LevelLabel
@onready var speed_label: Label = $Center/Card/VBox/HeroRow/StatsBox/SpeedLabel
@onready var buffer_label: Label = $Center/Card/VBox/HeroRow/StatsBox/BufferLabel
@onready var status_label: Label = $Center/Card/VBox/StatusLabel
@onready var boost_btn: Button = $Center/Card/VBox/Buttons/BoostBtn
@onready var upgrade_btn: Button = $Center/Card/VBox/Buttons/UpgradeBtn

var _machine_id: StringName = &"sawmill"
var _boost_callback: Callable = Callable()

const MACHINE_COLORS: Dictionary = {
	&"axe": Color("#78716c"),
	&"debarker": Color("#d9772b"),
	&"sawmill": Color("#3b82f6"),
	&"planer": Color("#14b8a6"),
	&"workshop": Color("#f59e0b"),
	&"boiler": Color("#ef4444"),
	&"sawdust_press": Color("#8b5cf6"),
	&"truck": Color("#2563eb")
}

const MACHINE_TAGS: Dictionary = {
	&"axe": "AXE",
	&"debarker": "DBK",
	&"sawmill": "SAW",
	&"planer": "PLN",
	&"workshop": "WRK",
	&"boiler": "STM",
	&"sawdust_press": "MDF",
	&"truck": "TRK"
}


func _ready() -> void:
	visible = false
	card.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#8f6b43"), 3, 16))
	UiTheme.style_button(close_btn, Color("#64748b"))
	close_btn.pressed.connect(close_modal)
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_modal()
	)
	upgrade_btn.pressed.connect(_on_upgrade_pressed)
	boost_btn.pressed.connect(_on_boost_pressed)

	EventBus.cash_changed.connect(func(_v: int) -> void:
		if visible:
			_refresh()
	)
	EventBus.machine_upgraded.connect(func(mid: StringName, _l: int) -> void:
		if visible and mid == _machine_id:
			_refresh()
	)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void:
		if visible and _machine_id == &"boiler":
			_refresh()
	)
	EventBus.boiler_boost_changed.connect(func(_a: bool, _rem: float, _dur: float) -> void:
		if visible and _machine_id == &"boiler":
			_refresh()
	)


func open_for_machine(machine_id: StringName, boost_cb: Callable = Callable()) -> void:
	_machine_id = machine_id
	_boost_callback = boost_cb
	visible = true
	_refresh()


func close_modal() -> void:
	if visible:
		visible = false
		closed.emit()


func _refresh() -> void:
	var info: Dictionary = EconomyDB.MACHINES.get(_machine_id, {})
	if info.is_empty():
		return
	var lvl: int = GameState.get_machine_level(_machine_id)
	var is_unbuilt: bool = lvl <= 0
	var unlockable: bool = GameState.is_machine_unlockable(_machine_id)
	var req_id: StringName = EconomyDB.get_machine_requirement(_machine_id)
	var req_name: String = String(EconomyDB.MACHINES.get(req_id, {}).get("name", req_id))
	var max_lvl: int = int(info.get("max_level", 10))
	var is_max: bool = lvl >= max_lvl
	var cost: int = EconomyDB.get_machine_upgrade_cost(_machine_id, lvl)
	var m_name: String = String(info.get("name", _machine_id))

	title_label.text = ("Bangun %s" % m_name) if is_unbuilt else ("%s Upgrade" % m_name)
	var badge_bg: StyleBoxFlat = StyleBoxFlat.new()
	badge_bg.bg_color = MACHINE_COLORS.get(_machine_id, Color("#3b82f6"))
	if is_unbuilt:
		badge_bg.bg_color = badge_bg.bg_color.darkened(0.18)
	badge_bg.set_corner_radius_all(14)
	badge_bg.border_color = badge_bg.bg_color.darkened(0.28)
	badge_bg.border_width_bottom = 4
	icon_badge.add_theme_stylebox_override("panel", badge_bg)
	icon_label.text = String(MACHINE_TAGS.get(_machine_id, "MCH"))

	if is_unbuilt:
		level_label.text = "Belum Dibangun  (Lv.0 → 1)"
	elif is_max:
		level_label.text = "Level %d (MAX)" % lvl
	else:
		level_label.text = "Level %d  →  %d" % [lvl, lvl + 1]

	if _machine_id == &"boiler":
		var d_now: float = 0.0 if is_unbuilt else EconomyDB.get_boiler_duration(lvl)
		if is_max:
			speed_label.text = "Durasi Steam: %.0f detik" % d_now
		else:
			speed_label.text = "Durasi Steam: %.0fs  →  %.0fs" % [d_now, EconomyDB.get_boiler_duration(lvl + 1)]
		buffer_label.text = "Bonus: +25%% kecepatan semua mesin"
	else:
		var r_now: float = ProductionManager.get_machine_rate_per_min(_machine_id, lvl)
		if is_max:
			speed_label.text = "Kecepatan: %.1f / min" % r_now
		else:
			var r_next: float = ProductionManager.get_machine_rate_per_min(_machine_id, lvl + 1)
			speed_label.text = "Kecepatan: %.1f  →  %.1f / min" % [r_now, r_next]

		if _machine_id == &"truck":
			var cap_now: int = 3 + lvl
			buffer_label.text = "Muatan Truk: %d unit" % cap_now if is_max else "Muatan Truk: %d  →  %d unit" % [cap_now, cap_now + 1]
		else:
			var buf_now: int = EconomyDB.get_machine_buffer_capacity(_machine_id, lvl)
			if _machine_id == &"axe":
				buffer_label.text = "Tipe: Peralatan Manual"
			elif is_max:
				buffer_label.text = "Buffer: %d unit" % buf_now
			else:
				buffer_label.text = "Buffer: %d  →  %d unit" % [buf_now, EconomyDB.get_machine_buffer_capacity(_machine_id, lvl + 1)]

	var st: StringName = ProductionManager.get_machine_status(_machine_id)
	if is_unbuilt:
		if unlockable:
			status_label.text = "Status: Siap Dibangun di Lahan Konstruksi!"
			status_label.add_theme_color_override("font_color", Color("#15803d"))
		else:
			status_label.text = "Status: Terkunci — Bangun %s dahulu" % req_name
			status_label.add_theme_color_override("font_color", Color("#b45309"))
	elif _machine_id == &"boiler":
		if GameState.boiler_timer > 0.0:
			status_label.text = "Status: Steam Overdrive Aktif (%.0fs)" % GameState.boiler_timer
			status_label.add_theme_color_override("font_color", Color("#ea580c"))
		else:
			status_label.text = "Status: Siap (Kulit Kayu %d/%d)" % [GameState.get_item_count(&"bark"), EconomyDB.BOILER_BARK_COST]
			status_label.add_theme_color_override("font_color", Color("#5c4430"))
	elif st == ProductionManager.STATUS_WAREHOUSE_FULL:
		status_label.text = "Status: ! GUDANG PENUH — Jual stok / upgrade gudang"
		status_label.add_theme_color_override("font_color", Color("#dc2626"))
	elif st == ProductionManager.STATUS_WAIT_INPUT:
		status_label.text = "Status: Menunggu Bahan Baku"
		status_label.add_theme_color_override("font_color", Color("#b45309"))
	else:
		status_label.text = "Status: Berjalan Normal"
		status_label.add_theme_color_override("font_color", Color("#15803d"))

	if is_unbuilt:
		boost_btn.visible = false
	elif _machine_id == &"boiler":
		boost_btn.visible = true
		if GameState.boiler_timer > 0.0:
			boost_btn.text = "Aktif (%.0fs)" % GameState.boiler_timer
			boost_btn.disabled = true
		else:
			boost_btn.text = "Overdrive (3 Kulit)"
			boost_btn.disabled = GameState.get_item_count(&"bark") < EconomyDB.BOILER_BARK_COST
		UiTheme.style_button(boost_btn, Color("#f97316"))
	elif _machine_id == &"axe" or _machine_id == &"truck":
		boost_btn.visible = false
	else:
		boost_btn.visible = true
		boost_btn.disabled = false
		boost_btn.text = "Boost 2× (3s)"
		UiTheme.style_button(boost_btn, Color("#0284c7"))

	if is_unbuilt:
		if not unlockable:
			upgrade_btn.text = "Bangun %s dulu" % req_name.split(" ")[0]
			upgrade_btn.disabled = true
			UiTheme.style_button(upgrade_btn, Color("#94a3b8"))
		else:
			upgrade_btn.text = "$%d   Bangun Mesin" % cost
			upgrade_btn.disabled = GameState.cash < cost
			UiTheme.style_button(upgrade_btn, Color("#16a34a"))
	elif is_max:
		upgrade_btn.text = "LEVEL MAX"
		upgrade_btn.disabled = true
		UiTheme.style_button(upgrade_btn, Color("#eab308"), Color("#1f2937"))
	else:
		upgrade_btn.text = "$%d   Upgrade" % cost
		upgrade_btn.disabled = GameState.cash < cost
		UiTheme.style_button(upgrade_btn, Color("#eab308"), Color("#1f2937"))


func _on_upgrade_pressed() -> void:
	if GameState.upgrade_machine(_machine_id):
		_refresh()


func _on_boost_pressed() -> void:
	if _machine_id == &"boiler":
		if not GameState.activate_boiler_boost():
			EventBus.toast_requested.emit("Butuh %d Kulit Kayu!" % EconomyDB.BOILER_BARK_COST, Color("#fbbf24"))
		_refresh()
		return
	if _boost_callback.is_valid():
		_boost_callback.call(_machine_id)
		EventBus.toast_requested.emit("Boost 2× aktif 3 detik!", Color("#38bdf8"))
		EventBus.play_sfx.emit(&"boost")
		close_modal()
