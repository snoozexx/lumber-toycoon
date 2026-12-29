extends RefCounted

## Lightweight procedural low-poly 3D mesh builders for Lumber Toycoon.
## Caches StandardMaterial3D instances to keep draw setup fast on WebGL 2.

static var _material_cache: Dictionary = {}


static func get_material(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f" % [color.to_html(true), roughness, metallic]
	if _material_cache.has(key):
		return _material_cache[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	_material_cache[key] = mat
	return mat


static func make_box(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, roughness: float = 0.86, metallic: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = get_material(color, roughness, metallic)
	mi.position = pos
	return mi


static func make_cylinder(radius_top: float, radius_bottom: float, height: float, color: Color, radial_segments: int = 10, pos: Vector3 = Vector3.ZERO, roughness: float = 0.86, metallic: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = radial_segments
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = get_material(color, roughness, metallic)
	mi.position = pos
	return mi


static func make_prism(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, roughness: float = 0.85) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: PrismMesh = PrismMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = get_material(color, roughness)
	mi.position = pos
	return mi


static func build_pine_tree(foliage_color: Color = Color("#2f7d32"), trunk_color: Color = Color("#7a4b25"), height_scale: float = 1.0) -> Node3D:
	var root: Node3D = Node3D.new()
	var trunk: MeshInstance3D = make_cylinder(0.2, 0.28, 1.3 * height_scale, trunk_color, 8, Vector3(0, 0.65 * height_scale, 0))
	root.add_child(trunk)

	var c1: Color = foliage_color
	var c2: Color = foliage_color.lightened(0.08)
	var c3: Color = foliage_color.lightened(0.16)

	var tier1: MeshInstance3D = make_cylinder(0.05, 1.35 * height_scale, 1.55 * height_scale, c1, 7, Vector3(0, 1.85 * height_scale, 0))
	var tier2: MeshInstance3D = make_cylinder(0.05, 1.08 * height_scale, 1.35 * height_scale, c2, 7, Vector3(0, 2.75 * height_scale, 0))
	var tier3: MeshInstance3D = make_cylinder(0.02, 0.78 * height_scale, 1.15 * height_scale, c3, 7, Vector3(0, 3.55 * height_scale, 0))
	root.add_child(tier1)
	root.add_child(tier2)
	root.add_child(tier3)
	return root


static func build_stump(trunk_color: Color = Color("#7a4b25"), inner_color: Color = Color("#e6be8a")) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_cylinder(0.32, 0.42, 0.42, trunk_color, 9, Vector3(0, 0.21, 0)))
	root.add_child(make_cylinder(0.27, 0.27, 0.04, inner_color, 9, Vector3(0, 0.43, 0)))
	return root


static func build_sapling(foliage_color: Color = Color("#66bb6a")) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_cylinder(0.06, 0.08, 0.65, Color("#6a994e"), 6, Vector3(0, 0.32, 0)))
	root.add_child(make_cylinder(0.02, 0.42, 0.68, foliage_color, 6, Vector3(0, 0.85, 0)))
	return root


static func build_log_mesh(bark_color: Color = Color("#734521"), end_color: Color = Color("#e8c391"), radius: float = 0.24, length: float = 1.25) -> Node3D:
	var root: Node3D = Node3D.new()
	var body: MeshInstance3D = make_cylinder(radius, radius, length, bark_color, 10)
	body.rotation_degrees = Vector3(0, 0, 90)
	root.add_child(body)

	var cap_r: float = radius * 0.86
	var cap_left: MeshInstance3D = make_cylinder(cap_r, cap_r, 0.03, end_color, 10, Vector3(-length * 0.5, 0, 0))
	cap_left.rotation_degrees = Vector3(0, 0, 90)
	var cap_right: MeshInstance3D = make_cylinder(cap_r, cap_r, 0.03, end_color, 10, Vector3(length * 0.5, 0, 0))
	cap_right.rotation_degrees = Vector3(0, 0, 90)
	root.add_child(cap_left)
	root.add_child(cap_right)
	return root


static func build_crate_mesh(wood_color: Color = Color("#d9a665"), frame_color: Color = Color("#8f5f2e"), size: float = 0.72) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_box(Vector3(size, size, size), wood_color, Vector3(0, size * 0.5, 0)))
	# Top & bottom frame rims for crisp silhouette
	root.add_child(make_box(Vector3(size + 0.06, 0.09, size + 0.06), frame_color, Vector3(0, size - 0.04, 0)))
	root.add_child(make_box(Vector3(size + 0.06, 0.09, size + 0.06), frame_color, Vector3(0, 0.045, 0)))
	return root


static func build_conveyor_segment(start_pos: Vector3, end_pos: Vector3, belt_width: float = 0.92) -> Node3D:
	var root: Node3D = Node3D.new()
	var diff: Vector3 = end_pos - start_pos
	var flat_len: float = Vector2(diff.x, diff.z).length()
	if flat_len < 0.1:
		return root

	var mid: Vector3 = (start_pos + end_pos) * 0.5
	var yaw: float = atan2(diff.x, diff.z)

	var seg: Node3D = Node3D.new()
	seg.position = Vector3(mid.x, start_pos.y, mid.z)
	seg.rotation = Vector3(0, yaw, 0)
	root.add_child(seg)

	# Dark rubber belt
	seg.add_child(make_box(Vector3(belt_width - 0.16, 0.14, flat_len), Color("#2b3038"), Vector3(0, 0.48, 0), 0.78))
	# Steel side rails
	seg.add_child(make_box(Vector3(0.09, 0.24, flat_len), Color("#6e7885"), Vector3(-(belt_width * 0.5 - 0.04), 0.52, 0), 0.55, 0.4))
	seg.add_child(make_box(Vector3(0.09, 0.24, flat_len), Color("#6e7885"), Vector3(belt_width * 0.5 - 0.04, 0.52, 0), 0.55, 0.4))

	# Rollers across the belt
	var roller_count: int = maxi(2, int(floor(flat_len / 0.85)))
	for i in range(roller_count):
		var z_off: float = -flat_len * 0.5 + (float(i) + 0.5) * (flat_len / float(roller_count))
		var roller: MeshInstance3D = make_cylinder(0.055, 0.055, belt_width - 0.12, Color("#94a3b8"), 8, Vector3(0, 0.54, z_off), 0.4, 0.55)
		roller.rotation_degrees = Vector3(0, 0, 90)
		seg.add_child(roller)

	# Support legs
	var leg_count: int = maxi(2, int(ceil(flat_len / 2.2)) + 1)
	for i in range(leg_count):
		var t: float = float(i) / float(maxi(1, leg_count - 1))
		var z_leg: float = lerpf(-flat_len * 0.44, flat_len * 0.44, t)
		seg.add_child(make_box(Vector3(0.11, 0.44, 0.11), Color("#4f5966"), Vector3(-(belt_width * 0.38), 0.22, z_leg), 0.65, 0.3))
		seg.add_child(make_box(Vector3(0.11, 0.44, 0.11), Color("#4f5966"), Vector3(belt_width * 0.38, 0.22, z_leg), 0.65, 0.3))

	return root


static func build_fence_line(start_pos: Vector3, end_pos: Vector3, spacing: float = 2.0) -> Node3D:
	var root: Node3D = Node3D.new()
	var diff: Vector3 = end_pos - start_pos
	var dist: float = diff.length()
	if dist < 0.2:
		return root

	var mid: Vector3 = (start_pos + end_pos) * 0.5
	var yaw: float = atan2(diff.x, diff.z)
	var holder: Node3D = Node3D.new()
	holder.position = mid
	holder.rotation = Vector3(0, yaw, 0)
	root.add_child(holder)

	var post_color: Color = Color("#8f6036")
	var rail_color: Color = Color("#a87444")

	# Two horizontal rails
	holder.add_child(make_box(Vector3(0.1, 0.11, dist), rail_color, Vector3(0, 0.68, 0)))
	holder.add_child(make_box(Vector3(0.1, 0.11, dist), rail_color, Vector3(0, 0.38, 0)))

	# Vertical posts
	var count: int = maxi(2, int(round(dist / spacing)) + 1)
	for i in range(count):
		var t: float = float(i) / float(maxi(1, count - 1))
		var z_pos: float = lerpf(-dist * 0.5, dist * 0.5, t)
		holder.add_child(make_box(Vector3(0.18, 0.92, 0.18), post_color, Vector3(0, 0.46, z_pos)))

	return root


static func build_log_pile(origin: Vector3 = Vector3.ZERO) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = origin
	var rows: Array = [
		[Vector3(0, 0.24, -0.52), Vector3(0, 0.24, 0.0), Vector3(0, 0.24, 0.52)],
		[Vector3(0, 0.64, -0.26), Vector3(0, 0.64, 0.26)],
		[Vector3(0, 1.04, 0.0)]
	]
	for row in rows:
		for p in row:
			var log_item: Node3D = build_log_mesh(Color("#7c4d25"), Color("#e8c391"), 0.23, 1.55)
			log_item.position = p
			root.add_child(log_item)
	return root


static func build_truck_model(cab_color: Color = Color("#2f7cf6")) -> Node3D:
	var root: Node3D = Node3D.new()
	# Chassis frame
	root.add_child(make_box(Vector3(4.1, 0.28, 1.65), Color("#2c333d"), Vector3(0, 0.52, 0), 0.7))
	# Wooden flatbed
	root.add_child(make_box(Vector3(2.65, 0.16, 1.85), Color("#c28e54"), Vector3(-0.68, 0.74, 0)))
	# Side stakes
	root.add_child(make_box(Vector3(2.65, 0.45, 0.1), Color("#946233"), Vector3(-0.68, 1.02, -0.88)))
	root.add_child(make_box(Vector3(2.65, 0.45, 0.1), Color("#946233"), Vector3(-0.68, 1.02, 0.88)))
	root.add_child(make_box(Vector3(0.1, 0.55, 1.85), Color("#805329"), Vector3(-1.95, 1.07, 0)))
	# Cargo crates on bed (preview)
	var c1: Node3D = build_crate_mesh(Color("#e5b575"), Color("#946233"), 0.68)
	c1.position = Vector3(-1.18, 0.82, -0.34)
	root.add_child(c1)
	var c2: Node3D = build_crate_mesh(Color("#d9a25f"), Color("#855528"), 0.68)
	c2.position = Vector3(-0.35, 0.82, 0.28)
	root.add_child(c2)

	# Cab facing +X
	root.add_child(make_box(Vector3(1.25, 1.25, 1.72), cab_color, Vector3(1.38, 1.28, 0), 0.45, 0.15))
	root.add_child(make_box(Vector3(0.55, 0.68, 1.68), cab_color.lightened(0.08), Vector3(1.98, 0.99, 0), 0.45, 0.15))
	# Windshield & side windows
	root.add_child(make_box(Vector3(0.08, 0.48, 1.38), Color("#bae6fd"), Vector3(2.01, 1.48, 0), 0.15, 0.2))
	root.add_child(make_box(Vector3(0.75, 0.44, 1.75), Color("#93c5fd"), Vector3(1.42, 1.48, 0), 0.15, 0.2))
	# Bumper & headlights
	root.add_child(make_box(Vector3(0.16, 0.24, 1.82), Color("#94a3b8"), Vector3(2.26, 0.54, 0), 0.4, 0.6))
	root.add_child(make_box(Vector3(0.06, 0.16, 0.26), Color("#fef08a"), Vector3(2.26, 0.84, -0.58), 0.2))
	root.add_child(make_box(Vector3(0.06, 0.16, 0.26), Color("#fef08a"), Vector3(2.26, 0.84, 0.58), 0.2))

	# 6 Wheels
	var wheel_xs: Array[float] = [-1.25, -0.2, 1.55]
	for wx: float in wheel_xs:
		for side: float in [-0.92, 0.92]:
			var w: MeshInstance3D = make_cylinder(0.38, 0.38, 0.24, Color("#1f242b"), 10, Vector3(wx, 0.38, side), 0.92)
			w.rotation_degrees = Vector3(90, 0, 0)
			root.add_child(w)
			var rim: MeshInstance3D = make_cylinder(0.18, 0.18, 0.26, Color("#cbd5e1"), 8, Vector3(wx, 0.38, side), 0.4, 0.5)
			rim.rotation_degrees = Vector3(90, 0, 0)
			root.add_child(rim)

	return root


static func build_pad_marker(size: Vector2, border_color: Color, fill_color: Color, pos: Vector3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.add_child(make_box(Vector3(size.x, 0.04, size.y), border_color, Vector3(0, 0.02, 0), 0.78))
	root.add_child(make_box(Vector3(size.x - 0.22, 0.05, size.y - 0.22), fill_color, Vector3(0, 0.025, 0), 0.85))
	return root
