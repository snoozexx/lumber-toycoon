extends PanelContainer

## Warm cozy drawer for selecting Workshop target product.

signal close_requested()

const UiTheme = preload("res://scripts/ui/ui_theme.gd")

@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox
@onready var close_btn: Button = $VBox/Header/CloseBtn


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.panel_warm_drawer())
	UiTheme.style_button(close_btn, Color("#64748b"))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	EventBus.active_recipe_changed.connect(func(_id: StringName) -> void: _rebuild())
	EventBus.reputation_changed.connect(func(_v: int) -> void: _rebuild())
	EventBus.zone_unlocked.connect(func(_z: StringName) -> void: _rebuild())
	EventBus.state_loaded.connect(_rebuild)
	_rebuild()


func refresh() -> void:
	_rebuild()


func _rebuild() -> void:
	for child in list_box.get_children():
		child.queue_free()

	for pid: StringName in EconomyDB.RECIPE_ORDER:
		var recipe: Dictionary = EconomyDB.get_recipe(pid)
		var unlocked: bool = EconomyDB.is_recipe_unlocked(pid, GameState.reputation, GameState.unlocked_zones)
		var is_active: bool = GameState.active_recipe == pid

		var border_col: Color = Color("#2563eb") if is_active else (Color("#c8a97e") if unlocked else Color("#94a3b8"))
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(162, 134)
		card.add_theme_stylebox_override("panel", UiTheme.card_cream(border_col, 3 if is_active else 2, 12))
		if not unlocked:
			card.modulate = Color(0.85, 0.85, 0.85, 0.88)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		vbox.add_child(top)

		var icon: TextureRect = TextureRect.new()
		var sprite_path: String = EconomyDB.get_item_sprite(pid)
		if ResourceLoader.exists(sprite_path):
			icon.texture = load(sprite_path) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(36, 36)
		top.add_child(icon)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(info)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(recipe.get("name", pid))
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", Color("#2b1e14"))
		name_lbl.clip_text = true
		info.add_child(name_lbl)

		var price_lbl: Label = Label.new()
		price_lbl.text = "$%d • T%d" % [GameState.get_item_sell_price(pid, false), int(recipe.get("tier", 1))]
		price_lbl.add_theme_font_size_override("font_size", 11)
		price_lbl.add_theme_color_override("font_color", Color("#15803d"))
		info.add_child(price_lbl)

		var req_lbl: Label = Label.new()
		req_lbl.text = _format_inputs(recipe.get("inputs", {}))
		req_lbl.add_theme_font_size_override("font_size", 10)
		req_lbl.add_theme_color_override("font_color", Color("#5c4430"))
		req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		req_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(req_lbl)

		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if not unlocked:
			var min_rep: int = int(recipe.get("min_rep", 0))
			var min_wood: String = String(recipe.get("min_wood", "pine")).capitalize()
			btn.text = "★%d • %s" % [min_rep, min_wood]
			btn.disabled = true
			UiTheme.style_button(btn, Color("#94a3b8"))
		elif is_active:
			btn.text = "AKTIF"
			btn.disabled = true
			UiTheme.style_button(btn, Color("#2563eb"))
		else:
			btn.text = "Pilih"
			UiTheme.style_button(btn, Color("#16a34a"))
			var chosen: StringName = pid
			btn.pressed.connect(func() -> void:
				GameState.set_active_recipe(chosen)
				EventBus.play_sfx.emit(&"click")
			)
		btn.add_theme_font_size_override("font_size", 11)
		vbox.add_child(btn)

		list_box.add_child(card)


func _format_inputs(inputs: Dictionary) -> String:
	var parts: Array[String] = []
	for k in inputs.keys():
		var item_name: String = EconomyDB.get_item_name(StringName(String(k)))
		parts.append("%dx %s" % [int(inputs[k]), item_name])
	return ", ".join(parts)
