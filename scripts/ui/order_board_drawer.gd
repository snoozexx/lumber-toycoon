extends PanelContainer

## Live 3-slot Contract Order Board + Zero-Waste quick press actions (Fase 4).

signal close_requested()
signal order_claimed(reward_cash: int, reward_rep: int)

@onready var orders_box: HBoxContainer = $VBox/Content/OrdersBox
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var eco_status_label: Label = $VBox/Header/EcoStatusLabel
@onready var hold_toggle: CheckButton = $VBox/Header/HoldToggle
@onready var briquette_btn: Button = $VBox/Content/ZeroWasteBox/BriquetteBtn
@onready var mdf_btn: Button = $VBox/Content/ZeroWasteBox/MdfBtn
@onready var steam_btn: Button = $VBox/Content/ZeroWasteBox/SteamBtn
@onready var waste_info_label: Label = $VBox/Content/ZeroWasteBox/WasteInfoLabel

var _timer_labels: Array[Label] = []


func _ready() -> void:
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	hold_toggle.button_pressed = GameState.hold_for_orders
	hold_toggle.toggled.connect(func(pressed: bool) -> void:
		GameState.hold_for_orders = pressed
		EventBus.toast_requested.emit(
			"Stok ditahan untuk kontrak" if pressed else "Semua produk langsung dijual truk",
			Color("#60a5fa")
		)
	)
	briquette_btn.pressed.connect(func() -> void:
		if GameState.press_briquette():
			EventBus.toast_requested.emit("1 Briket Kayu selesai dicetak!", Color("#fbbf24"))
		else:
			EventBus.toast_requested.emit("Butuh %d Kulit Kayu!" % EconomyDB.BRIQUETTE_BARK_COST, Color("#f87171"))
	)
	mdf_btn.pressed.connect(func() -> void:
		if GameState.press_mdf():
			EventBus.toast_requested.emit("1 Papan MDF selesai dipress!", Color("#a78bfa"))
		else:
			EventBus.toast_requested.emit("Butuh %d Serbuk Gergaji!" % EconomyDB.MDF_SAWDUST_COST, Color("#f87171"))
	)
	steam_btn.pressed.connect(func() -> void:
		if not GameState.activate_boiler_boost():
			EventBus.toast_requested.emit("Butuh %d Kulit Kayu!" % EconomyDB.BOILER_BARK_COST, Color("#fbbf24"))
	)

	EventBus.orders_updated.connect(_rebuild)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.eco_status_changed.connect(func(_r: float, _c: bool) -> void:
		if visible:
			_rebuild()
	)
	EventBus.boiler_boost_changed.connect(func(_a: bool, _rem: float, _d: float) -> void:
		if visible:
			_refresh_waste_box()
	)
	EventBus.state_loaded.connect(_rebuild)
	_rebuild()


func _process(_delta: float) -> void:
	if not visible:
		return
	for i in range(mini(_timer_labels.size(), GameState.active_orders.size())):
		var lbl: Label = _timer_labels[i]
		var order: Dictionary = GameState.active_orders[i]
		if bool(order.get("is_rush", false)) and is_instance_valid(lbl):
			lbl.text = "RUSH +40%%  •  %.0fs" % float(order.get("time_remaining", 0.0))


func refresh() -> void:
	_rebuild()


