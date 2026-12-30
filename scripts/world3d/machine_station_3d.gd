extends Node3D

## Interactive 3D sawmill machine station with spinning parts / hydraulic piston,
## Steam Boiler overdrive, and click-to-boost (2x speed burst for 3s).

signal output_ready(source_pos: Vector3, item_id: StringName, count: int)
signal byproduct_ready(source_pos: Vector3, item_id: StringName, count: int)
signal upgrade_requested(machine_id: StringName)

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

@export var machine_id: StringName = &"debarker"
@export var display_name: String = "Debarker"

@onready var model_holder: Node3D = $ModelHolder
@onready var hit_area: Area3D = $HitArea
@onready var steam_particles: CPUParticles3D = $SteamParticles

var is_working: bool = false
var process_elapsed: float = 0.0
var process_duration: float = 2.0
var manual_boost_timer: float = 0.0
var current_output_item: StringName = &""

var _input_queue: int = 0
var _spinner: Node3D = null
var _piston: Node3D = null
var _base_piston_y: float = 1.28
var _model_root: Node3D = null
var _is_built_visual: bool = false


func _ready() -> void:
	hit_area.input_event.connect(_on_input_event)
	EventBus.machine_upgraded.connect(func(mid: StringName, lvl: int) -> void:
		if mid == machine_id:
			if not _is_built_visual and lvl >= 1:
				_build_visual()
				_play_build_pop()
			else:
				_play_upgrade_pop()
	)
	EventBus.state_loaded.connect(func() -> void:
		var now_built: bool = GameState.is_machine_built(machine_id)
		if now_built != _is_built_visual:
			_build_visual()
	)
	_build_visual()


func _build_visual() -> void:
	for child in model_holder.get_children():
		child.queue_free()
	_spinner = null
	_piston = null
	_is_built_visual = GameState.is_machine_built(machine_id)

	if not _is_built_visual:
		_model_root = _build_construction_pad()
		model_holder.add_child(_model_root)
		ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_NOT_BUILT, 0.0)
		return

	var built: Dictionary = MeshFactory.build_machine_model(machine_id)
	_model_root = built.get("root") as Node3D
	_spinner = built.get("spinner") as Node3D
	_piston = built.get("piston") as Node3D
	if _piston:
		_base_piston_y = _piston.position.y
	if _model_root:
		model_holder.add_child(_model_root)


func _build_construction_pad() -> Node3D:
	var root: Node3D = Node3D.new()
	var tint_map: Dictionary = {
		&"debarker": Color("#d9772b"),
		&"sawmill": Color("#3b82f6"),
		&"planer": Color("#14b8a6"),
		&"workshop": Color("#f59e0b"),
		&"boiler": Color("#ef4444"),
		&"sawdust_press": Color("#8b5cf6")
	}
	var accent: Color = tint_map.get(machine_id, Color("#eab308"))
	# Base wooden pallet frame + blueprint slab
	root.add_child(MeshFactory.make_box(Vector3(2.4, 0.14, 2.1), Color("#8c6d46"), Vector3(0, 0.07, 0), 0.9))
	root.add_child(MeshFactory.make_box(Vector3(2.05, 0.08, 1.75), accent.lightened(0.18), Vector3(0, 0.16, 0), 0.72))
	# Four yellow construction bollards at corners
	var corners: Array[Vector3] = [
		Vector3(-1.08, 0.36, -0.92),
		Vector3(1.08, 0.36, -0.92),
		Vector3(-1.08, 0.36, 0.92),
		Vector3(1.08, 0.36, 0.92)
	]
	for c: Vector3 in corners:
		root.add_child(MeshFactory.make_box(Vector3(0.2, 0.52, 0.2), Color("#facc15"), c, 0.65))
		root.add_child(MeshFactory.make_box(Vector3(0.22, 0.1, 0.22), Color("#1f2937"), c + Vector3(0, 0.14, 0), 0.8))
	return root


