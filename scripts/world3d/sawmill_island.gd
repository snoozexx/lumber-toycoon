extends Node3D

## Vast Low-Poly 3D Isometric Sawmill valley landscape (no visible blue sky edges).
## Features wide separation between the West Forest Logging Camp, the Roadside Log Yard,
## and the Factory plot so a dedicated Log Carrier Truck hauls timber along the road yard!

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

const SLAB_TOP_Y: float = 0.18
const ROAD_Z: float = 7.4
const LOG_YARD_POS: Vector3 = Vector3(-13.8, 0.08, 3.8)
const FACTORY_DROP_POS: Vector3 = Vector3(-4.6, SLAB_TOP_Y, 1.35)

const TREE_SLOTS: Array[Vector3] = [
	Vector3(-22.2, 0.0, -4.0),
	Vector3(-17.8, 0.0, -4.6),
	Vector3(-22.6, 0.0, 0.1),
	Vector3(-18.0, 0.0, -0.2),
	Vector3(-21.8, 0.0, 3.8),
	Vector3(-17.4, 0.0, 3.5)
]

const STATION_PADS: Dictionary = {
	&"debarker": Vector3(-1.6, SLAB_TOP_Y, -0.2),
	&"sawmill": Vector3(2.8, SLAB_TOP_Y, -0.2),
	&"planer": Vector3(7.2, SLAB_TOP_Y, -0.2),
	&"workshop": Vector3(11.6, SLAB_TOP_Y, -0.2),
	&"boiler": Vector3(-1.6, SLAB_TOP_Y, -4.8),
	&"sawdust_press": Vector3(2.8, SLAB_TOP_Y, -4.8),
	&"loading_dock": Vector3(11.6, SLAB_TOP_Y, 3.4)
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
	_build_conveyors()
	_build_pad_markers()
	_build_decorative_props()

	if reset_btn:
		reset_btn.pressed.connect(func() -> void: iso_camera.call("reset_view"))


func _build_vast_landscape() -> void:
	# Continuous ground plane spanning far beyond max zoom/pan in all directions
	terrain_root.add_child(MeshFactory.make_box(Vector3(260.0, 1.0, 260.0), Color("#36632a"), Vector3(-4.0, -0.5, 0.0), 0.96))
	# Central brighter sunny clearing meadow spanning forest + yard + sawmill plot
	terrain_root.add_child(MeshFactory.make_box(Vector3(62.0, 0.04, 32.0), Color("#3f7331"), Vector3(-4.5, 0.005, 0.2), 0.94))

	# Gentle distant stepped hills framing the valley
	var hills: Array = [
		[Vector3(-42.0, 0.8, -24.0), Vector3(28.0, 2.0, 16.0), Color("#2c5423")],
		[Vector3(-6.0, 1.1, -28.0), Vector3(52.0, 2.6, 16.0), Color("#284e20")],
		[Vector3(36.0, 0.9, -20.0), Vector3(28.0, 2.2, 22.0), Color("#2e5824")],
		[Vector3(-46.0, 0.6, 6.0), Vector3(22.0, 1.5, 36.0), Color("#2f5a26")],
		[Vector3(40.0, 0.5, 10.0), Vector3(24.0, 1.3, 34.0), Color("#2c5624")],
		[Vector3(-16.0, 0.4, 24.0), Vector3(42.0, 1.1, 14.0), Color("#305c27")],
		[Vector3(24.0, 0.35, 25.0), Vector3(32.0, 1.0, 16.0), Color("#2b5423")]
	]
	for h in hills:
		terrain_root.add_child(MeshFactory.make_box(h[1], h[2], h[0], 0.95))


func _build_forest_and_slab() -> void:
	# Rich moss grass pad for the distant logging camp (far West)
	terrain_root.add_child(MeshFactory.make_box(Vector3(10.8, 0.08, 12.6), Color("#2d5e24"), Vector3(-20.2, 0.04, -0.2), 0.94))

	# Dirt trail connecting forest loggers -> Roadside Log Yard
	terrain_root.add_child(MeshFactory.make_box(Vector3(4.6, 0.06, 2.4), Color("#73573b"), Vector3(-16.0, 0.03, 3.6), 0.94))

	# Roadside Log Yard gravel staging pad right beside the road!
	terrain_root.add_child(MeshFactory.make_box(Vector3(4.2, 0.1, 2.6), Color("#6e6559"), Vector3(LOG_YARD_POS.x, 0.05, LOG_YARD_POS.z), 0.92))
	terrain_root.add_child(MeshFactory.make_box(Vector3(4.45, 0.06, 2.85), Color("#a17745"), Vector3(LOG_YARD_POS.x, 0.03, LOG_YARD_POS.z), 0.9))

	# Wide gravel haul driveway connecting Roadside Log Yard -> Factory Intake & Dock apron
	terrain_root.add_child(MeshFactory.make_box(Vector3(12.2, 0.07, 2.2), Color("#666058"), Vector3(-8.4, 0.035, 3.8), 0.92))
	# Yellow dashed center guide strip for the log truck haul lane
	var gx: float = -11.4
	while gx <= -4.6:
		terrain_root.add_child(MeshFactory.make_box(Vector3(1.1, 0.02, 0.12), Color("#d4a020"), Vector3(gx, 0.075, 3.8), 0.85))
		gx += 2.2

	# Factory warm mid-gray concrete slab (starts at x = -5.6 so trucks park cleanly at x = -4.6!)
	terrain_root.add_child(MeshFactory.make_box(Vector3(20.8, SLAB_TOP_Y, 12.6), Color("#6f6b64"), Vector3(4.8, SLAB_TOP_Y * 0.5, -0.8), 0.92))
	# Slightly darker concrete curb border
	terrain_root.add_child(MeshFactory.make_box(Vector3(21.1, 0.08, 12.9), Color("#524f49"), Vector3(4.8, 0.04, -0.8), 0.94))

	# Safety lane stripes along main factory row
	terrain_root.add_child(MeshFactory.make_box(Vector3(17.6, 0.02, 0.14), Color("#c9961f"), Vector3(5.0, SLAB_TOP_Y + 0.01, 2.05), 0.85))
	terrain_root.add_child(MeshFactory.make_box(Vector3(17.6, 0.02, 0.14), Color("#c9961f"), Vector3(5.0, SLAB_TOP_Y + 0.01, -1.95), 0.85))


func _build_road() -> void:
	# Raised sidewalk along front of yard & factory
	terrain_root.add_child(MeshFactory.make_box(Vector3(260.0, 0.14, 0.78), Color("#858077"), Vector3(-4.0, 0.07, 5.45), 0.92))
	# Continuous slate asphalt road running off both edges of the world
	terrain_root.add_child(MeshFactory.make_box(Vector3(260.0, 0.08, 3.4), Color("#252a32"), Vector3(-4.0, 0.04, ROAD_Z), 0.88))
	# Outer curb
	terrain_root.add_child(MeshFactory.make_box(Vector3(260.0, 0.14, 0.65), Color("#78746c"), Vector3(-4.0, 0.07, 9.35), 0.92))
	# Dashed white center lane markings across visible valley
	var x_pos: float = -72.0
	while x_pos <= 68.0:
		terrain_root.add_child(MeshFactory.make_box(Vector3(1.8, 0.02, 0.18), Color("#cbd1d9"), Vector3(x_pos, 0.09, ROAD_Z), 0.82))
		x_pos += 3.6


func _build_conveyors() -> void:
	var y: float = SLAB_TOP_Y
	# Internal factory conveyors ONLY (NO magic belt from forest — Log Truck hauls logs!)
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"debarker"], STATION_PADS[&"sawmill"]))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"sawmill"], STATION_PADS[&"planer"]))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"planer"], STATION_PADS[&"workshop"]))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"workshop"], STATION_PADS[&"loading_dock"]))

	# Zero-waste branches: Debarker -> Boiler & Sawmill -> Sawdust Press -> Workshop
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"debarker"], STATION_PADS[&"boiler"], 0.66))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"sawmill"], STATION_PADS[&"sawdust_press"], 0.66))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(STATION_PADS[&"sawdust_press"], Vector3(11.6, y, -4.8), 0.62))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(11.6, y, -4.8), STATION_PADS[&"workshop"], 0.62))


