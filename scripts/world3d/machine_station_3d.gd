extends Node3D

## Interactive 3D sawmill machine station with:
## - Construction pad when Lv.0 (must be built step-by-step)
## - Physical InputPile (before machine) AND OutputPile (after machine) with real capacity caps!
## - Physical ByproductPile on Debarker (bark) & Sawmill (sawdust)
## - Dedicated per-machine 3D Worker who physically walks to the PREVIOUS machine's OutputPile
##   across the wide factory floor, picks up 1 item, carries it back, and loads this machine!

signal output_ready(source_pos: Vector3, item_id: StringName, count: int)
signal upgrade_requested(machine_id: StringName)

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

enum WorkerState { IDLE, TO_CORRIDOR_OUT, TO_SOURCE, PICKING, TO_CORRIDOR_BACK, TO_MACHINE, LOADING }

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

# Bounded local inventories (before & after each machine!)
var input_count: int = 0
var output_count: int = 0
var byproduct_count: int = 0

var _prev_machine: Node3D = null
var _prev_uses_byproduct: bool = false
var _worker_state: WorkerState = WorkerState.IDLE
var _worker_timer: float = 0.0
var _worker_bob: float = 0.0
var _carrying_from_source: bool = false
var _corridor_z_world: float = 1.85

var _spinner: Node3D = null
var _piston: Node3D = null
var _base_piston_y: float = 1.28
var _model_root: Node3D = null
var _is_built_visual: bool = false

var _input_pile_holder: Node3D = null
var _output_pile_holder: Node3D = null
var _byproduct_pile_holder: Node3D = null
var _worker_holder: Node3D = null
var _worker_carry_holder: Node3D = null
var _last_in_vis: int = -1
var _last_out_vis: int = -1
var _last_byp_vis: int = -1
var _has_worker_visual: bool = false

const WORKER_COLORS: Dictionary = {
	&"debarker": [Color("#ea580c"), Color("#fb923c")],
	&"sawmill": [Color("#2563eb"), Color("#60a5fa")],
	&"planer": [Color("#0d9488"), Color("#2dd4bf")],
	&"workshop": [Color("#b45309"), Color("#f59e0b")],
	&"boiler": [Color("#dc2626"), Color("#f87171")],
	&"sawdust_press": [Color("#7c3aed"), Color("#a78bfa")]
}


func set_source_machine(prev_machine: Node3D, uses_byproduct: bool = false, corridor_z: float = 1.85) -> void:
	_prev_machine = prev_machine
	_prev_uses_byproduct = uses_byproduct
	_corridor_z_world = corridor_z


func _ready() -> void:
	hit_area.input_event.connect(_on_input_event)

	_input_pile_holder = Node3D.new()
	_input_pile_holder.position = _get_input_pile_local()
	add_child(_input_pile_holder)

	_output_pile_holder = Node3D.new()
	_output_pile_holder.position = _get_output_pile_local()
	add_child(_output_pile_holder)

	_byproduct_pile_holder = Node3D.new()
	_byproduct_pile_holder.position = _get_byproduct_pile_local()
	add_child(_byproduct_pile_holder)

	_worker_holder = Node3D.new()
	_worker_holder.top_level = true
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
		_refresh_all_piles()
	)
	_build_visual()
	_sync_worker_visual()
	call_deferred("_place_worker_home")
	_refresh_all_piles()


func _place_worker_home() -> void:
	if _worker_holder:
		_worker_holder.global_position = _get_worker_home_world()
		_worker_holder.rotation.y = 0.4


func _get_input_pile_local() -> Vector3:
	return Vector3(-1.75, 0.0, 1.38)


func _get_output_pile_local() -> Vector3:
	return Vector3(1.8, 0.0, 1.38)


func _get_byproduct_pile_local() -> Vector3:
	return Vector3(1.45, 0.0, -1.45)


func _get_intake_world() -> Vector3:
	return global_position + Vector3(-1.05, 0.0, 1.38)


func _get_worker_home_world() -> Vector3:
	return global_position + Vector3(-0.9, 0.0, 1.8)


func get_output_pile_world() -> Vector3:
	return global_position + _get_output_pile_local()


func get_byproduct_pile_world() -> Vector3:
	return global_position + _get_byproduct_pile_local()


func get_input_pile_world() -> Vector3:
	return global_position + _get_input_pile_local()


func _get_input_item_id() -> StringName:
	match machine_id:
		&"debarker": return &"raw_log"
		&"sawmill": return &"debarked_log"
		&"planer": return &"rough_plank"
		&"boiler": return &"bark"
		&"sawdust_press": return &"sawdust"
		&"workshop": return &"smooth_plank"
	return &"raw_log"


