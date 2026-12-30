extends Node3D

## Dedicated orange Timber Hauler Truck that drives between the Roadside Log Yard
## and the Factory intake (beside Debarker, or straight to Loading Dock if Debarker is Lv.0).

signal logs_delivered(count: int, to_debarker: bool)

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

enum State { IDLE_AT_YARD, LOADING, TO_FACTORY, UNLOADING, TO_YARD }

var yard_pos: Vector3 = Vector3(-13.8, 0.08, 3.8)
var turn_x: float = -4.6
var debarker_drop_pos: Vector3 = Vector3(-4.6, 0.14, 1.35)
var dock_drop_pos: Vector3 = Vector3(8.6, 0.08, 3.8)

var yard_logs: int = 0
var carried_logs: int = 0
var _state: State = State.IDLE_AT_YARD
var _state_timer: float = 0.0
var _waypoints: Array[Vector3] = []
var _wp_index: int = 0
var _going_to_debarker: bool = false

var _truck_holder: Node3D = null
var _cargo_holder: Node3D = null
var _yard_pile_holder: Node3D = null
var _last_yard_visual: int = -1
var _last_cargo_visual: int = -1


func setup(p_yard_pos: Vector3, p_debarker_drop: Vector3, p_dock_drop: Vector3) -> void:
	yard_pos = p_yard_pos
	debarker_drop_pos = p_debarker_drop
	dock_drop_pos = p_dock_drop
	turn_x = p_debarker_drop.x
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
	if model_root:
		_truck_holder.add_child(model_root)

	_place_truck_and_yard()


func _place_truck_and_yard() -> void:
	if _yard_pile_holder:
		_yard_pile_holder.global_position = Vector3(yard_pos.x - 1.2, yard_pos.y + 0.04, yard_pos.z - 0.5)
	if _truck_holder:
		_truck_holder.global_position = Vector3(yard_pos.x + 1.0, yard_pos.y, yard_pos.z)
		_truck_holder.rotation.y = 0.0
	_refresh_yard_pile()
	_refresh_truck_cargo()


func add_yard_log(count: int = 1) -> void:
	yard_logs += count
	_refresh_yard_pile()


func reset_yard(initial_count: int = 0) -> void:
	yard_logs = initial_count
	carried_logs = 0
	_state = State.IDLE_AT_YARD
	_waypoints.clear()
	_wp_index = 0
	_place_truck_and_yard()


func get_status_text() -> String:
	match _state:
		State.IDLE_AT_YARD:
			return "Tumpukan Jalan: %d log" % yard_logs
		State.LOADING:
			return "Memuat %d log..." % carried_logs
		State.TO_FACTORY:
			return "Mengantar %d log" % carried_logs
		State.UNLOADING:
			return "Menurunkan kayu..."
		State.TO_YARD:
			return "Kembali ke jalan..."
	return "Truk Kayu"


func get_truck_world_pos() -> Vector3:
	return _truck_holder.global_position if _truck_holder else yard_pos


func get_yard_drop_pos() -> Vector3:
	return Vector3(yard_pos.x - 1.2, yard_pos.y + 0.72, yard_pos.z - 0.5)


func _process(delta: float) -> void:
	var carrier_lvl: int = maxi(1, GameState.get_worker_level(&"carrier"))
	var speed: float = 4.8 + 0.9 * float(carrier_lvl - 1)
	var max_cap: int = 2 + carrier_lvl

	match _state:
		State.IDLE_AT_YARD:
			if yard_logs > 0:
				var take: int = mini(yard_logs, max_cap)
				yard_logs -= take
				carried_logs = take
				_state = State.LOADING
				_state_timer = 0.55
				_refresh_yard_pile()
				_refresh_truck_cargo()

		State.LOADING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_going_to_debarker = GameState.is_machine_built(&"debarker")
				_waypoints.clear()
				if _going_to_debarker:
					_waypoints.append(Vector3(turn_x, yard_pos.y, yard_pos.z))
					_waypoints.append(Vector3(debarker_drop_pos.x, debarker_drop_pos.y, debarker_drop_pos.z))
				else:
					_waypoints.append(Vector3(dock_drop_pos.x, yard_pos.y, dock_drop_pos.z))
				_wp_index = 0
				_state = State.TO_FACTORY

		State.TO_FACTORY:
			if _drive_waypoints(speed, delta):
				_state = State.UNLOADING
				_state_timer = 0.4

		State.UNLOADING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				var delivered: int = carried_logs
				carried_logs = 0
				_refresh_truck_cargo()
				logs_delivered.emit(delivered, _going_to_debarker)
				_waypoints.clear()
				if _going_to_debarker:
					_waypoints.append(Vector3(turn_x, yard_pos.y, yard_pos.z))
				_waypoints.append(Vector3(yard_pos.x + 1.0, yard_pos.y, yard_pos.z))
				_wp_index = 0
				_state = State.TO_YARD

		State.TO_YARD:
			if _drive_waypoints(speed * 1.12, delta):
				_truck_holder.rotation.y = 0.0
				_state = State.IDLE_AT_YARD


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
	var vis: int = mini(6, yard_logs)
	if vis == _last_yard_visual or not _yard_pile_holder:
		return
	_last_yard_visual = vis
	for child in _yard_pile_holder.get_children():
		child.queue_free()
	var offsets: Array[Vector3] = [
		Vector3(0, 0.24, -0.5),
		Vector3(0, 0.24, 0.0),
		Vector3(0, 0.24, 0.5),
		Vector3(0, 0.64, -0.25),
		Vector3(0, 0.64, 0.25),
		Vector3(0, 1.04, 0.0)
	]
	for i in range(vis):
		var log_m: Node3D = MeshFactory.build_log_mesh(Color("#734521"), Color("#e8c391"), 0.21, 1.35)
		log_m.position = offsets[i]
		_yard_pile_holder.add_child(log_m)


func _refresh_truck_cargo() -> void:
	var vis: int = mini(4, carried_logs)
	if vis == _last_cargo_visual or not _cargo_holder:
		return
	_last_cargo_visual = vis
	for child in _cargo_holder.get_children():
		child.queue_free()
	var offsets: Array[Vector3] = [
		Vector3(0, 0.22, -0.32),
		Vector3(0, 0.22, 0.32),
		Vector3(0, 0.62, -0.22),
		Vector3(0, 0.62, 0.22)
	]
	for i in range(vis):
		var log_m: Node3D = MeshFactory.build_log_mesh(Color("#734521"), Color("#e8c391"), 0.2, 1.85)
		log_m.position = offsets[i]
		_cargo_holder.add_child(log_m)