func _process(delta: float) -> void:
	if not GameState.is_machine_built(machine_id):
		if _is_built_visual:
			_build_visual()
		is_working = false
		process_elapsed = 0.0
		steam_particles.emitting = false
		ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_NOT_BUILT, 0.0)
		return

	if manual_boost_timer > 0.0:
		manual_boost_timer = maxf(0.0, manual_boost_timer - delta)

	if machine_id == &"boiler":
		steam_particles.emitting = GameState.boiler_timer > 0.0
		return

	if not is_working:
		if ProductionManager.is_warehouse_full() and machine_id != &"workshop":
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAREHOUSE_FULL, 0.0)
			if _piston:
				_piston.position.y = lerpf(_piston.position.y, _base_piston_y, delta * 6.0)
			return
		if _can_start_cycle():
			_start_cycle()
		else:
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAIT_INPUT, 0.0)
			if _piston:
				_piston.position.y = lerpf(_piston.position.y, _base_piston_y, delta * 6.0)
			return

	var speed_mult: float = GameState.get_global_speed_multiplier() * WorkerManager.get_machine_manager_bonus(machine_id)
	if manual_boost_timer > 0.0:
		speed_mult *= 2.0

	process_elapsed += delta * speed_mult
	ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_OK, get_progress_ratio())

	# Animate spinning drum / circular blade / gear
	if _spinner:
		if machine_id == &"workshop":
			_spinner.rotation.z += delta * 4.0 * speed_mult
		else:
			_spinner.rotation.x += delta * 8.5 * speed_mult

	# Animate hydraulic piston press
	if _piston:
		var phase: float = (process_elapsed / maxf(0.1, process_duration)) * TAU
		_piston.position.y = _base_piston_y - maxf(0.0, sin(phase)) * 0.62

	if process_elapsed >= process_duration:
		_finish_cycle()


func _on_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_clicked()
			get_viewport().set_input_as_handled()


func _on_clicked() -> void:
	upgrade_requested.emit(machine_id)
	EventBus.play_sfx.emit(&"click")
	_play_pulse_tween()


func apply_manual_boost(duration: float = 3.0) -> void:
	manual_boost_timer = maxf(manual_boost_timer, duration)
	EventBus.machine_boost_clicked.emit(machine_id)
	_play_pulse_tween()


func enqueue_item(_item_id: StringName, count: int = 1) -> void:
	_input_queue += count


func get_progress_ratio() -> float:
	if not GameState.is_machine_built(machine_id):
		return 0.0
	if machine_id == &"boiler":
		if GameState.boiler_timer > 0.0:
			return clampf(GameState.boiler_timer / maxf(1.0, GameState.boiler_duration), 0.0, 1.0)
		return 0.0
	if not is_working:
		return 0.0
	return clampf(process_elapsed / maxf(0.1, process_duration), 0.0, 1.0)


func get_status_text() -> String:
	var lvl: int = GameState.get_machine_level(machine_id)
	if lvl <= 0:
		var unlock_cost: int = EconomyDB.get_machine_unlock_cost(machine_id)
		if GameState.is_machine_unlockable(machine_id):
			if GameState.cash >= unlock_cost:
				return "Bangun %s • $%d" % [display_name, unlock_cost]
			return "%s • $%d" % [display_name, unlock_cost]
		var req: StringName = EconomyDB.get_machine_requirement(machine_id)
		var req_name: String = String(EconomyDB.MACHINES.get(req, {}).get("name", req)).split(" ")[0]
		return "Terkunci (Bangun %s)" % req_name
	if machine_id == &"boiler":
		if GameState.boiler_timer > 0.0:
			return "Lv.%d • STEAM %.0fs" % [lvl, GameState.boiler_timer]
		return "Lv.%d • Kulit %d/%d" % [lvl, GameState.get_item_count(&"bark"), EconomyDB.BOILER_BARK_COST]
	var status: StringName = ProductionManager.get_machine_status(machine_id)
	if status == ProductionManager.STATUS_WAREHOUSE_FULL:
		return "Lv.%d • ! PENUH" % lvl
	if manual_boost_timer > 0.0 and is_working:
		return "Lv.%d • BOOST 2×" % lvl
	if status == ProductionManager.STATUS_WAIT_INPUT:
		return "Lv.%d • Kosong" % lvl
	match machine_id:
		&"debarker": return "Lv.%d • Log %d" % [lvl, GameState.get_item_count(&"raw_log")]
		&"sawmill": return "Lv.%d • Kupas %d" % [lvl, GameState.get_item_count(&"debarked_log")]
		&"planer": return "Lv.%d • Papan %d" % [lvl, GameState.get_item_count(&"rough_plank")]
		&"sawdust_press": return "Lv.%d • Serbuk %d" % [lvl, GameState.get_item_count(&"sawdust")]
		&"workshop": return "Lv.%d • %s" % [lvl, EconomyDB.get_item_name(GameState.active_recipe)]
	return "Lv.%d" % lvl


