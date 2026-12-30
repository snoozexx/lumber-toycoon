extends Node3D

## Dedicated orange Timber Hauler Truck with articulated hydraulic knuckle-boom Log Crane.
## - Enforces Roadside Log Yard capacity (4 -> 6 -> 8 -> 10 -> 12 -> 15 via GameState.log_yard_level)
## - WAITS until FULL load (4 Lv.1 -> 6 Lv.2 -> 8 Lv.3+) before loading!
## - Crane physically swings to lift each log ONE BY ONE from the yard onto the truck bed,
##   and swings again at the factory / dock to unload each log ONE BY ONE!

signal logs_delivered(count: int, to_debarker: bool)

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

enum State { IDLE_AT_YARD, LOADING_CRANE, TO_FACTORY, WAIT_UNLOAD, UNLOADING_CRANE, TO_YARD }

var yard_pos: Vector3 = Vector3(-19.5, 0.08, 4.2)
var turn_x: float = -4.8
var debarker_drop_pos: Vector3 = Vector3(-4.8, 0.14, 1.8)
var dock_drop_pos: Vector3 = Vector3(17.6, 0.08, 4.2)

var yard_logs: int = 0
var logs_in_flight_to_yard: int = 0
var carried_logs: int = 0
var _target_load_count: int = 0
var _state: State = State.IDLE_AT_YARD
var _crane_tween: Tween = null
var _waypoints: Array[Vector3] = []
var _wp_index: int = 0
var _going_to_debarker: bool = false
var _debarker_free_space_cb: Callable = Callable()

var _truck_holder: Node3D = null
var _cargo_holder: Node3D = null
var _crane_base: Node3D = null
var _crane_boom1: Node3D = null
var _crane_boom2: Node3D = null
var _crane_grapple: Node3D = null
var _crane_log_holder: Node3D = null
var _yard_pile_holder: Node3D = null
var _last_yard_visual: int = -1
var _last_cargo_visual: int = -1


func setup(p_yard_pos: Vector3, p_debarker_drop: Vector3, p_dock_drop: Vector3, free_space_cb: Callable = Callable()) -> void:
	yard_pos = p_yard_pos
	debarker_drop_pos = p_debarker_drop
	dock_drop_pos = p_dock_drop
	turn_x = p_debarker_drop.x
	_debarker_free_space_cb = free_space_cb
	if is_node_ready():
		_place_truck_and_yard()


func _ready() -> void:
	_yard_pile_holder = Node3D.new()
	add_child(_yard_pile_holder)

	_truck_holder = Node3D.new()
	add_child(_truck_holder)
	var built: Dictionary = MeshFactory.build_log_truck_model(Color("#ea580c"))
	var model_root: Node3D = built.get("root") as Node3D
	_cargo_holder = built.get("cargo_holder") as Node3D
	_crane_base = built.get("crane_base") as Node3D
	_crane_boom1 = built.get("crane_boom1") as Node3D
	_crane_boom2 = built.get("crane_boom2") as Node3D
	_crane_grapple = built.get("crane_grapple") as Node3D
	_crane_log_holder = built.get("crane_log_holder") as Node3D
	if model_root:
		_truck_holder.add_child(model_root)

	_set_crane_pose(PI, 44.0, -138.0)
	_place_truck_and_yard()


func _place_truck_and_yard() -> void:
	if _yard_pile_holder:
		_yard_pile_holder.global_position = Vector3(yard_pos.x - 1.4, yard_pos.y + 0.04, yard_pos.z - 0.6)
	if _truck_holder:
		_truck_holder.global_position = Vector3(yard_pos.x + 1.1, yard_pos.y, yard_pos.z)
		_truck_holder.rotation.y = 0.0
	_refresh_yard_pile()
	_refresh_truck_cargo()


func _set_crane_pose(yaw_rad: float, boom1_deg: float, boom2_deg: float) -> void:
	if _crane_base:
		_crane_base.rotation.y = yaw_rad
	if _crane_boom1:
		_crane_boom1.rotation_degrees.z = boom1_deg
	if _crane_boom2:
		_crane_boom2.rotation_degrees.z = boom2_deg
	_keep_grapple_vertical()


func _keep_grapple_vertical() -> void:
	if _crane_grapple and _crane_boom1 and _crane_boom2:
		_crane_grapple.rotation_degrees.z = -(_crane_boom1.rotation_degrees.z + _crane_boom2.rotation_degrees.z)


