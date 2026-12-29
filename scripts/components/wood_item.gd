extends Node2D

## Visual item traveling smoothly along a conveyor path between stations.

@onready var sprite: Sprite2D = $Sprite2D

var item_id: StringName = &"raw_log"


func setup(p_item_id: StringName, wood_tint: Color = Color.WHITE) -> void:
	item_id = p_item_id
	if not is_node_ready():
		await ready
	var path: String = EconomyDB.get_item_sprite(item_id)
	if ResourceLoader.exists(path):
		sprite.texture = load(path) as Texture2D
	# Keep finished products/byproducts vibrant; tint raw/processed wood slightly by tier
	if item_id in [&"raw_log", &"debarked_log", &"rough_plank", &"smooth_plank"]:
		sprite.modulate = wood_tint.lerp(Color.WHITE, 0.35)
	else:
		sprite.modulate = Color.WHITE


func travel_along(points: Array[Vector2], duration: float, on_arrived: Callable) -> void:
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

	var seg_duration: float = maxf(0.15, duration / float(total_segments))
	var tween: Tween = create_tween()
	for i in range(1, points.size()):
		tween.tween_property(self, "global_position", points[i], seg_duration) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		if on_arrived.is_valid():
			on_arrived.call()
		queue_free()
	)