func _build_pad_markers() -> void:
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#c27a3c"), Color("#5f5b55"), STATION_PADS[&"debarker"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#3b82f6"), Color("#5f5b55"), STATION_PADS[&"sawmill"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#14b8a6"), Color("#5f5b55"), STATION_PADS[&"planer"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(3.0, 2.6), Color("#f59e0b"), Color("#5f5b55"), STATION_PADS[&"workshop"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.5, 2.3), Color("#ef4444"), Color("#5f5b55"), STATION_PADS[&"boiler"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.5, 2.3), Color("#8b5cf6"), Color("#5f5b55"), STATION_PADS[&"sawdust_press"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(4.4, 2.6), Color("#22c55e"), Color("#58544e"), STATION_PADS[&"loading_dock"]))

	# Drop-off bay marker beside Debarker for the Log Carrier Truck
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.2, 2.0), Color("#ea580c"), Color("#58544e"), Vector3(-4.0, SLAB_TOP_Y, 1.35)))

	for slot: Vector3 in TREE_SLOTS:
		var marker: MeshInstance3D = MeshFactory.make_cylinder(0.85, 0.9, 0.05, Color("#264f1f"), 12, slot + Vector3(0, 0.07, 0))
		props_root.add_child(marker)


func _build_decorative_props() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242

	var ring_coords: Array[Vector3] = [
		# Back perimeter (-Z)
		Vector3(-28, 0, -10.5), Vector3(-24, 0, -11.5), Vector3(-19.5, 0, -9.8), Vector3(-14.8, 0, -9.2),
		Vector3(-10.2, 0, -9.6), Vector3(-5.8, 0, -10.4), Vector3(-0.8, 0, -11.5), Vector3(4.2, 0, -10.4),
		Vector3(8.8, 0, -11.8), Vector3(13.2, 0, -9.8), Vector3(16.8, 0, -8.6), Vector3(20.6, 0, -11.2),
		Vector3(24.5, 0, -10.0), Vector3(-21.5, 0, -15.8), Vector3(-14.0, 0, -16.2), Vector3(-5.5, 0, -16.5),
		Vector3(2.5, 0, -16.5), Vector3(9.5, 0, -15.8), Vector3(16.5, 0, -15.2), Vector3(22.5, 0, -16.8),
		# Left woodland (-X beyond the distant logging camp)
		Vector3(-26.8, 0, -3.5), Vector3(-28.5, 0, 1.5), Vector3(-26.2, 0, 3.8), Vector3(-31.5, 0, -1.8),
		Vector3(-33.0, 0, 3.2), Vector3(-31.2, 0, -7.2),
		# Scenic separator bushes/trees BEHIND the haul yard (not blocking the road/truck!)
		Vector3(-12.2, 0, -3.8), Vector3(-9.6, 0, -4.6), Vector3(-7.6, 0, -2.5), Vector3(-11.4, 0, -0.8),
		# Right woodland (+X)
		Vector3(17.8, 0, -4.4), Vector3(20.4, 0, -1.0), Vector3(19.0, 0, 2.8), Vector3(24.0, 0, -4.2),
		Vector3(25.5, 0, 1.2), Vector3(22.8, 0, -8.0),
		# South treeline below the road (+Z)
		Vector3(-26.0, 0, 12.8), Vector3(-20.2, 0, 13.5), Vector3(-14.5, 0, 12.6), Vector3(-9.0, 0, 13.8),
		Vector3(-3.8, 0, 12.9), Vector3(1.6, 0, 13.6), Vector3(6.8, 0, 12.7), Vector3(12.4, 0, 13.9),
		Vector3(17.8, 0, 12.5), Vector3(23.5, 0, 13.5), Vector3(-22.5, 0, 17.5), Vector3(-12.5, 0, 18.2),
		Vector3(-2.0, 0, 17.8), Vector3(8.5, 0, 18.6), Vector3(17.0, 0, 17.6)
	]

	var shades: Array[Color] = [
		Color("#1f5a23"), Color("#246628"), Color("#2b722f"), Color("#1a4d1e")
	]
	for pos: Vector3 in ring_coords:
		var scale_f: float = rng.randf_range(0.88, 1.32)
		var col: Color = shades[rng.randi() % shades.size()]
		var t: Node3D = MeshFactory.build_pine_tree(col, Color("#57351a"), scale_f)
		t.position = pos + Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
		props_root.add_child(t)

	# Cozy ranch fence along rear & far-west forest perimeter
	props_root.add_child(MeshFactory.build_fence_line(Vector3(-25.5, 0, -6.8), Vector3(15.2, 0, -6.8), 2.4))
	props_root.add_child(MeshFactory.build_fence_line(Vector3(-25.5, 0, -6.8), Vector3(-25.5, 0, 4.8), 2.4))

	# Preview delivery truck parked at road bay
	var truck: Node3D = MeshFactory.build_truck_model(Color("#2563eb"))
	truck.position = Vector3(11.6, 0.08, ROAD_Z)
	props_root.add_child(truck)

	# Low-poly boulders in far-west forest corner
	var rock1: MeshInstance3D = MeshFactory.make_box(Vector3(0.9, 0.45, 0.7), Color("#6c727c"), Vector3(-24.0, 0.22, 4.2))
	rock1.rotation_degrees = Vector3(0, 22, 6)
	props_root.add_child(rock1)
	var rock2: MeshInstance3D = MeshFactory.make_box(Vector3(0.55, 0.3, 0.5), Color("#7d838c"), Vector3(-23.3, 0.15, 4.55))
	rock2.rotation_degrees = Vector3(4, -30, 0)
	props_root.add_child(rock2)