func _can_start_cycle() -> bool:
	match machine_id:
		&"debarker":
			return GameState.get_item_count(&"raw_log") >= 1
		&"sawmill":
			return GameState.get_item_count(&"debarked_log") >= 1
		&"planer":
			return GameState.get_item_count(&"rough_plank") >= 1
		&"sawdust_press":
			return GameState.get_item_count(&"sawdust") >= EconomyDB.MDF_SAWDUST_COST
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			if recipe.is_empty():
				return false
			return GameState.has_items(recipe.get("inputs", {}))
	return false


func _start_cycle() -> void:
	var level: int = GameState.get_machine_level(machine_id)
	process_elapsed = 0.0
	is_working = true
	process_duration = EconomyDB.get_machine_process_time(machine_id, level)

	match machine_id:
		&"debarker":
			_input_queue = maxi(0, _input_queue - 1)
			GameState.consume_items({&"raw_log": 1})
			current_output_item = &"debarked_log"
		&"sawmill":
			_input_queue = maxi(0, _input_queue - 1)
			GameState.consume_items({&"debarked_log": 1})
			current_output_item = &"rough_plank"
		&"planer":
			_input_queue = maxi(0, _input_queue - 1)
			GameState.consume_items({&"rough_plank": 1})
			current_output_item = &"smooth_plank"
		&"sawdust_press":
			_input_queue = maxi(0, _input_queue - EconomyDB.MDF_SAWDUST_COST)
			GameState.consume_items({&"sawdust": EconomyDB.MDF_SAWDUST_COST})
			current_output_item = &"mdf"
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			var inputs: Dictionary = recipe.get("inputs", {})
			var plank_need: int = int(inputs.get(&"smooth_plank", 2))
			_input_queue = maxi(0, _input_queue - plank_need)
			GameState.consume_items(inputs)
			var base_craft: float = float(recipe.get("craft_time", 3.0))
			var speed_factor: float = 1.0 + 0.24 * float(max(0, level - 1))
			process_duration = maxf(0.45, base_craft / speed_factor)
			current_output_item = GameState.active_recipe

	_play_pulse_tween()


func _finish_cycle() -> void:
	is_working = false
	process_elapsed = 0.0
	var out_pos: Vector3 = global_position + Vector3(0, 0.68, 0)

	match machine_id:
		&"debarker":
			GameState.add_item(&"debarked_log", 1)
			GameState.add_item(&"bark", 1)
			EventBus.play_sfx.emit(&"debark")
			output_ready.emit(out_pos, &"debarked_log", 1)
			byproduct_ready.emit(out_pos, &"bark", 1)
		&"sawmill":
			GameState.add_item(&"rough_plank", 2)
			GameState.add_item(&"sawdust", 1)
			EventBus.play_sfx.emit(&"saw")
			output_ready.emit(out_pos, &"rough_plank", 2)
			byproduct_ready.emit(out_pos, &"sawdust", 1)
		&"planer":
			GameState.add_item(&"smooth_plank", 1)
			EventBus.play_sfx.emit(&"saw")
			output_ready.emit(out_pos, &"smooth_plank", 1)
		&"sawdust_press":
			GameState.add_item(&"mdf", 1)
			EventBus.play_sfx.emit(&"craft")
			output_ready.emit(out_pos, &"mdf", 1)
		&"workshop":
			var prod: StringName = current_output_item
			GameState.add_item(prod, 1)
			EventBus.play_sfx.emit(&"craft")
			output_ready.emit(out_pos, prod, 1)

	_play_pulse_tween()


func _play_pulse_tween() -> void:
	if not _model_root:
		return
	var tween: Tween = create_tween()
	tween.tween_property(_model_root, "scale", Vector3(1.06, 0.94, 1.06), 0.06)
	tween.tween_property(_model_root, "scale", Vector3.ONE, 0.12)


func _play_upgrade_pop() -> void:
	if not _model_root:
		return
	var tween: Tween = create_tween()
	tween.tween_property(_model_root, "scale", Vector3(1.2, 1.24, 1.2), 0.1) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(_model_root, "scale", Vector3(0.95, 0.95, 0.95), 0.08)
	tween.tween_property(_model_root, "scale", Vector3.ONE, 0.12)


func _play_build_pop() -> void:
	if not _model_root:
		return
	_model_root.scale = Vector3(0.25, 0.08, 0.25)
	var tween: Tween = create_tween()
	tween.tween_property(_model_root, "scale", Vector3(1.18, 1.26, 1.18), 0.2) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(_model_root, "scale", Vector3(0.94, 0.94, 0.94), 0.09)
	tween.tween_property(_model_root, "scale", Vector3.ONE, 0.12)
