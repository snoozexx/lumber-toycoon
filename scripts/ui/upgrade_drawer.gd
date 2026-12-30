extends PanelContainer

## Warm cozy drawer supporting:
## - "workers": 5 Worker roles (Logger, Operator, Transporter, Warehouse Worker, Forester)
## - "managers": 6 Division Manager Cards (Cash + free Gems, auto-claim orders at Logistics Lv.3)
## - "forest" / "expansion": Era Progression, Profit Bonus, Wood Zones, Quick Sell, Prestige
## - "machines": Fallback machine list if opened directly

signal close_requested()
signal machine_upgrade_requested(machine_id: StringName)

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var title_label: Label = $VBox/Header/TitleLabel
@onready var workers_tab_btn: Button = $VBox/Header/WorkersTabBtn
@onready var managers_tab_btn: Button = $VBox/Header/ManagersTabBtn
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox

var current_mode: StringName = &"workers"


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_warm_drawer())
	UiTheme.style_button(close_btn, Color("#64748b"))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	workers_tab_btn.pressed.connect(func() -> void: open_mode(&"workers"))
	managers_tab_btn.pressed.connect(func() -> void: open_mode(&"managers"))

	EventBus.cash_changed.connect(func(_v: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.gems_changed.connect(func(_v: int) -> void:
		if visible and current_mode == &"managers":
			_rebuild()
	)
	EventBus.machine_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible and current_mode == &"machines":
			_rebuild()
	)
	EventBus.worker_upgraded.connect(func(_id: StringName, _l: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.manager_upgraded.connect(func(_id: StringName, _l: int) -> void:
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
		if visible and _is_expansion_mode():
			_rebuild()
	)
	EventBus.lifetime_earned_changed.connect(func(_v: int) -> void:
		if visible and _is_expansion_mode():
			_rebuild()
	)
	EventBus.reputation_changed.connect(func(_v: int) -> void:
		if visible and _is_expansion_mode():
			_rebuild()
	)
	EventBus.era_changed.connect(func(_e: StringName) -> void:
		if visible:
			_rebuild()
	)


func open_mode(mode: StringName) -> void:
	current_mode = mode
	visible = true
	_rebuild()


func _is_expansion_mode() -> bool:
	return current_mode == &"forest" or current_mode == &"expansion"


func _rebuild() -> void:
	for child in list_box.get_children():
		child.queue_free()

	var is_team_mode: bool = current_mode == &"workers" or current_mode == &"managers"
	workers_tab_btn.visible = is_team_mode
	managers_tab_btn.visible = is_team_mode
	if is_team_mode:
		UiTheme.style_button(workers_tab_btn, Color("#16a34a") if current_mode == &"workers" else Color("#d6c6a8"), Color.WHITE if current_mode == &"workers" else Color("#2b1e14"))
		UiTheme.style_button(managers_tab_btn, Color("#7c3aed") if current_mode == &"managers" else Color("#d6c6a8"), Color.WHITE if current_mode == &"managers" else Color("#2b1e14"))

	match current_mode:
		&"workers":
			title_label.text = "Tim Pabrik — 5 Peran Pekerja"
			_build_workers()
		&"managers":
			title_label.text = "Tim Pabrik — Kartu Manager"
			_build_managers()
		&"forest", &"expansion":
			title_label.text = "Ekspansi, Era & Zona Hutan"
			_build_expansion()
		&"machines":
			title_label.text = "Upgrade Mesin & Peralatan"
			_build_machines()


func _build_workers() -> void:
	for wid: StringName in EconomyDB.WORKER_ORDER:
		var info: Dictionary = EconomyDB.WORKERS.get(wid, {})
		var lvl: int = GameState.get_worker_level(wid)
		var max_lvl: int = int(info.get("max_level", 8))
		var cost: int = EconomyDB.get_worker_hire_cost(wid, lvl)

		var card: PanelContainer = _make_card(Color("#16a34a") if lvl > 0 else Color("#c8a97e"), 198.0)
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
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
		name_lbl.add_theme_color_override("font_color", Color("#2b1e14"))
		name_lbl.clip_text = true
		nv.add_child(name_lbl)

		var lvl_lbl: Label = Label.new()
		lvl_lbl.text = "Belum direkrut" if lvl == 0 else "Level %d / %d" % [lvl, max_lvl]
		lvl_lbl.add_theme_font_size_override("font_size", 11)
		lvl_lbl.add_theme_color_override("font_color", Color("#15803d") if lvl > 0 else Color("#64748b"))
		nv.add_child(lvl_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = String(info.get("role_desc", ""))
		desc_lbl.add_theme_font_size_override("font_size", 10)
		desc_lbl.add_theme_color_override("font_color", Color("#5c4430"))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(desc_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 11)
		if lvl >= max_lvl:
			btn.text = "LEVEL MAX"
			btn.disabled = true
			UiTheme.style_button(btn, Color("#94a3b8"))
		else:
			btn.text = ("Rekrut ($%d)" if lvl == 0 else "Upgrade ($%d)") % cost
			btn.disabled = GameState.cash < cost
			UiTheme.style_button(btn, Color("#16a34a"))
			var target: StringName = wid
			btn.pressed.connect(func() -> void: GameState.upgrade_worker(target))
		vbox.add_child(btn)

		list_box.add_child(card)


func _build_managers() -> void:
	for mid: StringName in EconomyDB.MANAGER_ORDER:
		var info: Dictionary = EconomyDB.MANAGERS.get(mid, {})
		var lvl: int = WorkerManager.get_manager_level(mid)
		var max_lvl: int = int(info.get("max_level", 5))
		var cash_cost: int = EconomyDB.get_manager_cash_cost(mid, lvl)
		var gem_cost: int = EconomyDB.get_manager_gem_cost(mid, lvl)
		var per_pct: int = int(round(float(info.get("speed_bonus_per_level", 0.3)) * 100.0))

		var card: PanelContainer = _make_card(Color("#7c3aed") if lvl > 0 else Color("#c8a97e"), 208.0)
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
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
		name_lbl.text = String(info.get("name", mid))
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", Color("#2b1e14"))
		name_lbl.clip_text = true
		nv.add_child(name_lbl)

		var div_lbl: Label = Label.new()
		div_lbl.text = "%s • Lv.%d/%d" % [String(info.get("division", "")), lvl, max_lvl]
		div_lbl.add_theme_font_size_override("font_size", 10)
		div_lbl.add_theme_color_override("font_color", Color("#6d28d9"))
		nv.add_child(div_lbl)

		var bonus_lbl: Label = Label.new()
		var perk: String = "Speed +%d%% / lv (+%d%%)" % [per_pct, per_pct * lvl]
		if mid == &"logistics":
			perk += "\nLv.3: Auto-Kirim Pesanan!"
		elif mid != &"forest" and not GameState.is_machine_built(mid):
			perk += "\n(Mesin belum dibangun)"
		bonus_lbl.text = perk
		bonus_lbl.add_theme_font_size_override("font_size", 10)
		bonus_lbl.add_theme_color_override("font_color", Color("#5c4430"))
		bonus_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		bonus_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(bonus_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 10)
		if lvl >= max_lvl:
			btn.text = "LEVEL MAX"
			btn.disabled = true
			UiTheme.style_button(btn, Color("#94a3b8"))
		else:
			btn.text = ("Rekrut " if lvl == 0 else "Lv Up ") + "($%d • %d Gem)" % [cash_cost, gem_cost]
			btn.disabled = GameState.cash < cash_cost or GameState.gems < gem_cost
			UiTheme.style_button(btn, Color("#7c3aed"))
			var target: StringName = mid
			btn.pressed.connect(func() -> void: WorkerManager.upgrade_manager(target))
		vbox.add_child(btn)

		list_box.add_child(card)


func _build_expansion() -> void:
	# 1) Era Progression Card
	var era_card: PanelContainer = _make_card(Color("#eab308"), 226.0)
	var ev: VBoxContainer = VBoxContainer.new()
	ev.add_theme_constant_override("separation", 4)
	era_card.add_child(ev)

	var era_info: Dictionary = EconomyDB.ERAS.get(GameState.current_era, EconomyDB.ERAS[&"early"])
	var et: Label = Label.new()
	et.text = "Era: %s" % String(era_info.get("name", "Early Game"))
	et.add_theme_font_size_override("font_size", 13)
	et.add_theme_color_override("font_color", Color("#9a3412"))
	ev.add_child(et)

	var cur_idx: int = EconomyDB.ERA_ORDER.find(GameState.current_era)
	var el: Label = Label.new()
	el.size_flags_vertical = Control.SIZE_EXPAND_FILL
	el.add_theme_font_size_override("font_size", 10)
	el.add_theme_color_override("font_color", Color("#5c4430"))
	el.autowrap_mode = TextServer.AUTOWRAP_WORD
	if cur_idx < EconomyDB.ERA_ORDER.size() - 1:
		var next_id: StringName = EconomyDB.ERA_ORDER[cur_idx + 1]
		var ni: Dictionary = EconomyDB.ERAS[next_id]
		el.text = "Berikutnya: %s\nSyarat: $%d/%d • ★%d/%d\nHadiah: +$%d • +%d Gem" % [
			String(ni.get("name", next_id)),
			GameState.lifetime_earned,
			int(ni.get("min_lifetime", 0)),
			GameState.reputation,
			int(ni.get("min_rep", 0)),
			int(ni.get("reward_cash", 0)),
			int(ni.get("reward_gems", 0))
		]
		var bar: ProgressBar = ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		var p_cash: float = clampf(float(GameState.lifetime_earned) / float(maxi(1, int(ni.get("min_lifetime", 1)))), 0.0, 1.0)
		var p_rep: float = clampf(float(GameState.reputation) / float(maxi(1, int(ni.get("min_rep", 1)))), 0.0, 1.0)
		bar.value = (p_cash + p_rep) * 50.0
		UiTheme.style_progress(bar, Color("#eab308"))
		ev.add_child(el)
		ev.add_child(bar)
	else:
		el.text = "Puncak Industri Tercapai!\nLakukan Ekspansi Cabang untuk bonus jual permanen!"
		ev.add_child(el)
	list_box.add_child(era_card)

	# 2) Profit Bonus Upgrade Card (6th upgrade dimension)
	var prof_cost: int = EconomyDB.get_profit_bonus_cost(GameState.profit_bonus_level)
	var prof_pct: int = int(round(float(GameState.profit_bonus_level - 1) * EconomyDB.PROFIT_BONUS_PER_LEVEL * 100.0))
	var prof_card: PanelContainer = _make_card(Color("#16a34a"), 190.0)
	var prv: VBoxContainer = VBoxContainer.new()
	prv.add_theme_constant_override("separation", 5)
	prof_card.add_child(prv)
	var prt: Label = Label.new()
	prt.text = "Profit Bonus Lv.%d" % GameState.profit_bonus_level
	prt.add_theme_font_size_override("font_size", 13)
	prt.add_theme_color_override("font_color", Color("#14532d"))
	prv.add_child(prt)
	var prd: Label = Label.new()
	prd.text = "Harga jual: +%d%% → +%d%%\nBerlaku untuk semua produk & kontrak." % [prof_pct, prof_pct + int(EconomyDB.PROFIT_BONUS_PER_LEVEL * 100.0)]
	prd.add_theme_font_size_override("font_size", 10)
	prd.add_theme_color_override("font_color", Color("#5c4430"))
	prd.autowrap_mode = TextServer.AUTOWRAP_WORD
	prd.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prv.add_child(prd)
	var prb: Button = Button.new()
	prb.focus_mode = Control.FOCUS_NONE
	prb.text = "Upgrade ($%d)" % prof_cost
	prb.disabled = GameState.cash < prof_cost
	prb.add_theme_font_size_override("font_size", 11)
	UiTheme.style_button(prb, Color("#eab308"), Color("#1f2937"))
	prb.pressed.connect(func() -> void: GameState.upgrade_profit_bonus())
	prv.add_child(prb)
	list_box.add_child(prof_card)

	# 3) Wood Zones (Pine / Oak / Teak)
	for zid: StringName in EconomyDB.WOOD_TIER_ORDER:
		var info: Dictionary = EconomyDB.WOOD_TIERS[zid]
		var unlocked: bool = GameState.unlocked_zones.has(zid)
		var is_active: bool = GameState.active_wood_tier == zid
		var cost: int = int(info.get("unlock_cost", 0))
		var min_rep: int = int(info.get("min_rep", 0))

		var card: PanelContainer = _make_card(Color("#16a34a") if is_active else Color("#c8a97e"), 168.0)
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var nl: Label = Label.new()
		nl.text = String(info.get("name", zid))
		nl.add_theme_font_size_override("font_size", 13)
		nl.add_theme_color_override("font_color", Color("#2b1e14"))
		vbox.add_child(nl)

		var dl: Label = Label.new()
		dl.text = "Nilai jual: %.1f×\nTumbuh: %.0fs" % [float(info.get("multiplier", 1.0)), float(info.get("grow_time", 8.0))]
		dl.add_theme_font_size_override("font_size", 11)
		dl.add_theme_color_override("font_color", Color("#5c4430"))
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(dl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var target: StringName = zid
		if is_active:
			btn.text = "AKTIF"
			btn.disabled = true
			UiTheme.style_button(btn, Color("#2563eb"))
		elif unlocked:
			btn.text = "Pilih Zona"
			UiTheme.style_button(btn, Color("#16a34a"))
			btn.pressed.connect(func() -> void: GameState.unlock_wood_zone(target))
		else:
			btn.text = "Buka $%d (★%d)" % [cost, min_rep]
			btn.disabled = GameState.cash < cost or GameState.reputation < min_rep
			UiTheme.style_button(btn, Color("#eab308"), Color("#1f2937"))
			btn.pressed.connect(func() -> void: GameState.unlock_wood_zone(target))
		btn.add_theme_font_size_override("font_size", 10)
		vbox.add_child(btn)
		list_box.add_child(card)

	# 4) Quick sell card
	var sell_card: PanelContainer = _make_card(Color("#f59e0b"), 210.0)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sell_card.add_child(sv)
	var st: Label = Label.new()
	st.text = "Jual Cepat Bahan"
	st.add_theme_font_size_override("font_size", 12)
	st.add_theme_color_override("font_color", Color("#78350f"))
	sv.add_child(st)
	var sell_items: Array[StringName] = [&"raw_log", &"smooth_plank", &"bark"]
	for sid: StringName in sell_items:
		var have: int = GameState.get_item_count(sid)
		var b: Button = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = "Jual %s (%d) +$%d" % [EconomyDB.get_item_name(sid), have, GameState.get_item_sell_price(sid)]
		b.disabled = have <= 0
		b.add_theme_font_size_override("font_size", 10)
		UiTheme.style_button(b, Color("#d97706"))
		var s_target: StringName = sid
		b.pressed.connect(func() -> void: GameState.sell_item(s_target, 1))
		sv.add_child(b)
	list_box.add_child(sell_card)

	# 5) Prestige / Factory Expansion Card
	var p_card: PanelContainer = _make_card(Color("#eab308"), 220.0)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	p_card.add_child(pv)
	var pt: Label = Label.new()
	pt.text = "Cabang Baru #%d" % (GameState.prestige_count + 1)
	pt.add_theme_font_size_override("font_size", 13)
	pt.add_theme_color_override("font_color", Color("#854d0e"))
	pv.add_child(pt)
	var bonus_pct: int = int(GameState.prestige_count * EconomyDB.PRESTIGE_BONUS_PER_LEVEL * 100.0)
	var pi: Label = Label.new()
	pi.text = "Bonus saat ini: +%d%%\nSyarat: $%d/%d • ★%d/%d\n(+10 Gem & +50%% jual permanen)" % [
		bonus_pct,
		GameState.lifetime_earned,
		EconomyDB.PRESTIGE_MIN_LIFETIME,
		GameState.reputation,
		EconomyDB.PRESTIGE_MIN_REP
	]
	pi.add_theme_font_size_override("font_size", 10)
	pi.add_theme_color_override("font_color", Color("#5c4430"))
	pi.autowrap_mode = TextServer.AUTOWRAP_WORD
	pi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(pi)
	var pbtn: Button = Button.new()
	pbtn.focus_mode = Control.FOCUS_NONE
	pbtn.text = "Ekspansi (+50% permanen)"
	pbtn.disabled = not GameState.can_prestige()
	pbtn.add_theme_font_size_override("font_size", 10)
	UiTheme.style_button(pbtn, Color("#eab308"), Color("#1f2937"))
	pbtn.pressed.connect(func() -> void: GameState.do_prestige())
	pv.add_child(pbtn)
	list_box.add_child(p_card)


func _build_machines() -> void:
	for mid: StringName in EconomyDB.MACHINE_ORDER:
		var info: Dictionary = EconomyDB.MACHINES[mid]
		var lvl: int = GameState.get_machine_level(mid)
		var card: PanelContainer = _make_card(Color("#3b82f6"), 162.0)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		var nl: Label = Label.new()
		nl.text = String(info.get("name", mid))
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color("#2b1e14"))
		vb.add_child(nl)
		var ll: Label = Label.new()
		ll.text = "Belum Dibangun" if lvl <= 0 else "Level %d" % lvl
		ll.add_theme_font_size_override("font_size", 11)
		ll.add_theme_color_override("font_color", Color("#64748b") if lvl <= 0 else Color("#9a3412"))
		ll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(ll)
		var btn: Button = Button.new()
		btn.text = "Bangun" if lvl <= 0 else "Detail / Upgrade"
		UiTheme.style_button(btn, Color("#16a34a") if lvl <= 0 else Color("#eab308"), Color.WHITE if lvl <= 0 else Color("#1f2937"))
		var target: StringName = mid
		btn.pressed.connect(func() -> void: machine_upgrade_requested.emit(target))
		vb.add_child(btn)
		list_box.add_child(card)


func _make_card(border_color: Color, min_width: float = 176.0) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(min_width, 134)
	p.add_theme_stylebox_override("panel", UiTheme.card_cream(border_color, 2, 12))
	return p