func _get_output_item_id() -> StringName:
	match machine_id:
		&"debarker": return &"debarked_log"
		&"sawmill": return &"rough_plank"
		&"planer": return &"smooth_plank"
		&"sawdust_press": return &"mdf"
		&"workshop": return GameState.active_recipe
	return &"raw_log"


func _get_byproduct_item_id() -> StringName:
	if machine_id == &"debarker":
		return &"bark"
	if machine_id == &"sawmill":
		return &"sawdust"
	return &""


func get_input_cap() -> int:
	return EconomyDB.get_machine_buffer_capacity(machine_id, GameState.get_machine_level(machine_id))


func get_output_cap() -> int:
	return EconomyDB.get_machine_buffer_capacity(machine_id, GameState.get_machine_level(machine_id))


func get_input_free_space() -> int:
	return maxi(0, get_input_cap() - input_count)


func add_staged_input(count: int = 1) -> void:
	input_count = mini(get_input_cap(), input_count + maxi(0, count))
	_refresh_all_piles()


func add_staged_output(count: int = 1) -> void:
	output_count = mini(get_output_cap(), output_count + maxi(0, count))
	_refresh_all_piles()


func add_staged_byproduct(count: int = 1) -> void:
	byproduct_count = mini(get_output_cap(), byproduct_count + maxi(0, count))
	_refresh_all_piles()


func take_output_item(amount: int = 1) -> int:
	var taken: int = mini(output_count, maxi(0, amount))
	output_count -= taken
	_refresh_all_piles()
	return taken


func take_byproduct_item(amount: int = 1) -> int:
	var taken: int = mini(byproduct_count, maxi(0, amount))
	byproduct_count -= taken
	_refresh_all_piles()
	return taken


func get_available_source_count() -> int:
	if machine_id == &"debarker":
		return input_count
	if input_count > 0:
		return input_count
	if _prev_machine and is_instance_valid(_prev_machine):
		if _prev_uses_byproduct:
			return int(_prev_machine.get("byproduct_count"))
		return int(_prev_machine.get("output_count"))
	return 0


func _get_source_pickup_world() -> Vector3:
	if input_count > 0 or machine_id == &"debarker" or _prev_machine == null:
		return get_input_pile_world()
	if _prev_uses_byproduct:
		return _prev_machine.call("get_byproduct_pile_world")
	return _prev_machine.call("get_output_pile_world")


