extends Control

## PRD 4.1 Build & Upgrade Popup Modal:
## - Lv.0: Construction mode ("Bangun Mesin")
## - Built: Shows Level X -> Y, before -> after / min speed, buffer capacity,
##   dedicated per-machine Worker hire/upgrade row, manual feed button, Boost 2x, and Upgrade!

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
@onready var worker_row: HBoxContainer = $Center/Card/VBox/WorkerRow
@onready var worker_label: Label = $Center/Card/VBox/WorkerRow/WorkerLabel
@onready var hire_worker_btn: Button = $Center/Card/VBox/WorkerRow/HireWorkerBtn
@onready var manual_feed_btn: Button = $Center/Card/VBox/Buttons/ManualFeedBtn
@onready var boost_btn: Button = $Center/Card/VBox/Buttons/BoostBtn
@onready var upgrade_btn: Button = $Center/Card/VBox/Buttons/UpgradeBtn

var _machine_id: StringName = &"sawmill"
var _boost_callback: Callable = Callable()
var _manual_feed_callback: Callable = Callable()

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
	hire_worker_btn.pressed.connect(_on_hire_worker_pressed)
	manual_feed_btn.pressed.connect(_on_manual_feed_pressed)

	EventBus.cash_changed.connect(func(_v: int) -> void:
		if visible:
			_refresh()
	)
	EventBus.machine_upgraded.connect(func(mid: StringName, _l: int) -> void:
		if visible and mid == _machine_id:
			_refresh()
	)
	EventBus.machine_worker_upgraded.connect(func(mid: StringName, _l: int) -> void:
		if visible and mid == _machine_id:
			_refresh()
	)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void:
		if visible:
			_refresh()
	)
	EventBus.boiler_boost_changed.connect(func(_a: bool, _rem: float, _dur: float) -> void:
		if visible and _machine_id == &"boiler":
			_refresh()
	)


func open_for_machine(machine_id: StringName, boost_cb: Callable = Callable(), feed_cb: Callable = Callable()) -> void:
	_machine_id = machine_id
	_boost_callback = boost_cb
	_manual_feed_callback = feed_cb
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
	var has_station_worker_slot: bool = GameState.STATION_WORKER_MACHINES.has(_machine_id)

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
				buffer_label.text = "Batas Input/Output: %d unit" % buf_now
			else:
				buffer_label.text = "Batas In/Out: %d  →  %d unit" % [buf_now, EconomyDB.get_machine_buffer_capacity(_machine_id, lvl + 1)]

	var st: StringName = ProductionManager.get_machine_status(_machine_id)
	if is_unbuilt:
		if unlockable:
			status_label.text = "Status: Siap Dibangun di Lahan Konstruksi!"
			status_label.add_theme_color_override("font_color", Color("#15803d"))
		else:
			status_label.text = "Status: Terkunci — Bangun %s dahulu" % req_name
			status_label.add_theme_color_override("font_color", Color("#b45309"))
	elif has_station_worker_slot and not GameState.has_machine_worker(_machine_id):
		status_label.text = "Status: Butuh Pekerja untuk mengangkat kayu ke mesin!"
		status_label.add_theme_color_override("font_color", Color("#0369a1"))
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
		status_label.text = "Status: Menunggu kayu di tumpukan mesin"
		status_label.add_theme_color_override("font_color", Color("#b45309"))
	else:
		status_label.text = "Status: Berjalan Normal"
		status_label.add_theme_color_override("font_color", Color("#15803d"))

	# Dedicated per-machine Worker section
	worker_row.visible = (not is_unbuilt) and has_station_worker_slot
	if worker_row.visible:
		var w_lvl: int = GameState.get_machine_worker_level(_machine_id)
		var w_cost: int = EconomyDB.get_machine_worker_cost(_machine_id, w_lvl)
		if w_lvl <= 0:
			worker_label.text = "Pekerja Mesin: Belum Ada"
			hire_worker_btn.text = "Rekrut Pekerja ($%d)" % w_cost
			hire_worker_btn.disabled = GameState.cash < w_cost
			UiTheme.style_button(hire_worker_btn, Color("#16a34a"))
		elif w_lvl >= 5:
			worker_label.text = "Pekerja Mesin: Lv.5 (MAX)"
			hire_worker_btn.text = "PEKERJA MAX"
			hire_worker_btn.disabled = true
			UiTheme.style_button(hire_worker_btn, Color("#94a3b8"))
		else:
			worker_label.text = "Pekerja Mesin: Lv.%d → %d (Lebih Cepat)" % [w_lvl, w_lvl + 1]
			hire_worker_btn.text = "Latih Pekerja ($%d)" % w_cost
			hire_worker_btn.disabled = GameState.cash < w_cost
			UiTheme.style_button(hire_worker_btn, Color("#7c3aed"))

	# Manual feed button lets player operate built machine by hand while worker not hired
	manual_feed_btn.visible = (not is_unbuilt) and has_station_worker_slot and _machine_id != &"boiler" and not GameState.has_machine_worker(_machine_id)
	if manual_feed_btn.visible:
		manual_feed_btn.text = "Muat 1 Kayu"
		UiTheme.style_button(manual_feed_btn, Color("#d97706"))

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


func _on_hire_worker_pressed() -> void:
	if GameState.upgrade_machine_worker(_machine_id):
		_refresh()


func _on_manual_feed_pressed() -> void:
	if _manual_feed_callback.is_valid():
		var ok: bool = bool(_manual_feed_callback.call(_machine_id))
		if not ok:
			EventBus.toast_requested.emit("Belum ada kayu di tumpukan mesin!", Color("#fbbf24"))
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
