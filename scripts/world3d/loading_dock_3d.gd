extends Node3D

## 3D Loading Dock with visible stacked cargo crates and realistic flatbed delivery truck.
## Uses truck_holder.top_level = true so moving the dock never pushes the truck off the asphalt!

signal items_sold(item_id: StringName, count: int)

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

@export var road_z: float = 8.0

@onready var dock_visuals: Node3D = $DockVisuals
@onready var cargo_stack: Node3D = $CargoStack
@onready var truck_holder: Node3D = $TruckHolder
@onready var hit_area: Area3D = $HitArea

var is_dispatching: bool = false
var auto_timer: float = 0.0
var delivered_raw_logs: int = 0
var _truck_node: Node3D = null
var _last_visible_crates: int = -1


func _ready() -> void:
	hit_area.input_event.connect(_on_input_event)
	_build_dock_visuals()
	_refresh_cargo_stack()

	# Keep truck independent of parent transforms so it stays squarely on the asphalt lane!
	truck_holder.top_level = true
	_truck_node = MeshFactory.build_truck_model(Color("#2f7cf6"))
	truck_holder.add_child(_truck_node)
	call_deferred("_align_truck_to_road")

	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _refresh_cargo_stack())
	EventBus.active_recipe_changed.connect(func(_id: StringName) -> void: _refresh_cargo_stack())
	EventBus.state_loaded.connect(_refresh_cargo_stack)


func _align_truck_to_road() -> void:
	truck_holder.global_position = Vector3(global_position.x, 0.08, road_z)
	truck_holder.rotation = Vector3.ZERO


func _build_dock_visuals() -> void:
	dock_visuals.add_child(MeshFactory.make_box(Vector3(4.4, 0.55, 2.3), Color("#9e9485"), Vector3(0, 0.275, 0), 0.88))
	dock_visuals.add_child(MeshFactory.make_box(Vector3(4.55, 0.14, 2.45), Color("#c29258"), Vector3(0, 0.58, 0), 0.82))
	dock_visuals.add_child(MeshFactory.make_box(Vector3(1.25, 0.22, 0.16), Color("#16a34a"), Vector3(-1.25, 0.4, 1.18), 0.7))
	dock_visuals.add_child(MeshFactory.make_box(Vector3(1.25, 0.22, 0.16), Color("#16a34a"), Vector3(1.25, 0.4, 1.18), 0.7))
	dock_visuals.add_child(MeshFactory.make_box(Vector3(0.18, 2.1, 0.18), Color("#475569"), Vector3(-2.0, 1.6, -0.95), 0.6, 0.35))
	dock_visuals.add_child(MeshFactory.make_box(Vector3(0.18, 2.1, 0.18), Color("#475569"), Vector3(2.0, 1.6, -0.95), 0.6, 0.35))
	dock_visuals.add_child(MeshFactory.make_box(Vector3(4.6, 0.18, 2.4), Color("#2563eb"), Vector3(0, 2.68, -0.1), 0.55, 0.15))


func _process(delta: float) -> void:
	if WorkerManager.has_auto_claim_orders():
		for i in range(GameState.active_orders.size()):
			var order: Dictionary = GameState.active_orders[i]
			var req_item: StringName = StringName(String(order.get("item_id", "")))
			var req_qty: int = int(order.get("qty", 1))
			if GameState.get_item_count(req_item) >= req_qty:
				GameState.complete_order(i)
				break

	if is_dispatching:
		return
	if _get_total_surplus() <= 0:
		auto_timer = 0.0
		return

	var truck_lvl: int = GameState.get_machine_level(&"truck")
	var base_interval: float = EconomyDB.get_machine_process_time(&"truck", truck_lvl)
	var weather_info: Dictionary = EconomyDB.WEATHER_EVENTS.get(GameState.active_weather, {})
	var weather_mult: float = float(weather_info.get("truck_mult", 1.0))
	var handling_mult: float = WorkerManager.get_warehouse_handling_bonus() * WorkerManager.get_machine_manager_bonus(&"truck")
	var interval: float = maxf(1.8, base_interval / maxf(0.4, weather_mult * handling_mult))

	auto_timer += delta
	if auto_timer >= interval:
		auto_timer = 0.0
		_dispatch_truck()


func _on_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not is_dispatching and _get_total_finished_products() > 0:
				auto_timer = 0.0
				_dispatch_truck(true)
			get_viewport().set_input_as_handled()


func get_progress_ratio() -> float:
	if is_dispatching or _get_total_surplus() <= 0:
		return 0.0
	var truck_lvl: int = GameState.get_machine_level(&"truck")
	var base_interval: float = EconomyDB.get_machine_process_time(&"truck", truck_lvl)
	var weather_info: Dictionary = EconomyDB.WEATHER_EVENTS.get(GameState.active_weather, {})
	var weather_mult: float = float(weather_info.get("truck_mult", 1.0))
	var handling_mult: float = WorkerManager.get_warehouse_handling_bonus() * WorkerManager.get_machine_manager_bonus(&"truck")
	var interval: float = maxf(1.8, base_interval / maxf(0.4, weather_mult * handling_mult))
	return clampf(auto_timer / maxf(0.2, interval), 0.0, 1.0)


