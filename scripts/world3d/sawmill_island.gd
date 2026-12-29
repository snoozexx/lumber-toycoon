extends Node3D

## Bright Low-Poly 3D Isometric Sawmill Island diorama (Fase 2A).
## Exports exact pad coordinates so Fase 2B gameplay nodes plug right in.

const MeshFactory = preload("res://scripts/world3d/mesh_factory.gd")

const SLAB_TOP_Y: float = 0.18
const ROAD_Z: float = 7.4

const TREE_SLOTS: Array[Vector3] = [
	Vector3(-12.2, 0.0, -4.0),
	Vector3(-8.2, 0.0, -4.6),
	Vector3(-12.6, 0.0, 0.1),
	Vector3(-8.4, 0.0, -0.2),
	Vector3(-11.8, 0.0, 3.8),
	Vector3(-7.8, 0.0, 3.5)
]

const STATION_PADS: Dictionary = {
	&"debarker": Vector3(-2.0, SLAB_TOP_Y, -0.2),
	&"sawmill": Vector3(2.0, SLAB_TOP_Y, -0.2),
	&"planer": Vector3(6.0, SLAB_TOP_Y, -0.2),
	&"workshop": Vector3(10.0, SLAB_TOP_Y, -0.2),
	&"boiler": Vector3(-2.0, SLAB_TOP_Y, -4.6),
	&"sawdust_press": Vector3(2.0, SLAB_TOP_Y, -4.6),
	&"loading_dock": Vector3(10.0, SLAB_TOP_Y, 3.4)
}

@onready var terrain_root: Node3D = $Terrain
@onready var conveyors_root: Node3D = $Conveyors
@onready var props_root: Node3D = $Props
@onready var iso_camera: Node3D = $IsoCamera
@onready var reset_btn: Button = $Overlay/HintPanel/HBox/ResetBtn


func _ready() -> void:
	_build_island_base()
	_build_forest_and_slab()
	_build_road()
	_build_conveyors()
	_build_pad_markers()
	_build_decorative_props()

	if reset_btn:
		reset_btn.pressed.connect(func() -> void: iso_camera.call("reset_view"))


func _build_island_base() -> void:
	# Floating diorama earth slab
	terrain_root.add_child(MeshFactory.make_box(Vector3(34.0, 1.8, 23.0), Color("#6e4f32"), Vector3(0.0, -1.1, 0.5), 0.95))
	# Lighter subsoil rim band
	terrain_root.add_child(MeshFactory.make_box(Vector3(34.3, 0.45, 23.3), Color("#87623f"), Vector3(0.0, -0.35, 0.5), 0.92))
	# Bright meadow grass top (balanced for daylight ACES)
	terrain_root.add_child(MeshFactory.make_box(Vector3(34.6, 0.25, 23.6), Color("#4e8d3b"), Vector3(0.0, -0.125, 0.5), 0.9))


func _build_forest_and_slab() -> void:
	# Richer moss grass pad for the logging camp (left)
	terrain_root.add_child(MeshFactory.make_box(Vector3(11.2, 0.08, 12.2), Color("#3d752e"), Vector3(-10.2, 0.04, -0.2), 0.92))
	# Dirt logging track from forest into factory
	terrain_root.add_child(MeshFactory.make_box(Vector3(3.6, 0.06, 2.0), Color("#947350"), Vector3(-5.0, 0.03, -0.2), 0.92))

	# Factory warm concrete slab (center + right)
	terrain_root.add_child(MeshFactory.make_box(Vector3(17.6, SLAB_TOP_Y, 12.0), Color("#a8a196"), Vector3(4.2, SLAB_TOP_Y * 0.5, -0.8), 0.9))
	# Low concrete curb border
	terrain_root.add_child(MeshFactory.make_box(Vector3(17.85, 0.08, 12.25), Color("#878177"), Vector3(4.2, 0.04, -0.8), 0.92))

	# Painted safety lane stripe along main conveyor row
	terrain_root.add_child(MeshFactory.make_box(Vector3(15.2, 0.02, 0.14), Color("#d6a324"), Vector3(4.1, SLAB_TOP_Y + 0.01, 1.35), 0.8))
	terrain_root.add_child(MeshFactory.make_box(Vector3(15.2, 0.02, 0.14), Color("#d6a324"), Vector3(4.1, SLAB_TOP_Y + 0.01, -1.75), 0.8))


func _build_road() -> void:
	# Raised sidewalk next to factory front
	terrain_root.add_child(MeshFactory.make_box(Vector3(34.6, 0.14, 0.75), Color("#c2bcb0"), Vector3(0.0, 0.07, 5.45), 0.9))
	# Dark slate asphalt road across front of island
	terrain_root.add_child(MeshFactory.make_box(Vector3(34.6, 0.08, 3.4), Color("#3b424d"), Vector3(0.0, 0.04, ROAD_Z), 0.85))
	# Outer curb
	terrain_root.add_child(MeshFactory.make_box(Vector3(34.6, 0.14, 0.65), Color("#b5afa3"), Vector3(0.0, 0.07, 9.35), 0.9))
	# Dashed white center lane markings
	var x_pos: float = -15.0
	while x_pos <= 15.0:
		terrain_root.add_child(MeshFactory.make_box(Vector3(1.8, 0.02, 0.18), Color("#f1f5f9"), Vector3(x_pos, 0.09, ROAD_Z), 0.75))
		x_pos += 3.6


