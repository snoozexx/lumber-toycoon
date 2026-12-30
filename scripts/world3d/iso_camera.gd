extends Node3D

## Smooth Orthographic Isometric Camera3D rig ala Lumber Inc.
## Uses Yaw (IsoCamera) -> PitchPivot (-35.264 deg) -> Camera3D offset (+Z)
## so the center ray always hits global_position on the y=0 ground plane!

@export var default_position: Vector3 = Vector3(-2.5, 0.0, 0.5)
@export var default_zoom: float = 38.0
@export var min_zoom: float = 10.0
@export var max_zoom: float = 58.0
@export var pan_bounds_min: Vector2 = Vector2(-28.0, -10.5)
@export var pan_bounds_max: Vector2 = Vector2(24.0, 9.5)
@export var keyboard_pan_speed: float = 18.0
@export var allow_left_drag: bool = true

@onready var pitch_pivot: Node3D = $PitchPivot
@onready var camera: Camera3D = $PitchPivot/Camera3D

var _target_pos: Vector3 = Vector3.ZERO
var _target_zoom: float = 26.5
var _is_dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_target_pos = default_position
	_target_zoom = default_zoom
	global_position = default_position
	rotation_degrees = Vector3(0.0, 45.0, 0.0)
	pitch_pivot.rotation_degrees = Vector3(-35.264, 0.0, 0.0)
	camera.position = Vector3(0.0, 0.0, 42.0)
	camera.rotation_degrees = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = default_zoom


func _process(delta: float) -> void:
	var move_input: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_input.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_input.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_input.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_input.y += 1.0

	if move_input != Vector2.ZERO:
		move_input = move_input.normalized()
		var scale_factor: float = (_target_zoom / default_zoom)
		_apply_screen_pan(move_input * keyboard_pan_speed * scale_factor * delta)

	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
		_target_zoom = clampf(_target_zoom - 14.0 * delta, min_zoom, max_zoom)
	if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
		_target_zoom = clampf(_target_zoom + 14.0 * delta, min_zoom, max_zoom)

	var t: float = clampf(delta * 10.0, 0.0, 1.0)
	global_position = global_position.lerp(_target_pos, t)
	camera.size = lerpf(camera.size, _target_zoom, t)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom - 1.8, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom + 1.8, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_dragging = mb.pressed
			_last_drag_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and (allow_left_drag or Input.is_key_pressed(KEY_SHIFT)):
			_is_dragging = mb.pressed
			_last_drag_pos = mb.position
	elif event is InputEventMouseMotion and _is_dragging:
		var mm: InputEventMouseMotion = event
		var delta_px: Vector2 = mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		var world_per_px: float = camera.size / maxf(300.0, get_viewport().get_visible_rect().size.y)
		_apply_screen_pan(Vector2(-delta_px.x, -delta_px.y) * world_per_px)
	elif event is InputEventPanGesture:
		var pg: InputEventPanGesture = event
		var world_per_unit: float = (camera.size / 18.0) * 0.45
		_apply_screen_pan(pg.delta * world_per_unit)
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event
		if mg.factor > 0.01:
			_target_zoom = clampf(_target_zoom / mg.factor, min_zoom, max_zoom)


func _apply_screen_pan(screen_dir: Vector2) -> void:
	var right_xz: Vector3 = Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var back_xz: Vector3 = Vector3(basis.z.x, 0.0, basis.z.z).normalized()
	_target_pos += right_xz * screen_dir.x + back_xz * (screen_dir.y * 1.414)
	_target_pos.x = clampf(_target_pos.x, pan_bounds_min.x, pan_bounds_max.x)
	_target_pos.z = clampf(_target_pos.z, pan_bounds_min.y, pan_bounds_max.y)


func reset_view() -> void:
	_target_pos = default_position
	_target_zoom = default_zoom


func smooth_focus(world_pos: Vector3, zoom_size: float = 16.0) -> void:
	_target_pos = Vector3(
		clampf(world_pos.x, pan_bounds_min.x, pan_bounds_max.x),
		0.0,
		clampf(world_pos.z, pan_bounds_min.y, pan_bounds_max.y)
	)
	_target_zoom = clampf(zoom_size, min_zoom, max_zoom)
