extends Node3D

## Vast Low-Poly 3D Isometric Sawmill valley landscape (no visible blue sky edges).
## Wide separation between West Forest Logging Camp, Roadside Log Yard, and Factory plot,
## plus generous 7.6-unit spacing between machines so workers physically carry wood between stations!

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

const SLAB_TOP_Y: float = 0.18
const ROAD_Z: float = 8.0
const LOG_YARD_POS: Vector3 = Vector3(-19.5, 0.08, 4.2)
const FACTORY_DROP_POS: Vector3 = Vector3(-4.8, SLAB_TOP_Y, 1.8)

const TREE_SLOTS: Array[Vector3] = [
	Vector3(-29.2, 0.0, -4.4),
	Vector3(-24.4, 0.0, -4.8),
	Vector3(-29.6, 0.0, -0.2),
	Vector3(-24.6, 0.0, -0.4),
	Vector3(-28.8, 0.0, 3.8),
	Vector3(-24.0, 0.0, 3.5)
]

const STATION_PADS: Dictionary = {
	&"debarker": Vector3(-1.8, SLAB_TOP_Y, -0.4),
	&"sawmill": Vector3(5.8, SLAB_TOP_Y, -0.4),
	&"planer": Vector3(13.4, SLAB_TOP_Y, -0.4),
	&"workshop": Vector3(21.0, SLAB_TOP_Y, -0.4),
	&"boiler": Vector3(-1.8, SLAB_TOP_Y, -5.8),
	&"sawdust_press": Vector3(5.8, SLAB_TOP_Y, -5.8),
	&"loading_dock": Vector3(21.0, SLAB_TOP_Y, 3.8)
}

@onready var terrain_root: Node3D = $Terrain
@onready var conveyors_root: Node3D = $Conveyors
@onready var props_root: Node3D = $Props
@onready var iso_camera: Node3D = $IsoCamera
@onready var reset_btn: Button = $Overlay/HintPanel/HBox/ResetBtn


func _ready() -> void:
	_build_vast_landscape()
	_build_forest_and_slab()
	_build_road()
	_build_worker_walkways()
	_build_pad_markers()
	_build_decorative_props()

	if reset_btn:
		reset_btn.pressed.connect(func() -> void: iso_camera.call("reset_view"))


func _build_vast_landscape() -> void:
	# Continuous ground plane spanning far beyond max zoom/pan in all directions
	terrain_root.add_child(MeshFactory.make_box(Vector3(360.0, 1.0, 360.0), Color("#36632a"), Vector3(-2.0, -0.5, 0.0), 0.96))
	# Central brighter sunny clearing meadow spanning distant forest + haul road + wide factory
	terrain_root.add_child(MeshFactory.make_box(Vector3(96.0, 0.04, 40.0), Color("#3f7331"), Vector3(-2.0, 0.005, 0.5), 0.94))

	# Gentle distant stepped hills framing north & south — NEVER overlapping the asphalt road (z = 8.0)!
	var hills: Array = [
		# North ridges behind the woodland (z <= -24)
		[Vector3(-58.0, 1.0, -34.0), Vector3(36.0, 2.2, 16.0), Color("#2c5423")],
		[Vector3(-22.0, 1.2, -36.0), Vector3(44.0, 2.6, 16.0), Color("#284e20")],
		[Vector3(24.0, 1.1, -35.0), Vector3(48.0, 2.4, 16.0), Color("#2b5322")],
		[Vector3(64.0, 0.9, -32.0), Vector3(34.0, 2.0, 16.0), Color("#2e5824")],
		# South ridges far below the road (z >= 26)
		[Vector3(-44.0, 0.5, 32.0), Vector3(40.0, 1.2, 14.0), Color("#2e5825")],
		[Vector3(4.0, 0.45, 33.0), Vector3(48.0, 1.1, 14.0), Color("#305c27")],
		[Vector3(52.0, 0.5, 32.0), Vector3(42.0, 1.2, 14.0), Color("#2b5423")]
	]
	for h in hills:
		terrain_root.add_child(MeshFactory.make_box(h[1], h[2], h[0], 0.95))


