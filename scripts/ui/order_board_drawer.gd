extends PanelContainer

## Live 3-slot Customer Order Board styled after PRD 3.2 warm cream cards,
## with Cash + XP + Gems rewards, progress %, reroll cooldown, and Zero-Waste quick press.

signal close_requested()
signal order_claimed(reward_cash: int, reward_rep: int)

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var orders_box: HBoxContainer = $VBox/Content/OrdersBox
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var eco_status_label: Label = $VBox/Header/EcoStatusLabel
@onready var hold_toggle: CheckButton = $VBox/Header/HoldToggle
@onready var waste_panel: PanelContainer = $VBox/Content/ZeroWastePanel
@onready var briquette_btn: Button = $VBox/Content/ZeroWastePanel/ZeroWasteBox/BriquetteBtn
@onready var mdf_btn: Button = $VBox/Content/ZeroWastePanel/ZeroWasteBox/MdfBtn
@onready var steam_btn: Button = $VBox/Content/ZeroWastePanel/ZeroWasteBox/SteamBtn
@onready var waste_info_label: Label = $VBox/Content/ZeroWastePanel/ZeroWasteBox/WasteInfoLabel

var _timer_labels: Array[Label] = []
var _reroll_buttons: Array[Button] = []


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_warm_drawer())
	waste_panel.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#c8a97e"), 2, 10))
	UiTheme.style_button(close_btn, Color("#64748b"))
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
			lbl.text = "RUSH +40%% • %.0fs" % float(order.get("time_remaining", 0.0))
	var cd: float = OrderManager.reroll_cooldown
	for rb: Button in _reroll_buttons:
		if is_instance_valid(rb):
			if cd > 0.0:
				rb.text = "Ganti (%ds)" % ceili(cd)
				rb.disabled = true
			else:
				rb.text = "Ganti"
				rb.disabled = false


func refresh() -> void:
	hold_toggle.set_pressed_no_signal(GameState.hold_for_orders)
	_rebuild()