func _rebuild() -> void:
	for child in orders_box.get_children():
		child.queue_free()
	_timer_labels.clear()

	if GameState.eco_certified:
		eco_status_label.text = "ECO Certified +20% aktif!"
		eco_status_label.modulate = Color("#4ade80")
	else:
		eco_status_label.text = "ECO: <80% pohon hidup"
		eco_status_label.modulate = Color("#fbbf24")

	for i in range(GameState.active_orders.size()):
		var order: Dictionary = GameState.active_orders[i]
		var item_id: StringName = StringName(String(order.get("item_id", "crate")))
		var qty: int = int(order.get("qty", 1))
		var have: int = GameState.get_item_count(item_id)
		var is_ready: bool = have >= qty
		var is_rush: bool = bool(order.get("is_rush", false))
		var kind: String = String(order.get("kind", "rush" if is_rush else "standard"))
		var is_toy: bool = item_id == &"toy_truck" or item_id == &"toy_train"
		var final_cash: int = int(round(float(order.get("reward_cash", 10)) * GameState.get_sell_multiplier(true, is_toy)))
		var reward_rep: int = int(order.get("reward_rep", 2))

		var border_col: Color = Color("#4ade80") if is_ready else (Color("#f59e0b") if is_rush else (Color("#a78bfa") if kind == "bulk" else Color("#3b82f6")))
		var card: PanelContainer = _make_card(border_col)
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var badge: Label = Label.new()
		if is_rush:
			badge.text = "RUSH +40%%  •  %.0fs" % float(order.get("time_remaining", 0.0))
			badge.add_theme_color_override("font_color", Color("#fbbf24"))
		elif kind == "bulk":
			badge.text = "ECO BULK"
			badge.add_theme_color_override("font_color", Color("#c4b5fd"))
		else:
			badge.text = "STANDAR"
			badge.add_theme_color_override("font_color", Color("#60a5fa"))
		badge.add_theme_font_size_override("font_size", 10)
		vbox.add_child(badge)
		_timer_labels.append(badge)

		var top: HBoxContainer = HBoxContainer.new()
		vbox.add_child(top)
		var icon: TextureRect = TextureRect.new()
		var sp: String = EconomyDB.get_item_sprite(item_id)
		if ResourceLoader.exists(sp):
			icon.texture = load(sp) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(36, 36)
		top.add_child(icon)

		var nv: VBoxContainer = VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nv)
		var nm: Label = Label.new()
		nm.text = "%dx %s" % [qty, EconomyDB.get_item_name(item_id)]
		nm.add_theme_font_size_override("font_size", 12)
		nv.add_child(nm)
		var rw: Label = Label.new()
		rw.text = "+$%d  •  ★%d" % [final_cash, reward_rep]
		rw.add_theme_font_size_override("font_size", 11)
		rw.add_theme_color_override("font_color", Color("#4ade80"))
		nv.add_child(rw)

		var bar: ProgressBar = ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 7)
		bar.value = clampf((float(have) / float(maxi(1, qty))) * 100.0, 0.0, 100.0)
		vbox.add_child(bar)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = "Kirim (%d/%d)" % [mini(have, qty), qty] if is_ready else "Stok %d/%d" % [have, qty]
		btn.disabled = not is_ready
		btn.add_theme_font_size_override("font_size", 11)
		var idx: int = i
		btn.pressed.connect(func() -> void:
			if GameState.complete_order(idx):
				order_claimed.emit(final_cash, reward_rep)
		)
		vbox.add_child(btn)

		orders_box.add_child(card)

	_refresh_waste_box()


func _refresh_waste_box() -> void:
	var bark: int = GameState.get_item_count(&"bark")
	var sawdust: int = GameState.get_item_count(&"sawdust")
	var briq: int = GameState.get_item_count(&"briquette")
	var mdf: int = GameState.get_item_count(&"mdf")
	waste_info_label.text = "Kulit %d • Serbuk %d • Briket %d • MDF %d" % [bark, sawdust, briq, mdf]
	briquette_btn.text = "Press Briket (3 Kulit → 1)"
	briquette_btn.disabled = bark < EconomyDB.BRIQUETTE_BARK_COST
	mdf_btn.text = "Press MDF (4 Serbuk → 1)"
	mdf_btn.disabled = sawdust < EconomyDB.MDF_SAWDUST_COST
	if GameState.boiler_timer > 0.0:
		steam_btn.text = "Steam Aktif (%.0fs)" % GameState.boiler_timer
		steam_btn.disabled = true
	else:
		steam_btn.text = "Boiler Overdrive (3 Kulit)"
		steam_btn.disabled = bark < EconomyDB.BOILER_BARK_COST


func _make_card(border_color: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(215, 134)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.16, 0.21, 0.96)
	sb.border_color = border_color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 10.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	return p
