extends PanelContainer

## Multi-purpose Lumber Inc bottom drawer for:
## - "machines": Upgrade all 8 stations
## - "workers": Hire/upgrade Lumberjack, Forklift (Carrier), Forester
## - "forest": Wood zones (Pine/Oak/Teak) & quick sell raw materials
## - "orders": Clean placeholder notice (filled with 3 contracts in Fase 4)

signal close_requested()

@onready var title_label: Label = $VBox/Header/TitleLabel
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox

var current_mode: StringName = &"machines"


func _ready() -> void:
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	EventBus.cash_changed.connect(func(_v: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.machine_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.zone_unlocked.connect(func(_z: StringName) -> void:
		if visible:
			_rebuild()
	)
	EventBus.active_wood_tier_changed.connect(func(_t: StringName) -> void:
		if visible:
			_rebuild()
	)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void:
		if visible and current_mode == &"forest":
			_rebuild()
	)
	EventBus.lifetime_earned_changed.connect(func(_v: int) -> void:
		if visible and current_mode == &"forest":
			_rebuild()
	)
	EventBus.reputation_changed.connect(func(_v: int) -> void:
		if visible and current_mode == &"forest":
			_rebuild()
	)


func open_mode(mode: StringName) -> void:
	current_mode = mode
	visible = true
	_rebuild()


func _rebuild() -> void:
	for child in list_box.get_children():
		child.queue_free()

	match current_mode:
		&"machines":
			title_label.text = "Upgrade Mesin & Peralatan"
			_build_machines()
		&"workers":
			title_label.text = "Pekerja & Forklift Otomatis"
			_build_workers()
		&"forest":
			title_label.text = "Zona Hutan & Jual Cepat Bahan"
			_build_forest()
		&"orders":
			title_label.text = "Order Board (Kontrak Pesanan)"
			_build_orders_placeholder()


func _build_machines() -> void:
	for mid: StringName in EconomyDB.MACHINE_ORDER:
		var info: Dictionary = EconomyDB.MACHINES[mid]
		var lvl: int = GameState.get_machine_level(mid)
		var max_lvl: int = int(info.get("max_level", 10))
		var cost: int = EconomyDB.get_machine_upgrade_cost(mid, lvl)
		var time_now: float = EconomyDB.get_machine_process_time(mid, lvl)

		var card: PanelContainer = _make_card(Color("#3b82f6") if lvl > 1 else Color("#475569"))
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(info.get("name", mid))
		name_lbl.add_theme_font_size_override("font_size", 12)
		vbox.add_child(name_lbl)

		var lvl_lbl: Label = Label.new()
		lvl_lbl.text = "Level %d / %d" % [lvl, max_lvl]
		lvl_lbl.add_theme_font_size_override("font_size", 11)
		lvl_lbl.add_theme_color_override("font_color", Color("#fbbf24"))
		vbox.add_child(lvl_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = "Siklus: %.1fs" % time_now if mid != &"boiler" else "Durasi: %.0fs" % EconomyDB.get_boiler_duration(lvl)
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(desc_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if lvl >= max_lvl:
			btn.text = "MAX"
			btn.disabled = true
		else:
			btn.text = "Upgrade ($%d)" % cost
			btn.disabled = GameState.cash < cost
			var target: StringName = mid
			btn.pressed.connect(func() -> void: GameState.upgrade_machine(target))
		btn.add_theme_font_size_override("font_size", 11)
		vbox.add_child(btn)

		list_box.add_child(card)


func _build_workers() -> void:
	var desc_map: Dictionary = {
		&"lumberjack": "Menebang pohon otomatis",
		&"carrier": "Forklift 3D (+12% speed/lv)",
		&"forester": "Tanam bibit (+35% tumbuh/lv)"
	}
	for wid: StringName in EconomyDB.WORKER_ORDER:
		var info: Dictionary = EconomyDB.WORKERS[wid]
		var lvl: int = GameState.get_worker_level(wid)
		var max_lvl: int = int(info.get("max_level", 8))
		var cost: int = EconomyDB.get_worker_hire_cost(wid, lvl)

		var card: PanelContainer = _make_card(Color("#22c55e") if lvl > 0 else Color("#475569"))
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var top: HBoxContainer = HBoxContainer.new()
		vbox.add_child(top)
		var icon: TextureRect = TextureRect.new()
		var sp: String = String(info.get("sprite", ""))
		if ResourceLoader.exists(sp):
			icon.texture = load(sp) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(36, 36)
		top.add_child(icon)

		var nv: VBoxContainer = VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nv)
		var name_lbl: Label = Label.new()
		name_lbl.text = String(info.get("name", wid))
		name_lbl.add_theme_font_size_override("font_size", 12)
		nv.add_child(name_lbl)

		var lvl_lbl: Label = Label.new()
		lvl_lbl.text = "Belum direkrut" if lvl == 0 else "Level %d / %d" % [lvl, max_lvl]
		lvl_lbl.add_theme_font_size_override("font_size", 11)
		lvl_lbl.add_theme_color_override("font_color", Color("#4ade80") if lvl > 0 else Color("#94a3b8"))
		nv.add_child(lvl_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = String(desc_map.get(wid, ""))
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(desc_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if lvl >= max_lvl:
			btn.text = "MAX"
			btn.disabled = true
		else:
			btn.text = ("Rekrut ($%d)" if lvl == 0 else "Upgrade ($%d)") % cost
			btn.disabled = GameState.cash < cost
			var target: StringName = wid
			btn.pressed.connect(func() -> void: GameState.upgrade_worker(target))
		btn.add_theme_font_size_override("font_size", 11)
		vbox.add_child(btn)

		list_box.add_child(card)


func _build_forest() -> void:
	for zid: StringName in EconomyDB.WOOD_TIER_ORDER:
		var info: Dictionary = EconomyDB.WOOD_TIERS[zid]
		var unlocked: bool = GameState.unlocked_zones.has(zid)
		var is_active: bool = GameState.active_wood_tier == zid
		var cost: int = int(info.get("unlock_cost", 0))
		var min_rep: int = int(info.get("min_rep", 0))

		var card: PanelContainer = _make_card(Color("#4ade80") if is_active else Color("#475569"))
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var nl: Label = Label.new()
		nl.text = String(info.get("name", zid))
		nl.add_theme_font_size_override("font_size", 13)
		vbox.add_child(nl)

		var dl: Label = Label.new()
		dl.text = "Nilai jual: %.1f×\nTumbuh: %.0fs" % [float(info.get("multiplier", 1.0)), float(info.get("grow_time", 8.0))]
		dl.add_theme_font_size_override("font_size", 11)
		dl.add_theme_color_override("font_color", Color("#cbd5e1"))
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(dl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var target: StringName = zid
		if is_active:
			btn.text = "AKTIF"
			btn.disabled = true
		elif unlocked:
			btn.text = "Pilih Zona"
			btn.pressed.connect(func() -> void: GameState.unlock_wood_zone(target))
		else:
			btn.text = "Buka $%d (★%d)" % [cost, min_rep]
			btn.disabled = GameState.cash < cost or GameState.reputation < min_rep
			btn.pressed.connect(func() -> void: GameState.unlock_wood_zone(target))
		btn.add_theme_font_size_override("font_size", 11)
		vbox.add_child(btn)
		list_box.add_child(card)

	# Quick sell card (anti-stuck cash)
	var sell_card: PanelContainer = _make_card(Color("#f59e0b"))
	sell_card.custom_minimum_size = Vector2(210, 128)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 5)
	sell_card.add_child(sv)
	var st: Label = Label.new()
	st.text = "Jual Cepat Bahan"
	st.add_theme_font_size_override("font_size", 13)
	sv.add_child(st)

	var sell_items: Array[StringName] = [&"raw_log", &"smooth_plank", &"bark"]
	for sid: StringName in sell_items:
		var have: int = GameState.get_item_count(sid)
		var b: Button = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = "Jual %s (%d) • +$%d" % [EconomyDB.get_item_name(sid), have, GameState.get_item_sell_price(sid)]
		b.disabled = have <= 0
		b.add_theme_font_size_override("font_size", 10)
		var s_target: StringName = sid
		b.pressed.connect(func() -> void: GameState.sell_item(s_target, 1))
		sv.add_child(b)
	list_box.add_child(sell_card)

	# Prestige / Factory Expansion Card
	var p_card: PanelContainer = _make_card(Color("#facc15"))
	p_card.custom_minimum_size = Vector2(228, 128)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	p_card.add_child(pv)

	var pt: Label = Label.new()
	pt.text = "Ekspansi Cabang #%d" % (GameState.prestige_count + 1)
	pt.add_theme_font_size_override("font_size", 13)
	pt.add_theme_color_override("font_color", Color("#facc15"))
	pv.add_child(pt)

	var bonus_pct: int = int(GameState.prestige_count * EconomyDB.PRESTIGE_BONUS_PER_LEVEL * 100.0)
	var pi: Label = Label.new()
	pi.text = "Bonus saat ini: +%d%%\nSyarat: $%d/%d • ★%d/%d" % [
		bonus_pct,
		GameState.lifetime_earned,
		EconomyDB.PRESTIGE_MIN_LIFETIME,
		GameState.reputation,
		EconomyDB.PRESTIGE_MIN_REP
	]
	pi.add_theme_font_size_override("font_size", 10)
	pi.add_theme_color_override("font_color", Color("#cbd5e1"))
	pi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(pi)

	var pbtn: Button = Button.new()
	pbtn.focus_mode = Control.FOCUS_NONE
	pbtn.text = "Ekspansi (+50% permanen)"
	pbtn.disabled = not GameState.can_prestige()
	pbtn.add_theme_font_size_override("font_size", 11)
	pbtn.pressed.connect(func() -> void: GameState.do_prestige())
	pv.add_child(pbtn)
	list_box.add_child(p_card)


func _build_orders_placeholder() -> void:
	var card: PanelContainer = _make_card(Color("#38bdf8"))
	card.custom_minimum_size = Vector2(420, 118)
	var lbl: Label = Label.new()
	lbl.text = "Order Board 3 slot kontrak (Standard, Rush +40%, Bulk Eco)\nakan diaktifkan penuh pada Fase 4.\nSementara itu, produk jadi otomatis diangkut Truk di Loading Dock!"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	card.add_child(lbl)
	list_box.add_child(card)


func _make_card(border_color: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(168, 128)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.16, 0.21, 0.96)
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 10.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	return p
