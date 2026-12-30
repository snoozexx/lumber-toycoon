extends Node3D

## Interactive 3D sawmill machine station with:
## - Construction pad when Lv.0 (must be built step-by-step)
## - Local visible InputPile beside the machine
## - Dedicated per-machine 3D Worker who physically picks up wood from the pile & feeds the machine!

signal output_ready(source_pos: Vector3, item_id: StringName, count: int)
signal byproduct_ready(source_pos: Vector3, item_id: StringName, count: int)
signal upgrade_requested(machine_id: StringName)

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

enum WorkerState { IDLE, TO_PILE, PICKING, TO_MACHINE, LOADING }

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

var staged_inputs: int = 0
var _loaded_inputs: int = 0
var _worker_state: WorkerState = WorkerState.IDLE
var _worker_timer: float = 0.0
var _worker_bob: float = 0.0

var _spinner: Node3D = null
var _piston: Node3D = null
var _base_piston_y: float = 1.28
var _model_root: Node3D = null
var _is_built_visual: bool = false

var _input_pile_holder: Node3D = null
var _worker_holder: Node3D = null
var _worker_carry_holder: Node3D = null
var _last_pile_visual: int = -1
var _has_worker_visual: bool = false

const WORKER_COLORS: Dictionary = {
	&"debarker": [Color("#ea580c"), Color("#fb923c")],
	&"sawmill": [Color("#2563eb"), Color("#60a5fa")],
	&"planer": [Color("#0d9488"), Color("#2dd4bf")],
	&"workshop": [Color("#b45309"), Color("#f59e0b")],
	&"boiler": [Color("#dc2626"), Color("#f87171")],
	&"sawdust_press": [Color("#7c3aed"), Color("#a78bfa")]
}


func _ready() -> void:
	hit_area.input_event.connect(_on_input_event)

	_input_pile_holder = Node3D.new()
	_input_pile_holder.position = _get_pile_local_pos()
	add_child(_input_pile_holder)

	_worker_holder = Node3D.new()
	_worker_holder.position = _get_worker_home_pos()
	add_child(_worker_holder)

	EventBus.machine_upgraded.connect(func(mid: StringName, lvl: int) -> void:
		if mid == machine_id:
			if not _is_built_visual and lvl >= 1:
				_build_visual()
				_play_build_pop()
			else:
				_play_upgrade_pop()
	)
	EventBus.machine_worker_upgraded.connect(func(mid: StringName, _lvl: int) -> void:
		if mid == machine_id:
			_sync_worker_visual()
	)
	EventBus.state_loaded.connect(func() -> void:
		var now_built: bool = GameState.is_machine_built(machine_id)
		if now_built != _is_built_visual:
			_build_visual()
		_sync_worker_visual()
		_refresh_input_pile()
	)
	_build_visual()
	_sync_worker_visual()
	_refresh_input_pile()


func _get_pile_local_pos() -> Vector3:
	if machine_id == &"boiler" or machine_id == &"sawdust_press":
		return Vector3(-1.35, 0.0, 1.32)
	return Vector3(-1.55, 0.0, 1.48)


func _get_intake_local_pos() -> Vector3:
	if machine_id == &"boiler" or machine_id == &"sawdust_press":
		return Vector3(-0.2, 0.0, 1.18)
	return Vector3(-1.05, 0.0, 0.65)


func _get_worker_home_pos() -> Vector3:
	if machine_id == &"boiler" or machine_id == &"sawdust_press":
		return Vector3(-0.75, 0.0, 1.42)
	return Vector3(-0.85, 0.0, 1.56)


func _get_input_item_id() -> StringName:
	match machine_id:
		&"debarker": return &"raw_log"
		&"sawmill": return &"debarked_log"
		&"planer": return &"rough_plank"
		&"boiler": return &"bark"
		&"sawdust_press": return &"sawdust"
		&"workshop": return &"smooth_plank"
	return &"raw_log"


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