func _take_one_from_source() -> bool:
	if input_count > 0 or machine_id == &"debarker":
		if input_count > 0:
			input_count -= 1
			_refresh_all_piles()
			return true
		return false
	if _prev_machine and is_instance_valid(_prev_machine):
		if _prev_uses_byproduct:
			return int(_prev_machine.call("take_byproduct_item", 1)) > 0
		return int(_prev_machine.call("take_output_item", 1)) > 0
	return false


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
	_place_worker_home()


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
		if output_count >= get_output_cap():
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAREHOUSE_FULL, 0.0)
		elif ProductionManager.is_warehouse_full() and machine_id != &"workshop":
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAREHOUSE_FULL, 0.0)
		elif not GameState.has_machine_worker(machine_id):
			ProductionManager.set_machine_status(machine_id, ProductionManager.STATUS_WAIT_WORKER, 0.0)
		elif get_available_source_count() >= 1:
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
	var w_speed: float = 3.2 + 0.65 * float(w_lvl - 1)
	var home: Vector3 = _get_worker_home_world()
	var intake: Vector3 = _get_intake_world()
	var src_world: Vector3 = _get_source_pickup_world()

	match _worker_state:
		WorkerState.IDLE:
			_worker_holder.global_position.y = lerpf(_worker_holder.global_position.y, global_position.y, delta * 10.0)
			if machine_id == &"boiler":
				if GameState.boiler_timer <= 0.0 and get_available_source_count() >= 1 and GameState.get_item_count(&"bark") >= EconomyDB.BOILER_BARK_COST:
					_worker_state = WorkerState.TO_CORRIDOR_OUT if _prev_machine != null and input_count <= 0 else WorkerState.TO_SOURCE
			else:
				var out_full: bool = output_count >= get_output_cap()
				var wh_full: bool = ProductionManager.is_warehouse_full() and machine_id != &"workshop"
				if not is_working and not out_full and not wh_full and get_available_source_count() >= 1 and _can_start_cycle():
					_carrying_from_source = (_prev_machine != null and input_count <= 0 and machine_id != &"debarker")
					_worker_state = WorkerState.TO_CORRIDOR_OUT if _carrying_from_source else WorkerState.TO_SOURCE

		WorkerState.TO_CORRIDOR_OUT:
			var target_c: Vector3 = Vector3(src_world.x, global_position.y, _corridor_z_world if not _prev_uses_byproduct else src_world.z)
			if _move_worker_world(target_c, w_speed, delta):
				_worker_state = WorkerState.TO_SOURCE

		WorkerState.TO_SOURCE:
			if _move_worker_world(src_world, w_speed, delta):
				_worker_state = WorkerState.PICKING
				_worker_timer = maxf(0.14, 0.34 / (1.0 + 0.25 * float(w_lvl - 1)))

		WorkerState.PICKING:
			_worker_timer -= delta
			_worker_holder.global_position.y = global_position.y - 0.05
			if _worker_timer <= 0.0:
				_worker_holder.global_position.y = global_position.y
				if not _take_one_from_source():
					_worker_state = WorkerState.IDLE
					return
				_attach_carried_item()
				_worker_state = WorkerState.TO_CORRIDOR_BACK if _carrying_from_source else WorkerState.TO_MACHINE

		WorkerState.TO_CORRIDOR_BACK:
			var back_c: Vector3 = Vector3(intake.x, global_position.y, _corridor_z_world if not _prev_uses_byproduct else intake.z)
			if _move_worker_world(back_c, w_speed, delta):
				_worker_state = WorkerState.TO_MACHINE

		WorkerState.TO_MACHINE:
			if _move_worker_world(intake, w_speed, delta):
				_worker_state = WorkerState.LOADING
				_worker_timer = 0.16

		WorkerState.LOADING:
			_worker_timer -= delta
			if _worker_timer <= 0.0:
				_clear_carried_item()
				_carrying_from_source = false
				if machine_id == &"boiler":
					GameState.activate_boiler_boost()
				elif _can_start_cycle() and output_count < get_output_cap():
					_start_cycle()
				_worker_holder.global_position = Vector3(home.x, global_position.y, home.z)
				_worker_state = WorkerState.IDLE


func _move_worker_world(target: Vector3, speed: float, delta: float) -> bool:
	var cur: Vector3 = _worker_holder.global_position
	var diff: Vector2 = Vector2(target.x - cur.x, target.z - cur.z)
	var dist: float = diff.length()
	if dist <= 0.16:
		_worker_holder.global_position = Vector3(target.x, global_position.y, target.z)
		return true
	var step: float = minf(dist, speed * delta)
	var dir: Vector2 = diff.normalized()
	_worker_bob += delta * 13.0
	_worker_holder.global_position = Vector3(cur.x + dir.x * step, global_position.y + absf(sin(_worker_bob)) * 0.08, cur.z + dir.y * step)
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


func _refresh_all_piles() -> void:
	_refresh_pile(_input_pile_holder, input_count, _get_input_item_id(), true)
	_refresh_pile(_output_pile_holder, output_count, _get_output_item_id(), false)
	var byp_id: StringName = _get_byproduct_item_id()
	if byp_id != &"":
		_refresh_byp_pile(byp_id)


func _refresh_pile(holder: Node3D, count: int, item_id: StringName, is_input: bool) -> void:
	if not holder:
		return
	var vis: int = mini(8, count)
	if is_input and vis == _last_in_vis:
		return
	if not is_input and vis == _last_out_vis:
		return
	if is_input:
		_last_in_vis = vis
	else:
		_last_out_vis = vis

	for child in holder.get_children():
		child.queue_free()
	var offsets: Array[Vector3] = [
		Vector3(-0.24, 0.16, -0.24), Vector3(0.24, 0.16, -0.24),
		Vector3(-0.24, 0.16, 0.24), Vector3(0.24, 0.16, 0.24),
		Vector3(-0.18, 0.4, -0.1), Vector3(0.18, 0.4, -0.1),
		Vector3(0.0, 0.4, 0.22), Vector3(0.0, 0.64, 0.0)
	]
	for i in range(vis):
		var m: Node3D = MeshFactory.build_item_model(item_id)
		m.scale = Vector3(0.5, 0.5, 0.5)
		m.position = offsets[i]
		holder.add_child(m)


