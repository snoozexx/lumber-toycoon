extends Node2D

## Interactive tree node: GROWN -> (chop) -> STUMP -> SAPLING -> GROWN.
## Supports both repeated clicks and press-and-hold chopping.

enum TreeState { GROWN, STUMP, SAPLING }

signal log_harvested(origin_pos: Vector2, tier_id: StringName)
signal state_changed()

@onready var sprite: Sprite2D = $Sprite2D
@onready var progress_bar: ProgressBar = $ProgressBar
@onready var hit_button: Button = $HitButton
@onready var status_label: Label = $StatusLabel

var tree_state: TreeState = TreeState.GROWN
var chop_progress: float = 0.0
var regrow_timer: float = 0.0
var is_holding: bool = false

var _tex_grown: Texture2D
var _tex_stump: Texture2D
var _tex_sapling: Texture2D


func _ready() -> void:
	_tex_grown = load("res://assets/sprites/tree_pine.svg") as Texture2D
	_tex_stump = load("res://assets/sprites/stump.svg") as Texture2D
	_tex_sapling = load("res://assets/sprites/sapling.svg") as Texture2D

	hit_button.pressed.connect(_on_click_chop)
	hit_button.button_down.connect(func() -> void: is_holding = true)
	hit_button.button_up.connect(func() -> void: is_holding = false)
	EventBus.active_wood_tier_changed.connect(_on_wood_tier_changed)
	_refresh_visual()


func _process(delta: float) -> void:
	if tree_state == TreeState.GROWN:
		if is_holding and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var chop_time: float = EconomyDB.get_machine_process_time(&"axe", GameState.get_machine_level(&"axe"))
			_add_chop(delta / maxf(0.25, chop_time))
	else:
		var weather_info: Dictionary = EconomyDB.WEATHER_EVENTS.get(GameState.active_weather, {})
		var grow_mult: float = float(weather_info.get("grow_mult", 1.0))
		var forester_lvl: int = GameState.get_worker_level(&"forester")
		if forester_lvl > 0:
			grow_mult *= (1.0 + 0.35 * float(forester_lvl))
		regrow_timer += delta * grow_mult

		var total_grow: float = EconomyDB.get_wood_grow_time(GameState.active_wood_tier)
		progress_bar.visible = true
		progress_bar.value = clampf((regrow_timer / total_grow) * 100.0, 0.0, 100.0)

		if tree_state == TreeState.STUMP and regrow_timer >= total_grow * 0.45:
			tree_state = TreeState.SAPLING
			_refresh_visual()
			state_changed.emit()
		elif regrow_timer >= total_grow:
			tree_state = TreeState.GROWN
			regrow_timer = 0.0
			chop_progress = 0.0
			_refresh_visual()
			_play_pop_tween()
			state_changed.emit()


func is_grown() -> bool:
	return tree_state == TreeState.GROWN


func is_alive_for_eco() -> bool:
	return tree_state == TreeState.GROWN or tree_state == TreeState.SAPLING


func _on_click_chop() -> void:
	if tree_state != TreeState.GROWN:
		return
	var axe_lvl: int = GameState.get_machine_level(&"axe")
	# 3 clicks at Lv.1, faster as axe improves
	var per_click: float = clampf(0.34 + 0.08 * float(axe_lvl - 1), 0.34, 1.0)
	_add_chop(per_click)


func chop_by_worker(amount: float) -> bool:
	if tree_state != TreeState.GROWN:
		return false
	_add_chop(amount)
	return tree_state != TreeState.GROWN


func _add_chop(amount: float) -> void:
	chop_progress += amount
	_play_shake_tween()
	EventBus.play_sfx.emit(&"chop")
	progress_bar.visible = true
	progress_bar.value = clampf(chop_progress * 100.0, 0.0, 100.0)
	if chop_progress >= 1.0:
		_complete_fell()


func _complete_fell() -> void:
	tree_state = TreeState.STUMP
	chop_progress = 0.0
	regrow_timer = 0.0
	is_holding = false
	_refresh_visual()
	_play_pop_tween()
	log_harvested.emit(global_position, GameState.active_wood_tier)
	state_changed.emit()


func _on_wood_tier_changed(_tier_id: StringName) -> void:
	_refresh_visual()


func _refresh_visual() -> void:
	var tier_info: Dictionary = EconomyDB.WOOD_TIERS.get(GameState.active_wood_tier, EconomyDB.WOOD_TIERS[&"pine"])
	var foliage: Color = tier_info.get("foliage_color", Color("#388e3c"))

	match tree_state:
		TreeState.GROWN:
			sprite.texture = _tex_grown
			sprite.modulate = foliage.lerp(Color.WHITE, 0.55)
			progress_bar.visible = chop_progress > 0.0
			status_label.text = ""
			hit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		TreeState.STUMP:
			sprite.texture = _tex_stump
			sprite.modulate = Color.WHITE
			progress_bar.visible = true
			status_label.text = "Tumbuh..."
			hit_button.mouse_default_cursor_shape = Control.CURSOR_ARROW
		TreeState.SAPLING:
			sprite.texture = _tex_sapling
			sprite.modulate = foliage.lerp(Color.WHITE, 0.5)
			progress_bar.visible = true
			status_label.text = "Bibit"
			hit_button.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _play_shake_tween() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(sprite, "rotation", deg_to_rad(8.0), 0.045)
	tween.tween_property(sprite, "rotation", deg_to_rad(-6.0), 0.045)
	tween.tween_property(sprite, "rotation", 0.0, 0.045)


func _play_pop_tween() -> void:
	sprite.scale = Vector2(0.75, 0.75)
	var tween: Tween = create_tween()
	tween.tween_property(sprite, "scale", Vector2(0.95, 0.95), 0.16) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
