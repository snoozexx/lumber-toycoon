extends PanelContainer

## Lumber Inc-style bottom drawer for selecting Workshop target product.

signal close_requested()

@onready var list_box: HBoxContainer = $VBox/Scroll/ListBox
@onready var close_btn: Button = $VBox/Header/CloseBtn


func _ready() -> void:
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

		var card: PanelContainer = _make_card(is_active, unlocked)
		card.custom_minimum_size = Vector2(158, 134)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)

		var top: HBoxContainer = HBoxContainer.new()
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
		name_lbl.clip_text = true
		info.add_child(name_lbl)

		var price_lbl: Label = Label.new()
		price_lbl.text = "$%d • T%d" % [GameState.get_item_sell_price(pid, false), int(recipe.get("tier", 1))]
		price_lbl.add_theme_font_size_override("font_size", 11)
		price_lbl.add_theme_color_override("font_color", Color("#4ade80"))
		info.add_child(price_lbl)

		var req_lbl: Label = Label.new()
		req_lbl.text = _format_inputs(recipe.get("inputs", {}))
		req_lbl.add_theme_font_size_override("font_size", 10)
		req_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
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
		elif is_active:
			btn.text = "AKTIF"
			btn.disabled = true
		else:
			btn.text = "Pilih"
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


func _make_card(is_active: bool, unlocked: bool) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if is_active:
		sb.bg_color = Color(0.16, 0.27, 0.42, 0.96)
		sb.border_color = Color("#3b82f6")
		sb.set_border_width_all(2)
	elif unlocked:
		sb.bg_color = Color(0.14, 0.16, 0.2, 0.96)
		sb.border_color = Color(0.32, 0.37, 0.45, 0.9)
		sb.set_border_width_all(1)
	else:
		sb.bg_color = Color(0.11, 0.12, 0.15, 0.85)
		sb.border_color = Color(0.24, 0.26, 0.3, 0.7)
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 10.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	return p