func _set_crane_holding_log(holding: bool) -> void:
	if not _crane_log_holder:
		return
	for child in _crane_log_holder.get_children():
		child.queue_free()
	if holding:
		var log_m: Node3D = MeshFactory.build_log_mesh(Color("#734521"), Color("#e8c391"), 0.18, 1.55)
		_crane_log_holder.add_child(log_m)


func _kill_crane_tween() -> void:
	if _crane_tween and _crane_tween.is_running():
		_crane_tween.kill()
	_crane_tween = null


func get_truck_capacity() -> int:
	return EconomyDB.get_log_truck_capacity(maxi(1, GameState.get_worker_level(&"carrier")))


func get_yard_capacity() -> int:
	return GameState.get_log_yard_capacity()


func can_accept_yard_log() -> bool:
	return (yard_logs + logs_in_flight_to_yard) < get_yard_capacity()


func reserve_in_flight() -> void:
	logs_in_flight_to_yard += 1


func add_yard_log(count: int = 1, from_flight: bool = false) -> void:
	if from_flight:
		logs_in_flight_to_yard = maxi(0, logs_in_flight_to_yard - count)
	yard_logs += count
	_refresh_yard_pile()


func reset_yard(initial_count: int = 0) -> void:
	_kill_crane_tween()
	_set_crane_holding_log(false)
	_set_crane_pose(PI, 44.0, -138.0)
	yard_logs = mini(initial_count, get_yard_capacity())
	logs_in_flight_to_yard = 0
	carried_logs = 0
	_target_load_count = 0
	_state = State.IDLE_AT_YARD
	_waypoints.clear()
	_wp_index = 0
	_place_truck_and_yard()


func get_status_text() -> String:
	var t_cap: int = get_truck_capacity()
	var y_cap: int = get_yard_capacity()
	match _state:
		State.IDLE_AT_YARD:
			if yard_logs >= y_cap:
				return "Jalan %d/%d • PENUH!" % [yard_logs, y_cap]
			return "Jalan %d/%d (Muat %d)" % [yard_logs, y_cap, t_cap]
		State.LOADING_CRANE:
			return "Crane Muat %d/%d..." % [carried_logs, _target_load_count]
		State.TO_FACTORY:
			return "Mengantar %d log" % carried_logs
		State.WAIT_UNLOAD:
			return "Antre Bongkar (%d log)" % carried_logs
		State.UNLOADING_CRANE:
			return "Crane Turunkan (%d sisa)" % carried_logs
		State.TO_YARD:
			return "Kembali (%d/%d)" % [yard_logs, y_cap]
	return "Truk Kayu"


func get_yard_drop_pos() -> Vector3:
	return Vector3(yard_pos.x - 1.4, yard_pos.y + 0.72, yard_pos.z - 0.6)


func _process(delta: float) -> void:
	_keep_grapple_vertical()
	var carrier_lvl: int = maxi(1, GameState.get_worker_level(&"carrier"))
	var speed: float = 4.4 + 0.65 * float(carrier_lvl - 1)
	var truck_cap: int = get_truck_capacity()

	match _state:
		State.IDLE_AT_YARD:
			var needed_to_go: int = mini(truck_cap, get_yard_capacity())
			if yard_logs >= needed_to_go:
				_target_load_count = mini(yard_logs, truck_cap)
				_state = State.LOADING_CRANE
				_crane_cycle_load_next()

		State.LOADING_CRANE:
			pass

		State.TO_FACTORY:
			if _drive_waypoints(speed, delta):
				_state = State.WAIT_UNLOAD if _going_to_debarker else State.UNLOADING_CRANE
				if _state == State.UNLOADING_CRANE:
					_crane_cycle_unload_next()

		State.WAIT_UNLOAD:
			if not GameState.is_machine_built(&"debarker"):
				_going_to_debarker = false
				_state = State.UNLOADING_CRANE
				_crane_cycle_unload_next()
				return
			var free_slots: int = carried_logs
			if _debarker_free_space_cb.is_valid():
				free_slots = int(_debarker_free_space_cb.call())
			if free_slots > 0 and carried_logs > 0:
				_state = State.UNLOADING_CRANE
				_crane_cycle_unload_next()

		State.UNLOADING_CRANE:
			pass

		State.TO_YARD:
			if _drive_waypoints(speed * 1.1, delta):
				_truck_holder.rotation.y = 0.0
				_state = State.IDLE_AT_YARD