func _sync_worker_visual() -> void:
	var should_have: bool = GameState.is_machine_built(machine_id) and GameState.has_machine_worker(machine_id)
	if should_have == _has_worker_visual:
		return
	_has_worker_visual = should_have
	_worker_carry_holder = null
	for child in _worker_holder.get_children():
		child.queue_free()
	_worker_state = WorkerState.IDLE
	if not should_have:
		return

	var cols: Array = WORKER_COLORS.get(machine_id, [Color("#16a34a"), Color("#4ade80")])
	var built: Dictionary = MeshFactory.build_station_worker_model(cols[0], cols[1])
	var w_root: Node3D = built.get("root") as Node3D
	_worker_carry_holder = built.get("carry_holder") as Node3D
	if w_root:
		_worker_holder.add_child(w_root)
	_worker_holder.position = _get_worker_home_pos()
	_worker_holder.rotation.y = 0.4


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
	root.add_child(MeshFactory.make_box(Vector3(2.4, 0.14, 2.1), Color("#8c6d46"), Vector3(0, 0.07, 0), 0.9))
	root.add_child(MeshFactory.make_box(Vector3(2.05, 0.08, 1.75), accent.lightened(0.18), Vector3(0, 0.16, 0), 0.72))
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

	if _has_worker_visual != GameState.has_machine_worker(machine_id):
		_sync_worker_visual()

	# Tick dedicated machine worker carry-and-load animation & feeding
	_tick_station_worker(delta)

	if machine_id == &"boiler":
		steam_particles.emitting = GameState.boiler_timer > 0.0
		if not GameState.has_machine_worker(machine_id):
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAIT_WORKER, 0.0)
		elif GameState.boiler_timer > 0.0:
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_OK, get_progress_ratio())
		else:
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAIT_INPUT, 0.0)
		return

	if not is_working:
		if ProductionManager.is_warehouse_full() and machine_id != &"workshop":
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAREHOUSE_FULL, 0.0)
		elif not GameState.has_machine_worker(machine_id):
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAIT_WORKER, 0.0)
		elif _has_ready_input_in_pile():
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_OK, 0.0)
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

	if _spinner:
		if machine_id == &"workshop":
			_spinner.rotation.z += delta * 4.0 * speed_mult
		else:
			_spinner.rotation.x += delta * 8.5 * speed_mult

	if _piston:
		var phase: float = (process_elapsed / maxf(0.1, process_duration)) * TAU
		_piston.position.y = _base_piston_y - maxf(0.0, sin(phase)) * 0.62

	if process_elapsed >= process_duration:
		_finish_cycle()


func _tick_station_worker(delta: float) -> void:
	if not _has_worker_visual:
		return

	var w_lvl: int = maxi(1, GameState.get_machine_worker_level(machine_id))
	var w_speed: float = 2.6 + 0.55 * float(w_lvl - 1)
	var pile_pos: Vector3 = _get_pile_local_pos()
	var intake_pos: Vector3 = _get_intake_local_pos()

	match _worker_state:
		WorkerState.IDLE:
			_worker_holder.position.y = lerpf(_worker_holder.position.y, 0.0, delta * 10.0)
			if machine_id == &"boiler":
				if GameState.boiler_timer <= 0.0 and GameState.get_item_count(&"bark") >= EconomyDB.BOILER_BARK_COST:
					_worker_state = WorkerState.TO_PILE
			else:
				if not is_working and not (ProductionManager.is_warehouse_full() and machine_id != &"workshop") and _has_ready_input_in_pile():
					_worker_state = WorkerState.TO_PILE

		WorkerState.TO_PILE:
			if _move_worker_local(pile_pos + Vector3(0.32, 0.0, 0.1), w_speed, delta):
				_worker_state = WorkerState.PICKING
				_worker_timer = maxf(0.12, 0.3 / (1.0 + 0.25 * float(w_lvl - 1)))

		WorkerState.PICKING:
			_worker_timer -= delta
			_worker_holder.position.y = -0.06
			if _worker_timer <= 0.0:
				_worker_holder.position.y = 0.0
				if machine_id == &"boiler":
					if GameState.get_item_count(&"bark") < EconomyDB.BOILER_BARK_COST:
						_worker_state = WorkerState.IDLE
						return
					staged_inputs = maxi(0, staged_inputs - EconomyDB.BOILER_BARK_COST)
					_refresh_input_pile()
				else:
					if staged_inputs <= 0 and not _has_ready_input_in_pile():
						_worker_state = WorkerState.IDLE
						return
					if staged_inputs > 0:
						staged_inputs -= 1
					_refresh_input_pile()
				_attach_carried_item()
				_worker_state = WorkerState.TO_MACHINE

		WorkerState.TO_MACHINE:
			if _move_worker_local(intake_pos, w_speed, delta):
				_worker_state = WorkerState.LOADING
				_worker_timer = 0.16

		WorkerState.LOADING:
			_worker_timer -= delta
			if _worker_timer <= 0.0:
				_clear_carried_item()
				if machine_id == &"boiler":
					GameState.activate_boiler_boost()
				elif _can_start_cycle():
					_start_cycle()
				else:
					_loaded_inputs += 1
				_worker_state = WorkerState.IDLE


func _move_worker_local(target: Vector3, speed: float, delta: float) -> bool:
	var cur: Vector3 = _worker_holder.position
	var diff: Vector2 = Vector2(target.x - cur.x, target.z - cur.z)
	var dist: float = diff.length()
	if dist <= 0.1:
		_worker_holder.position = Vector3(target.x, 0.0, target.z)
		return true
	var step: float = minf(dist, speed * delta)
	var dir: Vector2 = diff.normalized()
	_worker_bob += delta * 13.0
	_worker_holder.position = Vector3(cur.x + dir.x * step, absf(sin(_worker_bob)) * 0.08, cur.z + dir.y * step)
	_worker_holder.rotation.y = lerp_angle(_worker_holder.rotation.y, atan2(-dir.y, dir.x), clampf(delta * 12.0, 0.0, 1.0))
	return false


func _attach_carried_item() -> void:
	_clear_carried_item()
	if not _worker_carry_holder:
		return
	var mesh: Node3D = MeshFactory.build_item_model(_get_input_item_id())
	mesh.scale = Vector3(0.45, 0.45, 0.45)
	_worker_carry_holder.add_child(mesh)


