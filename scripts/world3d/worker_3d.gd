extends Node3D

## Autonomous 3D worker actor:
## - lumberjack: walks to GROWN TreeSpot3D and swings axe until felled.
## - carrier (Forklift 3D): patrols between forest entry and loading dock.
## - forester: patrols stumps/saplings in the forest to visualize eco care.

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

@export var worker_id: StringName = &"lumberjack"

@onready var model_holder: Node3D = $ModelHolder

var _trees: Array[Node3D] = []
var _target_tree: Node3D = null
var _patrol_points: Array[Vector3] = []
var _patrol_index: int = 0
var _axe_pivot: Node3D = null
var _action_timer: float = 0.0
var _walk_bob_time: float = 0.0
var _is_chopping: bool = false
var _can_chop_check: Callable = Callable()


func set_can_chop_check(cb: Callable) -> void:
	_can_chop_check = cb


func setup(p_worker_id: StringName, trees: Array[Node3D], patrol_points: Array[Vector3] = []) -> void:
	worker_id = p_worker_id
	_trees = trees
	_patrol_points = patrol_points
	if not is_node_ready():
		await ready
	_build_visual()


func _ready() -> void:
	if model_holder.get_child_count() == 0:
		_build_visual()


func _build_visual() -> void:
	for child in model_holder.get_children():
		child.queue_free()
	var built: Dictionary = MeshFactory.build_worker_model(worker_id)
	var root: Node3D = built.get("root") as Node3D
	_axe_pivot = built.get("axe_pivot") as Node3D
	if root:
		model_holder.add_child(root)


func _process(delta: float) -> void:
	var lvl: int = maxi(1, GameState.get_worker_level(worker_id))
	match worker_id:
		&"lumberjack":
			_tick_lumberjack(delta, lvl)
		&"carrier":
			_tick_patrol(delta, 4.2 + float(lvl) * 0.55)
		&"forester":
			_tick_patrol(delta, 2.8 + float(lvl) * 0.4)


func _tick_lumberjack(delta: float, lvl: int) -> void:
	if _can_chop_check.is_valid() and not bool(_can_chop_check.call()):
		_is_chopping = false
		_reset_axe_and_bob(delta)
		return

	if _target_tree == null or not is_instance_valid(_target_tree) or not bool(_target_tree.call("is_grown")):
		_target_tree = _find_nearest_grown_tree()
		_is_chopping = false
		if _target_tree == null:
			_reset_axe_and_bob(delta)
			return

	var stop_pos: Vector3 = _target_tree.global_position + Vector3(1.15, 0.0, 0.65)
	var dist: float = Vector2(stop_pos.x - global_position.x, stop_pos.z - global_position.z).length()

	if dist > 0.25:
		_is_chopping = false
		var speed: float = 3.6 + float(lvl) * 0.4
		_move_toward_xz(stop_pos, speed, delta)
		_walk_bob_time += delta * 12.0
		model_holder.position.y = absf(sin(_walk_bob_time)) * 0.14
		if _axe_pivot:
			_axe_pivot.rotation_degrees.z = lerpf(_axe_pivot.rotation_degrees.z, 0.0, delta * 8.0)
	else:
		_is_chopping = true
		model_holder.position.y = 0.0
		_face_target(_target_tree.global_position)
		if _axe_pivot:
			_walk_bob_time += delta * 11.0
			_axe_pivot.rotation_degrees.z = sin(_walk_bob_time) * 48.0

		var interval: float = maxf(0.45, EconomyDB.get_worker_interval(&"lumberjack", lvl) * 0.35)
		_action_timer += delta
		if _action_timer >= interval:
			_action_timer = 0.0
			var felled: bool = bool(_target_tree.call("chop_by_worker", 0.36 + 0.06 * float(lvl - 1)))
			if felled:
				_target_tree = null


func _tick_patrol(delta: float, speed: float) -> void:
	if _patrol_points.is_empty():
		return
	var target: Vector3 = _patrol_points[_patrol_index]
	var dist: float = Vector2(target.x - global_position.x, target.z - global_position.z).length()
	if dist <= 0.25:
		_patrol_index = (_patrol_index + 1) % _patrol_points.size()
		return

	_move_toward_xz(target, speed, delta)
	_walk_bob_time += delta * 10.0
	if worker_id == &"forester":
		model_holder.position.y = absf(sin(_walk_bob_time)) * 0.1


func _move_toward_xz(target: Vector3, speed: float, delta: float) -> void:
	var dir: Vector3 = target - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	global_position += dir * speed * delta
	global_position.y = target.y
	_face_target(target)


func _face_target(target: Vector3) -> void:
	var dx: float = target.x - global_position.x
	var dz: float = target.z - global_position.z
	if absf(dx) > 0.01 or absf(dz) > 0.01:
		# Models face +X by default, so yaw = atan2(-dz, dx)
		model_holder.rotation.y = atan2(-dz, dx)


func _find_nearest_grown_tree() -> Node3D:
	var best: Node3D = null
	var best_dist: float = INF
	for t: Node3D in _trees:
		if is_instance_valid(t) and bool(t.call("is_grown")):
			var d: float = global_position.distance_squared_to(t.global_position)
			if d < best_dist:
				best_dist = d
				best = t
	return best


func _reset_axe_and_bob(delta: float) -> void:
	model_holder.position.y = lerpf(model_holder.position.y, 0.0, delta * 8.0)
	if _axe_pivot:
		_axe_pivot.rotation_degrees.z = lerpf(_axe_pivot.rotation_degrees.z, 0.0, delta * 8.0)