func _crane_cycle_load_next() -> void:
	if carried_logs >= _target_load_count or yard_logs <= 0:
		_stow_crane_then(func() -> void:
			_going_to_debarker = GameState.is_machine_built(&"debarker")
			_waypoints.clear()
			if _going_to_debarker:
				_waypoints.append(Vector3(turn_x, yard_pos.y, yard_pos.z))
				_waypoints.append(Vector3(debarker_drop_pos.x, debarker_drop_pos.y, debarker_drop_pos.z))
			else:
				_waypoints.append(Vector3(dock_drop_pos.x, yard_pos.y, dock_drop_pos.z))
			_wp_index = 0
			_state = State.TO_FACTORY
		)
		return

	_kill_crane_tween()
	var pick_yaw: float = PI - 0.2
	var bed_yaw: float = PI - 0.08 + float(carried_logs % 2) * 0.16
	_crane_tween = create_tween()
	# 1) Swing boom out to Roadside Log Yard pile & dip down
	_crane_tween.set_parallel(true)
	_crane_tween.tween_property(_crane_base, "rotation:y", pick_yaw, 0.24)
	_crane_tween.tween_property(_crane_boom1, "rotation_degrees:z", 34.0, 0.24)
	_crane_tween.tween_property(_crane_boom2, "rotation_degrees:z", -74.0, 0.24)
	# 2) Grab 1 log from pile
	_crane_tween.chain().tween_callback(func() -> void:
		if yard_logs > 0:
			yard_logs -= 1
			_refresh_yard_pile()
		_set_crane_holding_log(true)
		EventBus.play_sfx.emit(&"click")
	)
	_crane_tween.tween_interval(0.1)
	# 3) Lift boom high while swinging over rear truck bed
	_crane_tween.tween_property(_crane_boom1, "rotation_degrees:z", 58.0, 0.16)
	_crane_tween.tween_property(_crane_base, "rotation:y", bed_yaw, 0.24)
	# 4) Lower log onto rear truck bed
	_crane_tween.set_parallel(true)
	_crane_tween.tween_property(_crane_boom1, "rotation_degrees:z", 44.0, 0.16)
	_crane_tween.tween_property(_crane_boom2, "rotation_degrees:z", -124.0, 0.16)
	_crane_tween.chain().tween_callback(func() -> void:
		_set_crane_holding_log(false)
		carried_logs += 1
		_refresh_truck_cargo()
		_crane_cycle_load_next()
	)


func _crane_cycle_unload_next() -> void:
	if carried_logs <= 0:
		_stow_crane_then(func() -> void:
			_begin_return_trip()
		)
		return

	if _going_to_debarker and _debarker_free_space_cb.is_valid():
		if int(_debarker_free_space_cb.call()) <= 0:
			_stow_crane_then(func() -> void:
				_state = State.WAIT_UNLOAD
			)
			return

	_kill_crane_tween()
	var bed_yaw: float = PI - 0.08 + float(carried_logs % 2) * 0.16
	# When facing -Z at Debarker drop-off, Debarker's Input Pile (+X world) is at local +Z (yaw = -PI/2).
	# When facing +X at Dock drop-off, Dock is ahead-right/left (yaw = 0.28).
	var drop_yaw: float = (-PI * 0.5) if _going_to_debarker else 0.28
	_crane_tween = create_tween()
	# 1) Swing boom over rear truck bed & lower claw
	_crane_tween.set_parallel(true)
	_crane_tween.tween_property(_crane_base, "rotation:y", bed_yaw, 0.2)
	_crane_tween.tween_property(_crane_boom1, "rotation_degrees:z", 44.0, 0.2)
	_crane_tween.tween_property(_crane_boom2, "rotation_degrees:z", -124.0, 0.2)
	# 2) Lift 1 log off truck bed
	_crane_tween.chain().tween_callback(func() -> void:
		if carried_logs > 0:
			carried_logs -= 1
			_refresh_truck_cargo()
		_set_crane_holding_log(true)
		EventBus.play_sfx.emit(&"click")
	)
	_crane_tween.tween_property(_crane_boom1, "rotation_degrees:z", 58.0, 0.16)
	# 3) Swing boom out to drop-off zone & lower log
	_crane_tween.set_parallel(true)
	_crane_tween.tween_property(_crane_base, "rotation:y", drop_yaw, 0.26)
	_crane_tween.tween_property(_crane_boom2, "rotation_degrees:z", -82.0, 0.26)
	_crane_tween.chain().tween_property(_crane_boom1, "rotation_degrees:z", 32.0, 0.16)
	# 4) Release log into Debarker Input Pile / Loading Dock
	_crane_tween.tween_callback(func() -> void:
		_set_crane_holding_log(false)
		logs_delivered.emit(1, _going_to_debarker)
		_crane_cycle_unload_next()
	)


