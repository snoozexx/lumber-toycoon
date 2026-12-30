extends PanelContainer

## Warehouse Inventory Panel (Fase B): shows live storage capacity, full warnings,
## upgrade storage button, and quick sell actions per item.

signal close_requested()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var cap_label: Label = $VBox/Header/CapLabel
@onready var cap_bar: ProgressBar = $VBox/CapBar
@onready var yard_upgrade_btn: Button = $VBox/Header/YardUpgradeBtn
@onready var upgrade_btn: Button = $VBox/Header/UpgradeBtn
@onready var close_btn: Button = $VBox/Header/CloseBtn
@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox

const DISPLAY_ITEMS: Array[StringName] = [
	&"raw_log", &"debarked_log", &"rough_plank", &"smooth_plank",
	&"bark", &"sawdust", &"briquette", &"mdf",
	&"plank_pack", &"crate", &"chair", &"toy_truck", &"desk", &"toy_train", &"cabinet", &"cabin_kit"
]


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_warm_drawer())
	UiTheme.style_button(close_btn, Color("#64748b"))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	yard_upgrade_btn.pressed.connect(func() -> void:
		if not GameState.upgrade_log_yard():
			EventBus.toast_requested.emit("Uang belum cukup / kapasitas sudah MAX (15)!", Color("#fbbf24"))
		_refresh_header()
	)
	upgrade_btn.pressed.connect(func() -> void:
		if not ProductionManager.upgrade_warehouse():
			EventBus.toast_requested.emit("Uang belum cukup untuk upgrade gudang!", Color("#f87171"))
		_rebuild()
	)
	EventBus.log_yard_upgraded.connect(func(_l: int, _c: int) -> void:
		if visible:
			_refresh_header()
	)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.warehouse_changed.connect(func(_u: int, _cap: int) -> void:
		if visible:
			_rebuild()
	)
	EventBus.cash_changed.connect(func(_v: int) -> void:
		if visible:
			_refresh_header()
	)
	_rebuild()


func refresh() -> void:
	_rebuild()


func _refresh_header() -> void:
	var used: int = ProductionManager.get_warehouse_used()
	var cap: int = ProductionManager.get_warehouse_capacity()
	var ratio: float = ProductionManager.get_warehouse_fill_ratio()
	var cost: int = EconomyDB.get_warehouse_upgrade_cost(GameState.warehouse_level)

	var status_tag: String = "PENUH!" if used >= cap else ("Hampir Penuh" if ratio >= 0.8 else "Normal")
	cap_label.text = "Gudang Lv.%d: %d / %d (%s)" % [GameState.warehouse_level, used, cap, status_tag]
	cap_bar.value = ratio * 100.0
	var fill_col: Color = Color("#ef4444") if ratio >= 0.92 else (Color("#f59e0b") if ratio >= 0.75 else Color("#22c55e"))
	UiTheme.style_progress(cap_bar, fill_col)

	upgrade_btn.text = "+%d Slot ($%d)" % [EconomyDB.WAREHOUSE_CAPACITY_PER_LEVEL, cost]
	upgrade_btn.disabled = GameState.cash < cost
	UiTheme.style_button(upgrade_btn, Color("#eab308"), Color("#1f2937"))

	var y_cap: int = GameState.get_log_yard_capacity()
	if GameState.log_yard_level >= EconomyDB.LOG_YARD_CAPS.size():
		yard_upgrade_btn.text = "Tumpukan Jalan MAX (%d)" % y_cap
		yard_upgrade_btn.disabled = true
		UiTheme.style_button(yard_upgrade_btn, Color("#94a3b8"))
	else:
		var y_next: int = EconomyDB.get_log_yard_capacity(GameState.log_yard_level + 1)
		var y_cost: int = EconomyDB.get_log_yard_upgrade_cost(GameState.log_yard_level)
		yard_upgrade_btn.text = "Jalan %d→%d ($%d)" % [y_cap, y_next, y_cost]
		yard_upgrade_btn.disabled = GameState.cash < y_cost
		UiTheme.style_button(yard_upgrade_btn, Color("#16a34a"))


func _rebuild() -> void:
	_refresh_header()
	for child in list_box.get_children():
		child.queue_free()

	for item_id: StringName in DISPLAY_ITEMS:
		var qty: int = GameState.get_item_count(item_id)
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(126, 118)
		card.add_theme_stylebox_override("panel", UiTheme.card_cream(Color("#4ade80") if qty > 0 else Color("#cbb28e"), 1))

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var icon: TextureRect = TextureRect.new()
		var sp: String = EconomyDB.get_item_sprite(item_id)
		if ResourceLoader.exists(sp):
			icon.texture = load(sp) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(32, 32)
		vb.add_child(icon)

		var nm: Label = Label.new()
		nm.text = EconomyDB.get_item_name(item_id)
		nm.add_theme_font_size_override("font_size", 11)
		nm.add_theme_color_override("font_color", Color("#2b1e14"))
		nm.clip_text = true
		vb.add_child(nm)

		var ct: Label = Label.new()
		ct.text = "Stok: %d  ($%d)" % [qty, GameState.get_item_sell_price(item_id)]
		ct.add_theme_font_size_override("font_size", 10)
		ct.add_theme_color_override("font_color", Color("#5c4430"))
		vb.add_child(ct)

		var sell_btn: Button = Button.new()
		sell_btn.focus_mode = Control.FOCUS_NONE
		sell_btn.text = "Jual Semua" if qty > 1 else "Jual"
		sell_btn.disabled = qty <= 0
		sell_btn.add_theme_font_size_override("font_size", 10)
		UiTheme.style_button(sell_btn, Color("#22c55e"))
		var target_id: StringName = item_id
		sell_btn.pressed.connect(func() -> void:
			var count: int = GameState.get_item_count(target_id)
			if count > 0:
				var earned: int = GameState.sell_item(target_id, count)
				EventBus.toast_requested.emit("Terjual %d %s (+$%d)" % [count, EconomyDB.get_item_name(target_id), earned], Color("#4ade80"))
		)
		vb.add_child(sell_btn)
		list_box.add_child(card)
