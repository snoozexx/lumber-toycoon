extends Node2D

## Loading Dock & Delivery Truck station.
## Automatically dispatches finished products from GameState inventory for cash.

@onready var truck_sprite: Sprite2D = $TruckSprite
@onready var stock_label: Label = $Card/StockLabel
@onready var status_label: Label = $Card/StatusLabel
@onready var progress_bar: ProgressBar = $Card/ProgressBar
@onready var dispatch_button: Button = $DispatchButton

var is_dispatching: bool = false
var auto_timer: float = 0.0
var _truck_home_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_truck_home_pos = truck_sprite.position
	dispatch_button.pressed.connect(_try_dispatch_now)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _refresh_stock())
	EventBus.active_recipe_changed.connect(func(_id: StringName) -> void: _refresh_stock())
	EventBus.state_loaded.connect(_refresh_stock)
	_refresh_stock()


func _process(delta: float) -> void:
	if is_dispatching:
		return

	var total_ready: int = _get_total_finished_products()
	if total_ready <= 0:
		auto_timer = 0.0
		progress_bar.value = 0.0
		status_label.text = "Menunggu produk"
		return

	var truck_lvl: int = GameState.get_machine_level(&"truck")
	var base_interval: float = EconomyDB.get_machine_process_time(&"truck", truck_lvl)
	var weather_info: Dictionary = EconomyDB.WEATHER_EVENTS.get(GameState.active_weather, {})
	var weather_mult: float = float(weather_info.get("truck_mult", 1.0))
	var interval: float = base_interval / maxf(0.4, weather_mult)

	auto_timer += delta
	progress_bar.value = clampf((auto_timer / interval) * 100.0, 0.0, 100.0)
	status_label.text = "Muat barang..."

	if auto_timer >= interval:
		auto_timer = 0.0
		_dispatch_truck()


func _try_dispatch_now() -> void:
	if is_dispatching:
		return
	if _get_total_finished_products() > 0:
		auto_timer = 0.0
		_dispatch_truck()


func _get_total_finished_products() -> int:
	var total: int = 0
	for pid: StringName in EconomyDB.RECIPE_ORDER:
		total += GameState.get_item_count(pid)
	return total


func _dispatch_truck() -> void:
	var max_load: int = 3 + GameState.get_machine_level(&"truck")
	var sold_value: int = 0
	var loaded_count: int = 0

	for pid: StringName in EconomyDB.RECIPE_ORDER:
		if loaded_count >= max_load:
			break
		var have: int = GameState.get_item_count(pid)
		if have > 0:
			var take: int = mini(have, max_load - loaded_count)
			sold_value += GameState.sell_item(pid, take, global_position + Vector2(0, -68))
			loaded_count += take

	if loaded_count <= 0:
		return

	is_dispatching = true
	progress_bar.value = 100.0
	status_label.text = "Kirim %d unit (+$%d)" % [loaded_count, sold_value]
	_refresh_stock()

	var tween: Tween = create_tween()
	tween.tween_property(truck_sprite, "position", _truck_home_pos + Vector2(220, 0), 0.75) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		truck_sprite.position = _truck_home_pos + Vector2(220, 0)
	)
	tween.tween_property(truck_sprite, "position", _truck_home_pos, 0.75) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		is_dispatching = false
		_refresh_stock()
	)


func _refresh_stock() -> void:
	var active_count: int = GameState.get_item_count(GameState.active_recipe)
	var total: int = _get_total_finished_products()
	var prod_name: String = EconomyDB.get_item_name(GameState.active_recipe)
	stock_label.text = "%s: %d (Total: %d)" % [prod_name, active_count, total]