func _stow_crane_then(on_done: Callable) -> void:
	_kill_crane_tween()
	_crane_tween = create_tween()
	_crane_tween.set_parallel(true)
	_crane_tween.tween_property(_crane_base, "rotation:y", PI, 0.24)
	_crane_tween.tween_property(_crane_boom1, "rotation_degrees:z", 44.0, 0.24)
	_crane_tween.tween_property(_crane_boom2, "rotation_degrees:z", -138.0, 0.24)
	_crane_tween.chain().tween_callback(on_done)


func _begin_return_trip() -> void:
	_waypoints.clear()
	if _going_to_debarker:
		_waypoints.append(Vector3(turn_x, yard_pos.y, yard_pos.z))
	_waypoints.append(Vector3(yard_pos.x + 1.1, yard_pos.y, yard_pos.z))
	_wp_index = 0
	_state = State.TO_YARD


func _drive_waypoints(speed: float, delta: float) -> bool:
	if _wp_index >= _waypoints.size():
		return true
	var target: Vector3 = _waypoints[_wp_index]
	var cur: Vector3 = _truck_holder.global_position
	var diff: Vector3 = target - cur
	var flat_dist: float = Vector2(diff.x, diff.z).length()
	if flat_dist <= 0.22:
		_truck_holder.global_position = target
		_wp_index += 1
		return _wp_index >= _waypoints.size()

	var step: float = minf(flat_dist, speed * delta)
	var dir_xz: Vector2 = Vector2(diff.x, diff.z).normalized()
	_truck_holder.global_position = Vector3(
		cur.x + dir_xz.x * step,
		lerpf(cur.y, target.y, clampf(delta * 8.0, 0.0, 1.0)),
		cur.z + dir_xz.y * step
	)
	var target_yaw: float = atan2(-dir_xz.y, dir_xz.x)
	_truck_holder.rotation.y = lerp_angle(_truck_holder.rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))
	return false


func _refresh_yard_pile() -> void:
	var vis: int = mini(9, yard_logs)
	if vis == _last_yard_visual or not _yard_pile_holder:
		return
	_last_yard_visual = vis
	for child in _yard_pile_holder.get_children():
		child.queue_free()
	var offsets: Array[Vector3] = [
		Vector3(0, 0.24, -0.62), Vector3(0, 0.24, 0.0), Vector3(0, 0.24, 0.62),
		Vector3(0, 0.64, -0.4), Vector3(0, 0.64, 0.2), Vector3(0, 0.64, 0.78),
		Vector3(0, 1.04, -0.25), Vector3(0, 1.04, 0.35), Vector3(0, 1.44, 0.05)
	]
	for i in range(vis):
		var log_m: Node3D = MeshFactory.build_log_mesh(Color("#734521"), Color("#e8c391"), 0.2, 1.45)
		log_m.position = offsets[i]
		_yard_pile_holder.add_child(log_m)


func _refresh_truck_cargo() -> void:
	var vis: int = mini(8, carried_logs)
	if vis == _last_cargo_visual or not _cargo_holder:
		return
	_last_cargo_visual = vis
	for child in _cargo_holder.get_children():
		child.queue_free()
	var offsets: Array[Vector3] = [
		Vector3(0, 0.22, -0.42), Vector3(0, 0.22, 0.0), Vector3(0, 0.22, 0.42),
		Vector3(0, 0.58, -0.32), Vector3(0, 0.58, 0.14), Vector3(0, 0.58, 0.5),
		Vector3(0, 0.94, -0.18), Vector3(0, 0.94, 0.28)
	]
	for i in range(vis):
		var log_m: Node3D = MeshFactory.build_log_mesh(Color("#734521"), Color("#e8c391"), 0.18, 1.85)
		log_m.position = offsets[i]
		_cargo_holder.add_child(log_m)