func _clear_carried_item() -> void:
	if not _worker_carry_holder:
		return
	for child in _worker_carry_holder.get_children():
		child.queue_free()


func _has_ready_input_in_pile() -> bool:
	match machine_id:
		&"debarker":
			return staged_inputs >= 1 and GameState.get_item_count(&"raw_log") >= 1
		&"sawmill":
			return (staged_inputs >= 1 or GameState.get_item_count(&"debarked_log") >= 1) and GameState.get_item_count(&"debarked_log") >= 1
		&"planer":
			return (staged_inputs >= 1 or GameState.get_item_count(&"rough_plank") >= 1) and GameState.get_item_count(&"rough_plank") >= 1
		&"sawdust_press":
			return GameState.get_item_count(&"sawdust") >= EconomyDB.MDF_SAWDUST_COST
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			return not recipe.is_empty() and GameState.has_items(recipe.get("inputs", {}))
	return false


func _refresh_input_pile() -> void:
	var vis: int = mini(6, staged_inputs)
	if vis == _last_pile_visual or not _input_pile_holder:
		return
	_last_pile_visual = vis
	for child in _input_pile_holder.get_children():
		child.queue_free()
	var item_id: StringName = _get_input_item_id()
	var offsets: Array[Vector3] = [
		Vector3(-0.22, 0.16, -0.22),
		Vector3(0.22, 0.16, -0.22),
		Vector3(0.0, 0.16, 0.22),
		Vector3(-0.18, 0.38, -0.04),
		Vector3(0.18, 0.38, -0.04),
		Vector3(0.0, 0.58, 0.0)
	]
	for i in range(vis):
		var m: Node3D = MeshFactory.build_item_model(item_id)
		m.scale = Vector3(0.52, 0.52, 0.52)
		m.position = offsets[i]
		_input_pile_holder.add_child(m)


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


func manual_feed_one() -> bool:
	if not GameState.is_machine_built(machine_id):
		return false
	if machine_id == &"boiler":
		if GameState.activate_boiler_boost():
			staged_inputs = maxi(0, staged_inputs - EconomyDB.BOILER_BARK_COST)
			_refresh_input_pile()
			return true
		return false
	if is_working:
		return false
	if ProductionManager.is_warehouse_full() and machine_id != &"workshop":
		return false
	if not _can_start_cycle():
		return false
	if machine_id == &"debarker" and staged_inputs <= 0:
		return false
	if staged_inputs > 0:
		staged_inputs -= 1
		_refresh_input_pile()
	_start_cycle()
	EventBus.play_sfx.emit(&"click")
	return true


func add_staged_input(count: int = 1) -> void:
	staged_inputs += maxi(0, count)
	_refresh_input_pile()


func enqueue_item(_item_id: StringName, count: int = 1) -> void:
	add_staged_input(count)


func get_staged_count() -> int:
	return staged_inputs


func get_input_pile_world_pos() -> Vector3:
	return global_position + _get_pile_local_pos() + Vector3(0, 0.55, 0)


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
	if not GameState.has_machine_worker(machine_id):
		var wc: int = EconomyDB.get_machine_worker_cost(machine_id, 0)
		return "Lv.%d • Butuh Pekerja ($%d)" % [lvl, wc]
	if machine_id == &"boiler":
		if GameState.boiler_timer > 0.0:
			return "Lv.%d • STEAM %.0fs" % [lvl, GameState.boiler_timer]
		return "Lv.%d • Kulit %d/%d" % [lvl, GameState.get_item_count(&"bark"), EconomyDB.BOILER_BARK_COST]
	var status: StringName = ProductionManager.get_machine_status(machine_id)
	if status == ProductionManager.STATUS_WAREHOUSE_FULL:
		return "Lv.%d • ! PENUH" % lvl
	if manual_boost_timer > 0.0 and is_working:
		return "Lv.%d • BOOST 2×" % lvl
	if _worker_state == WorkerState.TO_MACHINE or _worker_state == WorkerState.PICKING:
		return "Lv.%d • Angkat Kayu..." % lvl
	if status == ProductionManager.STATUS_WAIT_INPUT:
		return "Lv.%d • Antre %d (Kosong)" % [lvl, staged_inputs]
	match machine_id:
		&"debarker": return "Lv.%d • Antre %d Log" % [lvl, staged_inputs]
		&"sawmill": return "Lv.%d • Antre %d Kupas" % [lvl, staged_inputs]
		&"planer": return "Lv.%d • Antre %d Papan" % [lvl, staged_inputs]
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
			GameState.consume_items({&"raw_log": 1})
			current_output_item = &"debarked_log"
		&"sawmill":
			GameState.consume_items({&"debarked_log": 1})
			current_output_item = &"rough_plank"
		&"planer":
			GameState.consume_items({&"rough_plank": 1})
			current_output_item = &"smooth_plank"
		&"sawdust_press":
			GameState.consume_items({&"sawdust": EconomyDB.MDF_SAWDUST_COST})
			current_output_item = &"mdf"
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			var inputs: Dictionary = recipe.get("inputs", {})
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
