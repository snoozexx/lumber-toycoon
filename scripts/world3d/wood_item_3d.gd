extends Node3D

## 3D item gliding along sawmill conveyor waypoints.

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

@onready var model_holder: Node3D = $ModelHolder

var item_id: StringName = &"raw_log"


func setup(p_item_id: StringName, wood_tint: Color = Color.WHITE) -> void:
	item_id = p_item_id
	if not is_node_ready():
		await ready
	for child in model_holder.get_children():
		child.queue_free()
	var model: Node3D = MeshFactory.build_item_model(item_id, wood_tint)
	model_holder.add_child(model)


func travel_along(points: Array[Vector3], duration: float, on_arrived: Callable) -> void:
	if points.is_empty():
		if on_arrived.is_valid():
			on_arrived.call()
		queue_free()
		return

	global_position = points[0]
	var total_segments: int = points.size() - 1
	if total_segments <= 0:
		if on_arrived.is_valid():
			on_arrived.call()
		queue_free()
		return

	var seg_duration: float = maxf(0.18, duration / float(total_segments))
	var tween: Tween = create_tween()
	for i in range(1, points.size()):
		var next_pt: Vector3 = points[i]
		tween.tween_property(self, "global_position", next_pt, seg_duration) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		if on_arrived.is_valid():
			on_arrived.call()
		queue_free()
	)
