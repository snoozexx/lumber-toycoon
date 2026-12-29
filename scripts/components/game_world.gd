extends Node2D

## Main playable sawmill scene (Fase 2 Milestone 1).
## Connects Forest -> Debarker -> Sawmill -> Planer -> Workshop -> Loading Dock
## plus zero-waste branches (Bark -> Boiler, Sawdust -> Sawdust Press).

const WOOD_ITEM_SCENE: PackedScene = preload("res://scenes/entities/wood_item.tscn")

@onready var items_layer: Node2D = $ItemsLayer
@onready var fx_layer: Node2D = $FxLayer
@onready var forest_group: Node2D = $ForestZone/Trees

@onready var debarker: Node2D = $Stations/Debarker
@onready var sawmill: Node2D = $Stations/Sawmill
@onready var planer: Node2D = $Stations/Planer
@onready var workshop: Node2D = $Stations/Workshop
@onready var boiler: Node2D = $Stations/Boiler
@onready var sawdust_press: Node2D = $Stations/SawdustPress
@onready var loading_dock: Node2D = $Stations/LoadingDock

var _trees: Array[Node2D] = []


func _ready() -> void:
	for child in forest_group.get_children():
		if child is Node2D:
			_trees.append(child)
			child.connect("log_harvested", _on_log_harvested)
			child.connect("state_changed", _update_eco_ratio)

	debarker.connect("output_ready", _on_debarker_output)
	debarker.connect("byproduct_ready", _on_debarker_byproduct)
	sawmill.connect("output_ready", _on_sawmill_output)
	sawmill.connect("byproduct_ready", _on_sawmill_byproduct)
	planer.connect("output_ready", _on_planer_output)
	workshop.connect("output_ready", _on_workshop_output)
	sawdust_press.connect("output_ready", _on_mdf_output)

	EventBus.floating_cash_requested.connect(_spawn_floating_text)
	_update_eco_ratio()


func _get_wood_tint() -> Color:
	var tier_info: Dictionary = EconomyDB.WOOD_TIERS.get(GameState.active_wood_tier, EconomyDB.WOOD_TIERS[&"pine"])
	return tier_info.get("wood_tint", Color.WHITE)


func _spawn_traveling_item(item_id: StringName, points: Array[Vector2], duration: float, on_arrived: Callable) -> void:
	var item: Node2D = WOOD_ITEM_SCENE.instantiate() as Node2D
	items_layer.add_child(item)
	item.call("setup", item_id, _get_wood_tint())
	item.call("travel_along", points, duration, on_arrived)


func _on_log_harvested(origin_pos: Vector2, _tier_id: StringName) -> void:
	GameState.add_item(&"raw_log", 1)
	var dest: Vector2 = debarker.global_position
	var mid: Vector2 = Vector2((origin_pos.x + dest.x) * 0.5, dest.y)
	_spawn_traveling_item(&"raw_log", [origin_pos, mid, dest], 0.85, func() -> void:
		debarker.call("enqueue_item", &"raw_log", 1)
	)


func _on_debarker_output(source_pos: Vector2, item_id: StringName, _count: int) -> void:
	_spawn_traveling_item(item_id, [source_pos, sawmill.global_position], 0.65, func() -> void:
		sawmill.call("enqueue_item", item_id, 1)
	)


func _on_debarker_byproduct(source_pos: Vector2, item_id: StringName, _count: int) -> void:
	_spawn_traveling_item(item_id, [source_pos, boiler.global_position], 0.75, func() -> void:
		boiler.call("enqueue_item", item_id, 1)
	)


func _on_sawmill_output(source_pos: Vector2, item_id: StringName, count: int) -> void:
	for i in range(count):
		var delay: float = float(i) * 0.16
		var timer: SceneTreeTimer = get_tree().create_timer(delay)
		timer.timeout.connect(func() -> void:
			_spawn_traveling_item(item_id, [source_pos, planer.global_position], 0.65, func() -> void:
				planer.call("enqueue_item", item_id, 1)
			)
		)


func _on_sawmill_byproduct(source_pos: Vector2, item_id: StringName, _count: int) -> void:
	_spawn_traveling_item(item_id, [source_pos, sawdust_press.global_position], 0.75, func() -> void:
		sawdust_press.call("enqueue_item", item_id, 1)
	)


func _on_planer_output(source_pos: Vector2, item_id: StringName, _count: int) -> void:
	_spawn_traveling_item(item_id, [source_pos, workshop.global_position], 0.65, func() -> void:
		workshop.call("enqueue_item", item_id, 1)
	)


func _on_mdf_output(source_pos: Vector2, item_id: StringName, _count: int) -> void:
	var corner: Vector2 = Vector2(workshop.global_position.x - 105, source_pos.y)
	_spawn_traveling_item(item_id, [source_pos, corner, workshop.global_position], 0.9, func() -> void:
		workshop.call("enqueue_item", item_id, 1)
	)


func _on_workshop_output(source_pos: Vector2, item_id: StringName, _count: int) -> void:
	var dock_pos: Vector2 = loading_dock.global_position
	var turn: Vector2 = Vector2(dock_pos.x, source_pos.y)
	_spawn_traveling_item(item_id, [source_pos, turn, dock_pos], 0.85, Callable())


func _update_eco_ratio() -> void:
	if _trees.is_empty():
		return
	var alive: int = 0
	for tree: Node2D in _trees:
		if bool(tree.call("is_alive_for_eco")):
			alive += 1
	GameState.update_eco_ratio(float(alive) / float(_trees.size()))


func _spawn_floating_text(world_pos: Vector2, text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.modulate = color
	label.position = world_pos + Vector2(-28, -10)
	label.add_theme_font_size_override("font_size", 20)
	label.z_index = 40
	fx_layer.add_child(label)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 46.0, 0.9) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(label.queue_free)