func _refresh_byp_pile(byp_id: StringName) -> void:
	var vis: int = mini(6, byproduct_count)
	if vis == _last_byp_vis or not _byproduct_pile_holder:
		return
	_last_byp_vis = vis
	for child in _byproduct_pile_holder.get_children():
		child.queue_free()
	var offsets: Array[Vector3] = [
		Vector3(-0.2, 0.15, -0.18), Vector3(0.2, 0.15, -0.18),
		Vector3(0.0, 0.15, 0.2), Vector3(-0.16, 0.36, 0.0),
		Vector3(0.16, 0.36, 0.0), Vector3(0.0, 0.56, 0.0)
	]
	for i in range(vis):
		var m: Node3D = MeshFactory.build_item_model(byp_id)
		m.scale = Vector3(0.5, 0.5, 0.5)
		m.position = offsets[i]
		_byproduct_pile_holder.add_child(m)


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
			_take_one_from_source()
			return true
		return false
	if is_working or output_count >= get_output_cap():
		return false
	if ProductionManager.is_warehouse_full() and machine_id != &"workshop":
		return false
	if not _can_start_cycle():
		return false
	if not _take_one_from_source():
		return false
	_start_cycle()
	EventBus.play_sfx.emit(&"click")
	return true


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
	var cap: int = get_output_cap()
	if lvl <= 0:
		var unlock_cost: int = EconomyDB.get_machine_unlock_cost(machine_id)
		if GameState.is_machine_unlockable(machine_id):
			if GameState.cash >= unlock_cost:
				return "Bangun %s • $%d" % [display_name, unlock_cost]
			return "%s • $%d" % [display_name, unlock_cost]
		var req: StringName = EconomyDB.get_machine_requirement(machine_id)
		var req_name: String = String(EconomyDB.MACHINES.get(req, {}).get("name", req)).split(" ")[0]
		return "%s (Butuh %s)" % [display_name, req_name]
	if not GameState.has_machine_worker(machine_id):
		var wc: int = EconomyDB.get_machine_worker_cost(machine_id, 0)
		return "Lv.%d • Butuh Pekerja ($%d)" % [lvl, wc]
	if machine_id == &"boiler":
		if GameState.boiler_timer > 0.0:
			return "Lv.%d • STEAM %.0fs" % [lvl, GameState.boiler_timer]
		return "Lv.%d • Kulit %d/%d" % [lvl, GameState.get_item_count(&"bark"), EconomyDB.BOILER_BARK_COST]
	if output_count >= cap:
		return "Lv.%d • ! OUT PENUH %d/%d" % [lvl, output_count, cap]
	var status: StringName = ProductionManager.get_machine_status(machine_id)
	if status == ProductionManager.STATUS_WAREHOUSE_FULL:
		return "Lv.%d • ! GUDANG PENUH" % lvl
	if manual_boost_timer > 0.0 and is_working:
		return "Lv.%d • BOOST 2×" % lvl
	if _worker_state == WorkerState.TO_CORRIDOR_OUT or _worker_state == WorkerState.TO_SOURCE or _worker_state == WorkerState.TO_CORRIDOR_BACK or _worker_state == WorkerState.TO_MACHINE:
		return "Lv.%d • Pekerja Ambil Kayu..." % lvl
	if machine_id == &"debarker":
		return "Lv.%d • In %d/%d • Out %d/%d" % [lvl, input_count, cap, output_count, cap]
	return "Lv.%d • Antre %d • Out %d/%d" % [lvl, get_available_source_count(), output_count, cap]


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
	var out_pos: Vector3 = get_output_pile_world()

	match machine_id:
		&"debarker":
			GameState.add_item(&"debarked_log", 1)
			GameState.add_item(&"bark", 1)
			add_staged_output(1)
			add_staged_byproduct(1)
			EventBus.play_sfx.emit(&"debark")
			output_ready.emit(out_pos, &"debarked_log", 1)
		&"sawmill":
			GameState.add_item(&"rough_plank", 2)
			GameState.add_item(&"sawdust", 1)
			add_staged_output(2)
			add_staged_byproduct(1)
			EventBus.play_sfx.emit(&"saw")
			output_ready.emit(out_pos, &"rough_plank", 2)
		&"planer":
			GameState.add_item(&"smooth_plank", 1)
			add_staged_output(1)
			EventBus.play_sfx.emit(&"saw")
			output_ready.emit(out_pos, &"smooth_plank", 1)
		&"sawdust_press":
			GameState.add_item(&"mdf", 1)
			add_staged_output(1)
			EventBus.play_sfx.emit(&"craft")
			output_ready.emit(out_pos, &"mdf", 1)
		&"workshop":
			var prod: StringName = current_output_item
			GameState.add_item(prod, 1)
			add_staged_output(1)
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
