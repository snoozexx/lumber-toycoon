extends Node2D

## Reusable sawmill processing station with bounded input buffer, progress bar,
## click-to-boost burst, and output/byproduct signals.

signal output_ready(source_pos: Vector2, item_id: StringName, count: int)
signal byproduct_ready(source_pos: Vector2, item_id: StringName, count: int)

@export var machine_id: StringName = &"debarker"
@export var title_text: String = "Debarker"
@export var subtitle_text: String = "Kupas Kulit"
@export var accent_color: Color = Color("#3b82f6")

@onready var card: Panel = $Card
@onready var header_bar: ColorRect = $Card/HeaderBar
@onready var title_label: Label = $Card/TitleLabel
@onready var level_label: Label = $Card/LevelLabel
@onready var subtitle_label: Label = $Card/SubtitleLabel
@onready var queue_label: Label = $Card/QueueLabel
@onready var progress_bar: ProgressBar = $Card/ProgressBar
@onready var state_label: Label = $Card/StateLabel
@onready var icon_sprite: Sprite2D = $Card/IconSprite
@onready var click_button: Button = $ClickButton

var is_working: bool = false
var process_elapsed: float = 0.0
var process_duration: float = 2.0
var manual_boost_timer: float = 0.0
var current_output_item: StringName = &""
var _input_queue: int = 0
var _secondary_queue: int = 0
var _base_card_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_base_card_pos = card.position
	title_label.text = title_text
	subtitle_label.text = subtitle_text
	header_bar.color = accent_color

	click_button.pressed.connect(_on_clicked)
	EventBus.machine_upgraded.connect(_on_machine_upgraded)
	EventBus.active_recipe_changed.connect(_on_recipe_changed)
	EventBus.boiler_boost_changed.connect(_on_boiler_changed)
	EventBus.inventory_changed.connect(func(_id: StringName, _c: int) -> void: _refresh_labels())
	EventBus.state_loaded.connect(_refresh_labels)

	_update_icon()
	_refresh_labels()


func _process(delta: float) -> void:
	if manual_boost_timer > 0.0:
		manual_boost_timer = maxf(0.0, manual_boost_timer - delta)

	if machine_id == &"boiler":
		_update_boiler_visual()
		return

	if not is_working:
		if _can_start_cycle():
			_start_cycle()
		else:
			progress_bar.value = 0.0
			state_label.text = _get_idle_hint()
			return

	var speed_mult: float = GameState.get_global_speed_multiplier()
	if manual_boost_timer > 0.0:
		speed_mult *= 2.0

	process_elapsed += delta * speed_mult
	progress_bar.value = clampf((process_elapsed / maxf(0.1, process_duration)) * 100.0, 0.0, 100.0)
	state_label.text = "BOOST 2×" if manual_boost_timer > 0.0 else "Proses..."

	if process_elapsed >= process_duration:
		_finish_cycle()


func get_buffer_capacity() -> int:
	return EconomyDB.get_machine_buffer_capacity(machine_id, GameState.get_machine_level(machine_id))


func can_accept_item(count: int = 1) -> bool:
	return (_input_queue + count) <= get_buffer_capacity()


func enqueue_item(item_id: StringName, count: int = 1) -> bool:
	if machine_id == &"workshop" and item_id == &"sawdust":
		_secondary_queue += count
		_refresh_labels()
		return true
	if machine_id == &"workshop" and item_id == &"mdf":
		_secondary_queue += count
		_refresh_labels()
		return true

	_input_queue += count
	_refresh_labels()
	return true


func _can_start_cycle() -> bool:
	match machine_id:
		&"debarker":
			return _input_queue >= 1 and GameState.get_item_count(&"raw_log") >= 1
		&"sawmill":
			return _input_queue >= 1 and GameState.get_item_count(&"debarked_log") >= 1
		&"planer":
			return _input_queue >= 1 and GameState.get_item_count(&"rough_plank") >= 1
		&"sawdust_press":
			return GameState.get_item_count(&"sawdust") >= EconomyDB.MDF_SAWDUST_COST
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			if recipe.is_empty():
				return false
			var inputs: Dictionary = recipe.get("inputs", {})
			return GameState.has_items(inputs)
	return false


func _start_cycle() -> void:
	var level: int = GameState.get_machine_level(machine_id)
	process_elapsed = 0.0
	is_working = true
	process_duration = EconomyDB.get_machine_process_time(machine_id, level)

	match machine_id:
		&"debarker":
			_input_queue = maxi(0, _input_queue - 1)
			GameState.consume_items({&"raw_log": 1})
			current_output_item = &"debarked_log"
		&"sawmill":
			_input_queue = maxi(0, _input_queue - 1)
			GameState.consume_items({&"debarked_log": 1})
			current_output_item = &"rough_plank"
		&"planer":
			_input_queue = maxi(0, _input_queue - 1)
			GameState.consume_items({&"rough_plank": 1})
			current_output_item = &"smooth_plank"
		&"sawdust_press":
			_input_queue = maxi(0, _input_queue - EconomyDB.MDF_SAWDUST_COST)
			GameState.consume_items({&"sawdust": EconomyDB.MDF_SAWDUST_COST})
			current_output_item = &"mdf"
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			var inputs: Dictionary = recipe.get("inputs", {})
			var plank_need: int = int(inputs.get(&"smooth_plank", 2))
			_input_queue = maxi(0, _input_queue - plank_need)
			GameState.consume_items(inputs)
			var base_craft: float = float(recipe.get("craft_time", 3.0))
			var speed_factor: float = 1.0 + 0.24 * float(max(0, level - 1))
			process_duration = maxf(0.45, base_craft / speed_factor)
			current_output_item = GameState.active_recipe

	_play_pulse_tween()
	_refresh_labels()