func get_status_text() -> String:
	var total: int = _get_total_finished_products()
	var surplus: int = _get_total_surplus()
	if is_dispatching:
		return "Mengirim..."
	if total > 0 and surplus == 0:
		return "Dock: %d (Tahan Kontrak)" % total
	return "Dock: %d siap" % total


func receive_raw_logs(count: int) -> void:
	delivered_raw_logs += maxi(0, count)
	_last_visible_crates = -1
	_refresh_cargo_stack()


func _get_sellable_items() -> Array[StringName]:
	var items: Array[StringName] = []
	for pid: StringName in EconomyDB.RECIPE_ORDER:
		items.append(pid)
	if not GameState.is_machine_built(&"workshop"):
		if GameState.is_machine_built(&"sawdust_press"):
			items.append(&"mdf")
		items.append(&"smooth_plank")
	if not GameState.is_machine_built(&"planer"):
		items.append(&"rough_plank")
	if not GameState.is_machine_built(&"sawmill"):
		items.append(&"debarked_log")
	if not GameState.is_machine_built(&"debarker"):
		items.append(&"raw_log")
	return items


func _get_total_finished_products() -> int:
	var total: int = 0
	for item_id: StringName in _get_sellable_items():
		var cnt: int = GameState.get_item_count(item_id)
		if item_id == &"raw_log":
			cnt = mini(cnt, delivered_raw_logs)
		total += cnt
	return total


func _get_surplus_for_sale(item_id: StringName) -> int:
	var have: int = GameState.get_item_count(item_id)
	if item_id == &"raw_log":
		have = mini(have, delivered_raw_logs)
	var reserved: int = GameState.get_reserved_count(item_id)
	return maxi(0, have - reserved)


func _get_total_surplus() -> int:
	var total: int = 0
	for item_id: StringName in _get_sellable_items():
		total += _get_surplus_for_sale(item_id)
	return total


func _dispatch_truck(force_all: bool = false) -> void:
	var max_load: int = 3 + GameState.get_machine_level(&"truck")
	var loaded_count: int = 0
	var total_earned: int = 0
	for item_id: StringName in _get_sellable_items():
		if loaded_count >= max_load:
			break
		var available: int = GameState.get_item_count(item_id) if force_all else _get_surplus_for_sale(item_id)
		if item_id == &"raw_log" and not force_all:
			available = mini(available, delivered_raw_logs)
		if available > 0:
			var take: int = mini(available, max_load - loaded_count)
			if item_id == &"raw_log":
				delivered_raw_logs = maxi(0, delivered_raw_logs - take)
			total_earned += GameState.sell_item(item_id, take)
			loaded_count += take
			items_sold.emit(item_id, take)

	if loaded_count <= 0:
		return

	EventBus.floating_cash_3d_requested.emit(global_position + Vector3(0, 2.8, 0), "+$%d" % total_earned, Color("#4ade80"))

	is_dispatching = true
	_refresh_cargo_stack()

	var home_x: float = global_position.x
	var cruise_speed: float = 7.2
	var exit_x: float = 72.0
	var enter_x: float = -72.0
	var accel_x: float = home_x + 6.0
	var brake_x: float = home_x - 8.0

	var tween: Tween = create_tween()
	# Pull out gently from Loading Dock, then cruise steadily off the far-right end of the road
	tween.tween_property(truck_holder, "global_position:x", accel_x, 1.4) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN)
	tween.tween_property(truck_holder, "global_position:x", exit_x, (exit_x - accel_x) / cruise_speed) \
		.set_trans(Tween.TRANS_LINEAR)
	tween.tween_interval(0.75)
	# Re-enter cleanly from the far-left end of the road (beyond the forest)
	tween.tween_callback(func() -> void:
		truck_holder.global_position = Vector3(enter_x, 0.08, road_z)
	)
	tween.tween_property(truck_holder, "global_position:x", brake_x, (brake_x - enter_x) / cruise_speed) \
		.set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(truck_holder, "global_position:x", home_x, 1.8) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		is_dispatching = false
		_refresh_cargo_stack()
	)


func _refresh_cargo_stack() -> void:
	var visible_count: int = mini(6, _get_total_finished_products())
	if visible_count == _last_visible_crates:
		return
	_last_visible_crates = visible_count

	for child in cargo_stack.get_children():
		child.queue_free()

	var offsets: Array[Vector3] = [
		Vector3(-1.1, 0.65, -0.2),
		Vector3(-0.3, 0.65, -0.2),
		Vector3(0.5, 0.65, -0.2),
		Vector3(-0.7, 1.32, -0.2),
		Vector3(0.1, 1.32, -0.2),
		Vector3(-0.3, 1.98, -0.2)
	]
	var display_item: StringName = GameState.active_recipe
	if not GameState.is_machine_built(&"workshop"):
		if GameState.is_machine_built(&"planer"):
			display_item = &"smooth_plank"
		elif GameState.is_machine_built(&"sawmill"):
			display_item = &"rough_plank"
		elif GameState.is_machine_built(&"debarker"):
			display_item = &"debarked_log"
		else:
			display_item = &"raw_log"
	for i in range(visible_count):
		var crate: Node3D = MeshFactory.build_item_model(display_item)
		crate.position = offsets[i]
		cargo_stack.add_child(crate)
