extends Node3D

## Interactive 3D Low-Poly tree spot: GROWN -> (shake & fall) -> STUMP -> SAPLING -> GROWN.
## Supports click chopping & press-and-hold chopping via Area3D input_event.

enum TreeState { GROWN, FALLING, STUMP, SAPLING }

signal log_harvested(origin_pos: Vector3, tier_id: StringName)
signal state_changed()

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

@onready var model_holder: Node3D = $ModelHolder
@onready var hit_area: Area3D = $HitArea
@onready var chip_particles: CPUParticles3D = $ChipParticles

var tree_state: TreeState = TreeState.GROWN
var chop_progress: float = 0.0
var regrow_timer: float = 0.0
var is_holding: bool = false
var _current_model: Node3D = null
var _can_chop_check: Callable = Callable()


func set_can_chop_check(cb: Callable) -> void:
	_can_chop_check = cb


func _ready() -> void:
	hit_area.input_event.connect(_on_input_event)
	EventBus.active_wood_tier_changed.connect(func(_t: StringName) -> void: _rebuild_model())
	_rebuild_model()


func _process(delta: float) -> void:
	if tree_state == TreeState.GROWN:
		if is_holding:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				is_holding = false
			else:
				var chop_time: float = EconomyDB.get_machine_process_time(&"axe", GameState.get_machine_level(&"axe"))
				_add_chop(delta / maxf(0.25, chop_time))
	elif tree_state == TreeState.STUMP or tree_state == TreeState.SAPLING:
		var weather_info: Dictionary = EconomyDB.WEATHER_EVENTS.get(GameState.active_weather, {})
		var grow_mult: float = float(weather_info.get("grow_mult", 1.0))
		var forester_lvl: int = GameState.get_worker_level(&"forester")
		if forester_lvl > 0:
			grow_mult *= (1.0 + 0.35 * float(forester_lvl))
		regrow_timer += delta * grow_mult

		var total_grow: float = EconomyDB.get_wood_grow_time(GameState.active_wood_tier)
		if tree_state == TreeState.STUMP and regrow_timer >= total_grow * 0.45:
			tree_state = TreeState.SAPLING
			_rebuild_model()
			state_changed.emit()
		elif regrow_timer >= total_grow:
			tree_state = TreeState.GROWN
			regrow_timer = 0.0
			chop_progress = 0.0
			_rebuild_model()
			_play_pop_tween()
			state_changed.emit()


func _on_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and tree_state == TreeState.GROWN:
				is_holding = true
				var axe_lvl: int = GameState.get_machine_level(&"axe")
				var per_click: float = clampf(0.34 + 0.08 * float(axe_lvl - 1), 0.34, 1.0)
				_add_chop(per_click)
				get_viewport().set_input_as_handled()
			elif not mb.pressed:
				is_holding = false


func is_grown() -> bool:
	return tree_state == TreeState.GROWN


func is_alive_for_eco() -> bool:
	return tree_state == TreeState.GROWN or tree_state == TreeState.SAPLING


func get_overlay_progress() -> float:
	if tree_state == TreeState.GROWN:
		return chop_progress if chop_progress > 0.01 else -1.0
	if tree_state == TreeState.STUMP or tree_state == TreeState.SAPLING:
		var total_grow: float = EconomyDB.get_wood_grow_time(GameState.active_wood_tier)
		return clampf(regrow_timer / maxf(1.0, total_grow), 0.0, 1.0)
	return -1.0


func chop_by_worker(amount: float) -> bool:
	if tree_state != TreeState.GROWN:
		return false
	_add_chop(amount)
	return tree_state != TreeState.GROWN


func _add_chop(amount: float) -> void:
	if _can_chop_check.is_valid() and not bool(_can_chop_check.call()):
		is_holding = false
		EventBus.toast_requested.emit("Tumpukan kayu di jalan penuh! Tunggu Truk Kayu / upgrade kapasitas.", Color("#fbbf24"))
		return
	chop_progress += amount
	_play_shake_tween()
	chip_particles.restart()
	chip_particles.emitting = true
	EventBus.play_sfx.emit(&"chop")
	if chop_progress >= 1.0:
		_trigger_fall()


func _trigger_fall() -> void:
	tree_state = TreeState.FALLING
	chop_progress = 0.0
	is_holding = false

	if _current_model:
		var tween: Tween = create_tween()
		tween.tween_property(_current_model, "rotation_degrees:z", -82.0, 0.34) \
			.set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_IN)
		tween.tween_callback(_finish_fell)
	else:
		_finish_fell()


func _finish_fell() -> void:
	tree_state = TreeState.STUMP
	regrow_timer = 0.0
	_rebuild_model()
	log_harvested.emit(global_position + Vector3(0, 0.65, 0), GameState.active_wood_tier)
	state_changed.emit()


func _rebuild_model() -> void:
	for child in model_holder.get_children():
		child.queue_free()
	_current_model = null

	var tier_info: Dictionary = EconomyDB.WOOD_TIERS.get(GameState.active_wood_tier, EconomyDB.WOOD_TIERS[&"pine"])
	var foliage: Color = tier_info.get("foliage_color", Color("#2f7d32"))

	match tree_state:
		TreeState.GROWN, TreeState.FALLING:
			_current_model = MeshFactory.build_tree_by_tier(GameState.active_wood_tier, foliage)
		TreeState.STUMP:
			_current_model = MeshFactory.build_stump(Color("#734521"), Color("#e8c391"))
		TreeState.SAPLING:
			_current_model = MeshFactory.build_sapling(foliage.lightened(0.18))

	if _current_model:
		model_holder.add_child(_current_model)


func _play_shake_tween() -> void:
	if not _current_model:
		return
	var tween: Tween = create_tween()
	tween.tween_property(_current_model, "rotation_degrees:z", 9.0, 0.045)
	tween.tween_property(_current_model, "rotation_degrees:z", -7.0, 0.045)
	tween.tween_property(_current_model, "rotation_degrees:z", 0.0, 0.05)


func _play_pop_tween() -> void:
	if not _current_model:
		return
	_current_model.scale = Vector3(0.5, 0.5, 0.5)
	var tween: Tween = create_tween()
	tween.tween_property(_current_model, "scale", Vector3.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