func _finish_cycle() -> void:
	is_working = false
	process_elapsed = 0.0
	progress_bar.value = 0.0

	match machine_id:
		&"debarker":
			GameState.add_item(&"debarked_log", 1)
			GameState.add_item(&"bark", 1)
			EventBus.play_sfx.emit(&"debark")
			output_ready.emit(global_position, &"debarked_log", 1)
			byproduct_ready.emit(global_position, &"bark", 1)
		&"sawmill":
			GameState.add_item(&"rough_plank", 2)
			GameState.add_item(&"sawdust", 1)
			EventBus.play_sfx.emit(&"saw")
			output_ready.emit(global_position, &"rough_plank", 2)
			byproduct_ready.emit(global_position, &"sawdust", 1)
		&"planer":
			GameState.add_item(&"smooth_plank", 1)
			EventBus.play_sfx.emit(&"saw")
			output_ready.emit(global_position, &"smooth_plank", 1)
		&"sawdust_press":
			GameState.add_item(&"mdf", 1)
			EventBus.play_sfx.emit(&"craft")
			output_ready.emit(global_position, &"mdf", 1)
		&"workshop":
			var prod: StringName = current_output_item
			GameState.add_item(prod, 1)
			EventBus.play_sfx.emit(&"craft")
			output_ready.emit(global_position, prod, 1)

	_play_pulse_tween()
	_refresh_labels()


func _on_clicked() -> void:
	if machine_id == &"boiler":
		if not GameState.activate_boiler_boost():
			EventBus.toast_requested.emit(
				"Butuh %d Kulit Kayu untuk Overdrive!" % EconomyDB.BOILER_BARK_COST,
				Color("#fbbf24")
			)
		_play_pulse_tween()
		return

	manual_boost_timer = 3.0
	EventBus.machine_boost_clicked.emit(machine_id)
	EventBus.play_sfx.emit(&"click")
	_play_pulse_tween()


func _update_boiler_visual() -> void:
	var bark_count: int = GameState.get_item_count(&"bark")
	queue_label.text = "Kulit: %d" % bark_count
	if GameState.boiler_timer > 0.0:
		var pct: float = (GameState.boiler_timer / maxf(1.0, GameState.boiler_duration)) * 100.0
		progress_bar.value = clampf(pct, 0.0, 100.0)
		state_label.text = "AKTIF %.0fs" % GameState.boiler_timer
	else:
		progress_bar.value = 0.0
		state_label.text = "Klik: Overdrive (3)" if bark_count >= EconomyDB.BOILER_BARK_COST else "Butuh 3 Kulit"


func _get_idle_hint() -> String:
	match machine_id:
		&"debarker":
			return "Menunggu Log"
		&"sawmill":
			return "Menunggu Kupas"
		&"planer":
			return "Menunggu Papan"
		&"sawdust_press":
			return "Butuh %d Serbuk" % EconomyDB.MDF_SAWDUST_COST
		&"workshop":
			var recipe: Dictionary = EconomyDB.get_recipe(GameState.active_recipe)
			var need: int = int(recipe.get("inputs", {}).get(&"smooth_plank", 2))
			return "Butuh %d Halus" % need
	return "Siap"


func _update_icon() -> void:
	var icon_item: StringName = &"raw_log"
	match machine_id:
		&"debarker": icon_item = &"debarked_log"
		&"sawmill": icon_item = &"rough_plank"
		&"planer": icon_item = &"smooth_plank"
		&"workshop": icon_item = GameState.active_recipe
		&"boiler": icon_item = &"briquette"
		&"sawdust_press": icon_item = &"mdf"
	var path: String = EconomyDB.get_item_sprite(icon_item)
	if ResourceLoader.exists(path):
		icon_sprite.texture = load(path) as Texture2D


func _refresh_labels() -> void:
	var lvl: int = GameState.get_machine_level(machine_id)
	level_label.text = "Lv.%d" % lvl

	match machine_id:
		&"debarker":
			queue_label.text = "Stok: %d/%d" % [GameState.get_item_count(&"raw_log"), get_buffer_capacity()]
		&"sawmill":
			queue_label.text = "Stok: %d/%d" % [GameState.get_item_count(&"debarked_log"), get_buffer_capacity()]
		&"planer":
			queue_label.text = "Stok: %d/%d" % [GameState.get_item_count(&"rough_plank"), get_buffer_capacity()]
		&"sawdust_press":
			queue_label.text = "Serbuk: %d" % GameState.get_item_count(&"sawdust")
		&"workshop":
			var r_name: String = EconomyDB.get_item_name(GameState.active_recipe)
			subtitle_label.text = r_name
			queue_label.text = "Halus: %d" % GameState.get_item_count(&"smooth_plank")
		&"boiler":
			queue_label.text = "Kulit: %d" % GameState.get_item_count(&"bark")


func _on_machine_upgraded(id: StringName, _level: int) -> void:
	if id == machine_id:
		_refresh_labels()


func _on_recipe_changed(_product_id: StringName) -> void:
	if machine_id == &"workshop":
		_update_icon()
		_refresh_labels()


func _on_boiler_changed(_active: bool, _remaining: float, _duration: float) -> void:
	if machine_id == &"boiler":
		_update_boiler_visual()


func _play_pulse_tween() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(card, "position", _base_card_pos + Vector2(0, -3), 0.06)
	tween.tween_property(card, "position", _base_card_pos, 0.1)