func _build_forest_and_slab() -> void:
	# Rich moss grass pad for the distant logging camp (far West)
	terrain_root.add_child(MeshFactory.make_box(Vector3(11.6, 0.08, 13.0), Color("#2d5e24"), Vector3(-26.8, 0.04, -0.4), 0.94))

	# Dirt trail connecting forest loggers -> Roadside Log Yard
	terrain_root.add_child(MeshFactory.make_box(Vector3(6.0, 0.06, 2.4), Color("#73573b"), Vector3(-22.2, 0.03, 3.9), 0.94))

	# Roadside Log Yard gravel staging pad right beside the road!
	terrain_root.add_child(MeshFactory.make_box(Vector3(5.2, 0.1, 3.0), Color("#6e6559"), Vector3(LOG_YARD_POS.x, 0.05, LOG_YARD_POS.z), 0.92))
	terrain_root.add_child(MeshFactory.make_box(Vector3(5.5, 0.06, 3.3), Color("#a17745"), Vector3(LOG_YARD_POS.x, 0.03, LOG_YARD_POS.z), 0.9))

	# Long gravel haul driveway connecting Roadside Log Yard -> Factory Gate & Dock apron
	terrain_root.add_child(MeshFactory.make_box(Vector3(16.6, 0.07, 2.4), Color("#666058"), Vector3(-11.4, 0.035, 4.2), 0.92))
	# Yellow dashed center guide strip for the log truck haul lane
	var gx: float = -16.6
	while gx <= -5.2:
		terrain_root.add_child(MeshFactory.make_box(Vector3(1.2, 0.02, 0.13), Color("#d4a020"), Vector3(gx, 0.075, 4.2), 0.85))
		gx += 2.4

	# Wide Factory concrete slab (x = -5.8 to +26.6, z = -8.6 to +5.4)
	terrain_root.add_child(MeshFactory.make_box(Vector3(32.4, SLAB_TOP_Y, 14.0), Color("#6f6b64"), Vector3(10.4, SLAB_TOP_Y * 0.5, -1.6), 0.92))
	# Slightly darker concrete curb border
	terrain_root.add_child(MeshFactory.make_box(Vector3(32.8, 0.08, 14.4), Color("#524f49"), Vector3(10.4, 0.04, -1.6), 0.94))

	# Front safety worker corridor stripe across the whole factory floor
	terrain_root.add_child(MeshFactory.make_box(Vector3(29.8, 0.02, 0.16), Color("#c9961f"), Vector3(10.4, SLAB_TOP_Y + 0.01, 2.55), 0.85))
	terrain_root.add_child(MeshFactory.make_box(Vector3(29.8, 0.02, 0.16), Color("#c9961f"), Vector3(10.4, SLAB_TOP_Y + 0.01, -2.55), 0.85))


func _build_road() -> void:
	# Raised sidewalk along front of yard & factory
	terrain_root.add_child(MeshFactory.make_box(Vector3(360.0, 0.14, 0.82), Color("#858077"), Vector3(-2.0, 0.07, 5.8), 0.92))
	# Continuous slate asphalt road running off both edges of the world
	terrain_root.add_child(MeshFactory.make_box(Vector3(360.0, 0.08, 3.6), Color("#252a32"), Vector3(-2.0, 0.04, ROAD_Z), 0.88))
	# Outer curb
	terrain_root.add_child(MeshFactory.make_box(Vector3(360.0, 0.14, 0.68), Color("#78746c"), Vector3(-2.0, 0.07, 10.12), 0.92))
	# Dashed white center lane markings across visible valley
	var x_pos: float = -100.0
	while x_pos <= 96.0:
		terrain_root.add_child(MeshFactory.make_box(Vector3(1.9, 0.02, 0.18), Color("#cbd1d9"), Vector3(x_pos, 0.09, ROAD_Z), 0.82))
		x_pos += 3.8


func _build_worker_walkways() -> void:
	# Clean painted floor lanes (NO magic automated conveyors — workers carry wood between stations!)
	var y: float = SLAB_TOP_Y + 0.015
	# Main horizontal worker walkway connecting Debarker -> Sawmill -> Planer -> Workshop
	conveyors_root.add_child(MeshFactory.make_box(Vector3(24.0, 0.02, 1.05), Color("#595650"), Vector3(9.6, y, 1.85), 0.94))
	var wx: float = -1.2
	while wx <= 20.6:
		conveyors_root.add_child(MeshFactory.make_box(Vector3(0.85, 0.025, 0.1), Color("#e5c04f"), Vector3(wx, y + 0.005, 1.85), 0.85))
		wx += 1.9

	# Side walkways connecting front row to Boiler / Press MDF in back row
	conveyors_root.add_child(MeshFactory.make_box(Vector3(0.95, 0.02, 4.4), Color("#595650"), Vector3(-1.8, y, -3.1), 0.94))
	conveyors_root.add_child(MeshFactory.make_box(Vector3(0.95, 0.02, 4.4), Color("#595650"), Vector3(5.8, y, -3.1), 0.94))
	conveyors_root.add_child(MeshFactory.make_box(Vector3(0.95, 0.02, 3.6), Color("#595650"), Vector3(21.0, y, 1.4), 0.94))


func _build_pad_markers() -> void:
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.7, 2.5), Color("#c27a3c"), Color("#5f5b55"), STATION_PADS[&"debarker"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.7, 2.5), Color("#3b82f6"), Color("#5f5b55"), STATION_PADS[&"sawmill"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.7, 2.5), Color("#14b8a6"), Color("#5f5b55"), STATION_PADS[&"planer"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(3.1, 2.7), Color("#f59e0b"), Color("#5f5b55"), STATION_PADS[&"workshop"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#ef4444"), Color("#5f5b55"), STATION_PADS[&"boiler"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#8b5cf6"), Color("#5f5b55"), STATION_PADS[&"sawdust_press"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(4.6, 2.6), Color("#22c55e"), Color("#58544e"), STATION_PADS[&"loading_dock"]))

	# Drop-off bay marker beside Debarker for the orange Log Carrier Truck
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.2, 2.0), Color("#ea580c"), Color("#58544e"), Vector3(-4.5, SLAB_TOP_Y, 1.8)))

	for slot: Vector3 in TREE_SLOTS:
		var marker: MeshInstance3D = MeshFactory.make_cylinder(0.85, 0.9, 0.05, Color("#264f1f"), 12, slot + Vector3(0, 0.07, 0))
		props_root.add_child(marker)


