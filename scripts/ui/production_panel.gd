extends PanelContainer

## Production Panel (Fase C): summarizes all machines with live / min rate,
## bottleneck status badge, Upgrade button -> UpgradeModal, and jump to Recipes.

signal close_requested()
signal upgrade_requested(machine_id: StringName)
signal recipes_requested()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var recipes_btn: Button = $VBox/Header/RecipesBtn
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox

const DISPLAY_MACHINES: Array[StringName] = [
	&"debarker", &"sawmill", &"planer", &"workshop",
	&"boiler", &"sawdust_press", &"truck", &"axe"
]

const ACCENT_COLORS: Dictionary = {
	&"debarker": Color("#d9772b"),
	&"sawmill": Color("#3b82f6"),
	&"planer": Color("#14b8a6"),
	&"workshop": Color("#f59e0b"),
	&"boiler": Color("#ef4444"),
	&"sawdust_press": Color("#8b5cf6"),
	&"truck": Color("#2563eb"),
	&"axe": Color("#78716c")
}


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_warm_drawer())
	UiTheme.style_button(close_btn, Color("#64748b"))
	UiTheme.style_button(recipes_btn, Color("#0284c7"))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	recipes_btn.pressed.connect(func() -> void: recipes_requested.emit())

	EventBus.machine_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.machine_worker_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.manager_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.bottleneck_changed.connect(func(_id: StringName, _st: StringName) -> void:
		if visible:
			_rebuild()
	)
	EventBus.cash_changed.connect(func(_v: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.state_loaded.connect(func() -> void:
		if visible:
			_rebuild()
	)
	_rebuild()


func refresh() -> void:
	_rebuild()


func _rebuild() -> void:
	for child in list_box.get_children():
		child.queue_free()

	for mid: StringName in DISPLAY_MACHINES:
		var info: Dictionary = EconomyDB.MACHINES.get(mid, {})
		var lvl: int = GameState.get_machine_level(mid)
		var is_unbuilt: bool = lvl <= 0
		var unlockable: bool = GameState.is_machine_unlockable(mid)
		var req_id: StringName = EconomyDB.get_machine_requirement(mid)
		var req_name: String = String(EconomyDB.MACHINES.get(req_id, {}).get("name", req_id)).split(" ")[0]
		var max_lvl: int = int(info.get("max_level", 10))
		var cost: int = EconomyDB.get_machine_upgrade_cost(mid, lvl)
		var status: StringName = ProductionManager.get_machine_status(mid)
		var accent: Color = ACCENT_COLORS.get(mid, Color("#3b82f6"))

		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(158, 134)
		var border_col: Color = Color("#94a3b8") if (is_unbuilt and not unlockable) else (Color("#16a34a") if is_unbuilt else (Color("#ef4444") if status == ProductionManager.STATUS_WAREHOUSE_FULL else (Color("#f59e0b") if status == ProductionManager.STATUS_WAIT_INPUT else accent)))
		card.add_theme_stylebox_override("panel", UiTheme.card_cream(border_col, 2))
		if is_unbuilt and not unlockable:
			card.modulate = Color(0.84, 0.84, 0.84, 0.9)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(info.get("name", mid))
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", Color("#2b1e14"))
		name_lbl.clip_text = true
		vb.add_child(name_lbl)

		var lvl_lbl: Label = Label.new()
		lvl_lbl.text = "Belum Dibangun" if is_unbuilt else "Lv.%d / %d" % [lvl, max_lvl]
		lvl_lbl.add_theme_font_size_override("font_size", 11)
		lvl_lbl.add_theme_color_override("font_color", Color("#64748b") if is_unbuilt else Color("#9a3412"))
		vb.add_child(lvl_lbl)

		var rate_lbl: Label = Label.new()
		if is_unbuilt:
			rate_lbl.text = "Potensi: %.1f / min" % ProductionManager.get_machine_rate_per_min(mid, 1) if mid != &"boiler" else "Bonus: +25%% Speed"
		elif mid == &"boiler":
			rate_lbl.text = "Durasi: %.0fs" % EconomyDB.get_boiler_duration(lvl)
		else:
			rate_lbl.text = "%.1f / min" % ProductionManager.get_machine_rate_per_min(mid, lvl)
		rate_lbl.add_theme_font_size_override("font_size", 11)
		rate_lbl.add_theme_color_override("font_color", Color("#1e293b"))
		vb.add_child(rate_lbl)

		var st_lbl: Label = Label.new()
		st_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		st_lbl.add_theme_font_size_override("font_size", 10)
		if is_unbuilt:
			if unlockable:
				st_lbl.text = "Siap dibangun!"
				st_lbl.add_theme_color_override("font_color", Color("#15803d"))
			else:
				st_lbl.text = "Butuh %s" % req_name
				st_lbl.add_theme_color_override("font_color", Color("#b45309"))
		elif GameState.STATION_WORKER_MACHINES.has(mid) and not GameState.has_machine_worker(mid):
			st_lbl.text = "! Butuh Pekerja ($%d)" % EconomyDB.get_machine_worker_cost(mid, 0)
			st_lbl.add_theme_color_override("font_color", Color("#0369a1"))
		elif mid == &"boiler":
			st_lbl.text = "Steam Aktif" if GameState.boiler_timer > 0.0 else "Siap Overdrive"
			st_lbl.add_theme_color_override("font_color", Color("#ea580c"))
		elif mid == &"axe" or mid == &"truck":
			st_lbl.text = "Normal"
			st_lbl.add_theme_color_override("font_color", Color("#15803d"))
		elif status == ProductionManager.STATUS_WAREHOUSE_FULL:
			st_lbl.text = "! Gudang Penuh"
			st_lbl.add_theme_color_override("font_color", Color("#dc2626"))
		elif status == ProductionManager.STATUS_WAIT_INPUT:
			st_lbl.text = "! Input Kosong"
			st_lbl.add_theme_color_override("font_color", Color("#b45309"))
		else:
			st_lbl.text = "● Berjalan"
			st_lbl.add_theme_color_override("font_color", Color("#15803d"))
		vb.add_child(st_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 11)
		var target_id: StringName = mid
		if is_unbuilt:
			if not unlockable:
				btn.text = "Terkunci"
				UiTheme.style_button(btn, Color("#94a3b8"))
			else:
				btn.text = "Bangun ($%d)" % cost
				UiTheme.style_button(btn, Color("#16a34a") if GameState.cash >= cost else Color("#d6c6a8"), Color.WHITE if GameState.cash >= cost else Color("#1f2937"))
		elif lvl >= max_lvl:
			btn.text = "MAX (Info)"
			UiTheme.style_button(btn, Color("#d6c6a8"), Color("#1f2937"))
		else:
			btn.text = "Upgrade ($%d)" % cost
			UiTheme.style_button(btn, Color("#eab308") if GameState.cash >= cost else Color("#d6c6a8"), Color("#1f2937"))
		btn.pressed.connect(func() -> void: upgrade_requested.emit(target_id))
		vb.add_child(btn)

		list_box.add_child(card)