func _rebuild() -> void:
	for child in orders_box.get_children():
		child.queue_free()
	_timer_labels.clear()
	_reroll_buttons.clear()

	if GameState.eco_certified:
		eco_status_label.text = "ECO Certified +20% aktif!"
		eco_status_label.add_theme_color_override("font_color", Color("#15803d"))
	else:
		eco_status_label.text = "ECO: <80% pohon hidup"
		eco_status_label.add_theme_color_override("font_color", Color("#b45309"))

	for i in range(GameState.active_orders.size()):
		var order: Dictionary = GameState.active_orders[i]
		var item_id: StringName = StringName(String(order.get("item_id", "crate")))
		var qty: int = int(order.get("qty", 1))
		var have: int = GameState.get_item_count(item_id)
		var is_ready: bool = have >= qty
		var pct: int = clampi(int(round((float(have) / float(maxi(1, qty))) * 100.0)), 0, 100)
		var is_rush: bool = bool(order.get("is_rush", false))
		var kind: String = String(order.get("kind", "rush" if is_rush else "standard"))
		var is_toy: bool = item_id == &"toy_truck" or item_id == &"toy_train"
		var final_cash: int = int(round(float(order.get("reward_cash", 10)) * GameState.get_sell_multiplier(true, is_toy)))
		var reward_rep: int = int(order.get("reward_rep", 2))
		var reward_xp: int = int(order.get("reward_xp", qty * 8))
		var reward_gems: int = int(order.get("reward_gems", 0))

		var border_col: Color = Color("#16a34a") if is_ready else (Color("#f59e0b") if is_rush else (Color("#8b5cf6") if kind == "bulk" else Color("#3b82f6")))
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(280, 140)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiTheme.card_cream(border_col, 2, 12))

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		# Header row: Order type + status pill
		var hdr: HBoxContainer = HBoxContainer.new()
		vbox.add_child(hdr)
		var badge: Label = Label.new()
		if is_rush:
			badge.text = "RUSH +40%% • %.0fs" % float(order.get("time_remaining", 0.0))
			badge.add_theme_color_override("font_color", Color("#b45309"))
		elif kind == "bulk":
			badge.text = "ECO BULK"
			badge.add_theme_color_override("font_color", Color("#6d28d9"))
		else:
			badge.text = "CUSTOMER ORDER"
			badge.add_theme_color_override("font_color", Color("#1d4ed8"))
		badge.add_theme_font_size_override("font_size", 10)
		badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(badge)
		_timer_labels.append(badge)

		var status_pill: Label = Label.new()
		status_pill.text = "Siap Kirim" if is_ready else "In Progress"
		status_pill.add_theme_font_size_override("font_size", 10)
		status_pill.add_theme_color_override("font_color", Color("#14532d") if is_ready else Color("#78350f"))
		var pill_sb: StyleBoxFlat = StyleBoxFlat.new()
		pill_sb.bg_color = Color("#bbf7d0") if is_ready else Color("#fde68a")
		pill_sb.set_corner_radius_all(6)
		pill_sb.content_margin_left = 6.0
		pill_sb.content_margin_right = 6.0
		pill_sb.content_margin_top = 1.0
		pill_sb.content_margin_bottom = 1.0
		status_pill.add_theme_stylebox_override("normal", pill_sb)
		hdr.add_child(status_pill)

		# Body: Big icon + progress bar + %
		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		vbox.add_child(top)
		var icon: TextureRect = TextureRect.new()
		var sp: String = EconomyDB.get_item_sprite(item_id)
		if ResourceLoader.exists(sp):
			icon.texture = load(sp) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(44, 44)
		top.add_child(icon)

		var nv: VBoxContainer = VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.add_theme_constant_override("separation", 2)
		top.add_child(nv)

		var nm: Label = Label.new()
		nm.text = "%s  (%d / %d)" % [EconomyDB.get_item_name(item_id), mini(have, qty), qty]
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", Color("#2b1e14"))
		nm.clip_text = true
		nv.add_child(nm)

		var bar_row: HBoxContainer = HBoxContainer.new()
		bar_row.add_theme_constant_override("separation", 6)
		nv.add_child(bar_row)
		var bar: ProgressBar = ProgressBar.new()
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 9)
		bar.value = float(pct)
		UiTheme.style_progress(bar, Color("#16a34a") if is_ready else Color("#22c55e"))
		bar_row.add_child(bar)

		var pct_lbl: Label = Label.new()
		pct_lbl.text = "%d%%" % pct
		pct_lbl.add_theme_font_size_override("font_size", 11)
		pct_lbl.add_theme_color_override("font_color", Color("#475569"))
		bar_row.add_child(pct_lbl)

		# Reward summary
		var rw: Label = Label.new()
		var gem_part: String = " • +%d Gem" % reward_gems if reward_gems > 0 else ""
		rw.text = "$%d • +%d XP • ★%d%s" % [final_cash, reward_xp, reward_rep, gem_part]
		rw.add_theme_font_size_override("font_size", 11)
		rw.add_theme_color_override("font_color", Color("#15803d"))
		vbox.add_child(rw)

		# Action buttons: Kirim + Ganti
		var actions: HBoxContainer = HBoxContainer.new()
		actions.add_theme_constant_override("separation", 6)
		vbox.add_child(actions)

		var send_btn: Button = Button.new()
		send_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		send_btn.focus_mode = Control.FOCUS_NONE
		send_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		send_btn.text = "Kirim Pesanan" if is_ready else "Menunggu Stok"
		send_btn.disabled = not is_ready
		send_btn.add_theme_font_size_override("font_size", 11)
		UiTheme.style_button(send_btn, Color("#16a34a"))
		var idx: int = i
		send_btn.pressed.connect(func() -> void:
			if GameState.complete_order(idx):
				order_claimed.emit(final_cash, reward_rep)
		)
		actions.add_child(send_btn)

		var reroll_btn: Button = Button.new()
		reroll_btn.focus_mode = Control.FOCUS_NONE
		reroll_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		reroll_btn.add_theme_font_size_override("font_size", 11)
		reroll_btn.text = "Ganti" if OrderManager.reroll_cooldown <= 0.0 else "Ganti (%ds)" % ceili(OrderManager.reroll_cooldown)
		reroll_btn.disabled = OrderManager.reroll_cooldown > 0.0
		UiTheme.style_button(reroll_btn, Color("#0284c7"))
		reroll_btn.pressed.connect(func() -> void: OrderManager.reroll_order(idx))
		actions.add_child(reroll_btn)
		_reroll_buttons.append(reroll_btn)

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
	UiTheme.style_button(briquette_btn, Color("#d97706"))
	if not GameState.is_machine_built(&"sawdust_press"):
		mdf_btn.text = "Press MDF (Belum Dibangun)"
		mdf_btn.disabled = true
	else:
		mdf_btn.text = "Press MDF (4 Serbuk → 1)"
		mdf_btn.disabled = sawdust < EconomyDB.MDF_SAWDUST_COST
	UiTheme.style_button(mdf_btn, Color("#7c3aed"))
	if not GameState.is_machine_built(&"boiler"):
		steam_btn.text = "Boiler (Belum Dibangun)"
		steam_btn.disabled = true
	elif GameState.boiler_timer > 0.0:
		steam_btn.text = "Steam Aktif (%.0fs)" % GameState.boiler_timer
		steam_btn.disabled = true
	else:
		steam_btn.text = "Boiler Overdrive (3 Kulit)"
		steam_btn.disabled = bark < EconomyDB.BOILER_BARK_COST
	UiTheme.style_button(steam_btn, Color("#ea580c"))