func _build_conveyors() -> void:
	var y: float = SLAB_TOP_Y
	# Forest entry -> Debarker -> Sawmill -> Planer -> Workshop -> Loading Dock
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(-5.2, y, -0.2), Vector3(-2.0, y, -0.2)))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(-2.0, y, -0.2), Vector3(2.0, y, -0.2)))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(2.0, y, -0.2), Vector3(6.0, y, -0.2)))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(6.0, y, -0.2), Vector3(10.0, y, -0.2)))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(10.0, y, -0.2), Vector3(10.0, y, 3.4)))

	# Zero-waste branches: Debarker -> Boiler & Sawmill -> Sawdust Press -> Workshop
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(-2.0, y, -0.2), Vector3(-2.0, y, -4.6), 0.66))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(2.0, y, -0.2), Vector3(2.0, y, -4.6), 0.66))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(2.0, y, -4.6), Vector3(10.0, y, -4.6), 0.62))
	conveyors_root.add_child(MeshFactory.build_conveyor_segment(Vector3(10.0, y, -4.6), Vector3(10.0, y, -0.2), 0.62))


func _build_pad_markers() -> void:
	# Clear colored pads reserving exact footprints for Fase 2B 3D machines
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#c27a3c"), Color("#bdb5a7"), STATION_PADS[&"debarker"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#3b82f6"), Color("#bdb5a7"), STATION_PADS[&"sawmill"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.6, 2.4), Color("#14b8a6"), Color("#bdb5a7"), STATION_PADS[&"planer"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(3.0, 2.6), Color("#f59e0b"), Color("#bdb5a7"), STATION_PADS[&"workshop"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.5, 2.3), Color("#ef4444"), Color("#bdb5a7"), STATION_PADS[&"boiler"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(2.5, 2.3), Color("#8b5cf6"), Color("#bdb5a7"), STATION_PADS[&"sawdust_press"]))
	props_root.add_child(MeshFactory.build_pad_marker(Vector2(4.4, 2.6), Color("#22c55e"), Color("#b2aca0"), STATION_PADS[&"loading_dock"]))

	# Subtle rings on the 6 reserved logging tree slots
	for slot: Vector3 in TREE_SLOTS:
		var marker: MeshInstance3D = MeshFactory.make_cylinder(0.85, 0.9, 0.05, Color("#3f7a31"), 12, slot + Vector3(0, 0.07, 0))
		props_root.add_child(marker)


func _build_decorative_props() -> void:
	# Scenic back-row pines framing the sawmill island
	var decor_trees: Array = [
		[Vector3(-15.2, 0, -7.8), 1.15, Color("#2b7030")],
		[Vector3(-11.8, 0, -8.5), 1.0, Color("#348238")],
		[Vector3(-8.4, 0, -8.2), 1.25, Color("#25662a")],
		[Vector3(-4.5, 0, -8.6), 0.95, Color("#388e3c")],
		[Vector3(14.8, 0, -8.2), 1.18, Color("#2e7d32")],
		[Vector3(15.2, 0, -4.4), 0.92, Color("#3c9440")],
		[Vector3(-15.5, 0, 2.4), 0.95, Color("#2e7d32")],
		[Vector3(-15.0, 0, -2.0), 1.08, Color("#276b2c")]
	]
	for entry in decor_trees:
		var t: Node3D = MeshFactory.build_pine_tree(entry[2], Color("#6e4421"), entry[1])
		t.position = entry[0]
		props_root.add_child(t)

	# Cozy ranch fence along rear & forest perimeter
	props_root.add_child(MeshFactory.build_fence_line(Vector3(-15.5, 0, -6.8), Vector3(13.5, 0, -6.8), 2.4))
	props_root.add_child(MeshFactory.build_fence_line(Vector3(-15.5, 0, -6.8), Vector3(-15.5, 0, 4.8), 2.4))

	# Stacked raw log pile near forest-to-factory entry
	props_root.add_child(MeshFactory.build_log_pile(Vector3(-5.3, 0.06, -2.5)))

	# Preview delivery truck parked at road bay so scene reads immediately as a sawmill
	var truck: Node3D = MeshFactory.build_truck_model(Color("#2f7cf6"))
	truck.position = Vector3(10.0, 0.08, ROAD_Z)
	props_root.add_child(truck)

	# Small decorative low-poly rocks in forest corner
	var rock1: MeshInstance3D = MeshFactory.make_box(Vector3(0.9, 0.45, 0.7), Color("#8c929c"), Vector3(-14.0, 0.22, 4.2))
	rock1.rotation_degrees = Vector3(0, 22, 6)
	props_root.add_child(rock1)
	var rock2: MeshInstance3D = MeshFactory.make_box(Vector3(0.55, 0.3, 0.5), Color("#9ea4ad"), Vector3(-13.3, 0.15, 4.55))
	rock2.rotation_degrees = Vector3(4, -30, 0)
	props_root.add_child(rock2)