func _build_decorative_props() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242

	var ring_coords: Array[Vector3] = [
		# Back perimeter (-Z)
		Vector3(-36, 0, -11.5), Vector3(-31, 0, -12.0), Vector3(-26, 0, -10.8), Vector3(-20, 0, -11.4),
		Vector3(-14, 0, -11.0), Vector3(-8, 0, -12.2), Vector3(-2, 0, -11.8), Vector3(5, 0, -11.2),
		Vector3(12, 0, -12.0), Vector3(19, 0, -11.0), Vector3(25, 0, -11.6), Vector3(31, 0, -10.8),
		Vector3(37, 0, -11.5), Vector3(-28, 0, -18.0), Vector3(-18, 0, -18.6), Vector3(-8, 0, -19.0),
		Vector3(3, 0, -18.8), Vector3(14, 0, -18.2), Vector3(25, 0, -18.6), Vector3(35, 0, -19.2),
		# Left woodland (-X beyond the distant logging camp)
		Vector3(-34.2, 0, -3.5), Vector3(-36.5, 0, 1.5), Vector3(-34.0, 0, 4.0), Vector3(-39.5, 0, -1.8),
		Vector3(-41.0, 0, 3.2), Vector3(-39.2, 0, -7.2),
		# Scenic separator grove between Forest and Factory (behind the haul driveway)
		Vector3(-17.8, 0, -4.4), Vector3(-14.6, 0, -5.2), Vector3(-11.4, 0, -3.8), Vector3(-15.8, 0, -1.2),
		Vector3(-10.2, 0, -1.0),
		# Right woodland (+X)
		Vector3(30.8, 0, -4.4), Vector3(33.4, 0, -1.0), Vector3(32.0, 0, 3.2), Vector3(37.0, 0, -4.2),
		Vector3(38.5, 0, 1.4), Vector3(35.8, 0, -8.0),
		# South treeline below the road (+Z)
		Vector3(-34.0, 0, 14.0), Vector3(-27.0, 0, 14.5), Vector3(-20.0, 0, 13.8), Vector3(-13.0, 0, 14.6),
		Vector3(-6.0, 0, 13.8), Vector3(1.0, 0, 14.4), Vector3(8.0, 0, 13.9), Vector3(15.0, 0, 14.6),
		Vector3(22.0, 0, 13.8), Vector3(29.0, 0, 14.5), Vector3(36.0, 0, 14.0),
		Vector3(-28.0, 0, 19.5), Vector3(-16.0, 0, 20.2), Vector3(-4.0, 0, 19.8), Vector3(10.0, 0, 20.4),
		Vector3(24.0, 0, 19.6)
	]

	var shades: Array[Color] = [
		Color("#1f5a23"), Color("#246628"), Color("#2b722f"), Color("#1a4d1e")
	]
	for pos: Vector3 in ring_coords:
		var scale_f: float = rng.randf_range(0.92, 1.38)
		var col: Color = shades[rng.randi() % shades.size()]
		var t: Node3D = MeshFactory.build_pine_tree(col, Color("#57351a"), scale_f)
		t.position = pos + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		props_root.add_child(t)

	# Cozy ranch fence along rear & far-west forest perimeter
	props_root.add_child(MeshFactory.build_fence_line(Vector3(-33.0, 0, -8.8), Vector3(28.0, 0, -8.8), 2.8))
	props_root.add_child(MeshFactory.build_fence_line(Vector3(-33.0, 0, -8.8), Vector3(-33.0, 0, 5.2), 2.8))

	# Preview delivery truck parked squarely on the asphalt road (removed cleanly at runtime by game_world_3d)
	var truck: Node3D = MeshFactory.build_truck_model(Color("#2563eb"))
	truck.position = Vector3(21.0, 0.08, ROAD_Z)
	props_root.add_child(truck)

	# Low-poly boulders in far-west forest corner
	var rock1: MeshInstance3D = MeshFactory.make_box(Vector3(0.95, 0.48, 0.72), Color("#6c727c"), Vector3(-31.2, 0.24, 4.2))
	rock1.rotation_degrees = Vector3(0, 22, 6)
	props_root.add_child(rock1)
	var rock2: MeshInstance3D = MeshFactory.make_box(Vector3(0.58, 0.32, 0.52), Color("#7d838c"), Vector3(-30.4, 0.16, 4.6))
	rock2.rotation_degrees = Vector3(4, -30, 0)
	props_root.add_child(rock2)
