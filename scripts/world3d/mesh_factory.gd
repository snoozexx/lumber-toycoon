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


static func build_tree_by_tier(tier_id: StringName, foliage_color: Color) -> Node3D:
	if tier_id == &"pine":
		return build_pine_tree(foliage_color, Color("#734521"), 1.0)

	var root: Node3D = Node3D.new()
	if tier_id == &"oak":
		# Sturdy broad low-poly Oak silhouette
		root.add_child(make_cylinder(0.26, 0.36, 1.5, Color("#6e4421"), 8, Vector3(0, 0.75, 0)))
		root.add_child(make_box(Vector3(2.2, 1.15, 2.2), foliage_color, Vector3(0, 2.0, 0)))
		root.add_child(make_box(Vector3(1.65, 0.95, 1.65), foliage_color.lightened(0.08), Vector3(0.18, 2.75, -0.1)))
		root.add_child(make_box(Vector3(1.05, 0.7, 1.05), foliage_color.lightened(0.15), Vector3(-0.22, 3.3, 0.14)))
	else:
		# Tall regal Teak tree with darker rich bark and wide canopy
		root.add_child(make_cylinder(0.24, 0.34, 2.1, Color("#52321a"), 8, Vector3(0, 1.05, 0)))
		root.add_child(make_cylinder(1.1, 1.45, 0.95, foliage_color, 7, Vector3(0, 2.45, 0)))
		root.add_child(make_cylinder(0.75, 1.25, 0.9, foliage_color.lightened(0.08), 7, Vector3(0, 3.15, 0)))
		root.add_child(make_cylinder(0.25, 0.85, 0.75, foliage_color.lightened(0.16), 7, Vector3(0, 3.78, 0)))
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


static func build_plank_mesh(wood_color: Color = Color("#d9a665"), size: Vector3 = Vector3(1.15, 0.16, 0.42)) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_box(size, wood_color, Vector3(0, size.y * 0.5, 0)))
	var p2: MeshInstance3D = make_box(size * Vector3(0.96, 1.0, 0.96), wood_color.lightened(0.08), Vector3(0.0, size.y * 1.5, 0.02))
	root.add_child(p2)
	return root


static func build_bark_mesh() -> Node3D:
	var root: Node3D = Node3D.new()
	var b1: MeshInstance3D = make_box(Vector3(0.55, 0.14, 0.36), Color("#6b3f20"), Vector3(0, 0.08, 0))
	b1.rotation_degrees = Vector3(0, 18, 6)
	var b2: MeshInstance3D = make_box(Vector3(0.45, 0.12, 0.3), Color("#543018"), Vector3(0.08, 0.19, -0.04))
	b2.rotation_degrees = Vector3(5, -22, 0)
	root.add_child(b1)
	root.add_child(b2)
	return root


static func build_sawdust_mesh() -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_cylinder(0.08, 0.46, 0.36, Color("#e8c37c"), 7, Vector3(0, 0.18, 0)))
	return root


static func build_mdf_mesh() -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_box(Vector3(0.88, 0.18, 0.72), Color("#c29a6b"), Vector3(0, 0.09, 0)))
	root.add_child(make_box(Vector3(0.76, 0.04, 0.6), Color("#d6b286"), Vector3(0, 0.19, 0)))
	return root


static func build_chair_3d(wood_color: Color = Color("#d79f5e")) -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_box(Vector3(0.56, 0.09, 0.52), wood_color, Vector3(0, 0.36, 0)))
	root.add_child(make_box(Vector3(0.56, 0.48, 0.09), wood_color.darkened(0.08), Vector3(0, 0.64, -0.22)))
	for lx: float in [-0.22, 0.22]:
		for lz: float in [-0.2, 0.2]:
			root.add_child(make_box(Vector3(0.09, 0.36, 0.09), wood_color.darkened(0.18), Vector3(lx, 0.18, lz)))
	return root


static func build_toy_truck_3d() -> Node3D:
	var root: Node3D = Node3D.new()
	root.add_child(make_box(Vector3(0.55, 0.28, 0.42), Color("#e57350"), Vector3(-0.18, 0.24, 0)))
	root.add_child(make_box(Vector3(0.32, 0.34, 0.4), Color("#f0c98e"), Vector3(0.24, 0.27, 0)))
	for wx: float in [-0.28, 0.24]:
		for wz: float in [-0.22, 0.22]:
			var w: MeshInstance3D = make_cylinder(0.12, 0.12, 0.08, Color("#5c3a1e"), 8, Vector3(wx, 0.12, wz))
			w.rotation_degrees = Vector3(90, 0, 0)
			root.add_child(w)
	return root


static func build_item_model(item_id: StringName, wood_tint: Color = Color.WHITE) -> Node3D:
	match item_id:
		&"raw_log":
			return build_log_mesh(Color("#734521"), Color("#e8c391"), 0.21, 1.1)
		&"debarked_log":
			return build_log_mesh(Color("#d8ac73").lerp(wood_tint, 0.25), Color("#f2d7b3"), 0.2, 1.1)
		&"rough_plank":
			return build_plank_mesh(Color("#bf894e").lerp(wood_tint, 0.2))
		&"smooth_plank", &"plank_pack":
			return build_plank_mesh(Color("#f0c98e").lerp(wood_tint, 0.2))
		&"bark":
			return build_bark_mesh()
		&"sawdust":
			return build_sawdust_mesh()
		&"mdf":
			return build_mdf_mesh()
		&"briquette":
			return build_crate_mesh(Color("#5c4030"), Color("#36241a"), 0.45)
		&"chair":
			return build_chair_3d()
		&"toy_truck", &"toy_train":
			return build_toy_truck_3d()
		_:
			return build_crate_mesh(Color("#e5b575"), Color("#8f5f2e"), 0.62)


static func build_machine_model(machine_id: StringName) -> Dictionary:
	var root: Node3D = Node3D.new()
	var spinner: Node3D = null
	var piston: Node3D = null

	match machine_id:
		&"debarker":
			# Steel orange debarker arch over conveyor + spinning peeling drum
			root.add_child(make_box(Vector3(2.3, 0.25, 2.1), Color("#595e66"), Vector3(0, 0.125, 0), 0.72, 0.2))
			root.add_child(make_box(Vector3(1.9, 1.15, 0.42), Color("#d9772b"), Vector3(0, 0.82, -0.78), 0.55, 0.15))
			root.add_child(make_box(Vector3(1.9, 1.15, 0.42), Color("#d9772b"), Vector3(0, 0.82, 0.78), 0.55, 0.15))
			root.add_child(make_box(Vector3(2.05, 0.28, 2.0), Color("#3f4652"), Vector3(0, 1.5, 0), 0.6, 0.35))
			root.add_child(make_box(Vector3(0.5, 0.25, 0.5), Color("#fbbf24"), Vector3(0.65, 1.72, 0.65), 0.4))
			# Spinning drum roller
			var drum_wrap: Node3D = Node3D.new()
			drum_wrap.position = Vector3(0, 1.05, 0)
			var drum: MeshInstance3D = make_cylinder(0.32, 0.32, 1.2, Color("#94a3b8"), 10, Vector3.ZERO, 0.4, 0.6)
			drum.rotation_degrees = Vector3(90, 0, 0)
			drum_wrap.add_child(drum)
			drum_wrap.add_child(make_box(Vector3(0.72, 0.1, 1.12), Color("#f59e0b"), Vector3.ZERO, 0.5))
			root.add_child(drum_wrap)
			spinner = drum_wrap

		&"sawmill":
			# Blue industrial sawmill gantry + spinning circular saw blade
			root.add_child(make_box(Vector3(2.35, 0.26, 2.15), Color("#595e66"), Vector3(0, 0.13, 0), 0.72, 0.2))
			root.add_child(make_box(Vector3(1.95, 1.35, 0.4), Color("#2563eb"), Vector3(0, 0.92, -0.82), 0.5, 0.18))
			root.add_child(make_box(Vector3(1.95, 1.35, 0.4), Color("#2563eb"), Vector3(0, 0.92, 0.82), 0.5, 0.18))
			root.add_child(make_box(Vector3(2.15, 0.32, 2.1), Color("#1e3a8a"), Vector3(0, 1.7, 0), 0.55, 0.3))
			# Saw blade
			var saw_wrap: Node3D = Node3D.new()
			saw_wrap.position = Vector3(0, 1.0, 0)
			var blade: MeshInstance3D = make_cylinder(0.55, 0.55, 0.08, Color("#e2e8f0"), 12, Vector3.ZERO, 0.25, 0.85)
			blade.rotation_degrees = Vector3(90, 0, 0)
			saw_wrap.add_child(blade)
			saw_wrap.add_child(make_box(Vector3(1.16, 0.12, 0.12), Color("#94a3b8"), Vector3.ZERO, 0.3, 0.8))
			saw_wrap.add_child(make_box(Vector3(0.12, 1.16, 0.12), Color("#94a3b8"), Vector3.ZERO, 0.3, 0.8))
			root.add_child(saw_wrap)
			spinner = saw_wrap

		&"planer":
			# Teal smoothing planer machine with top rollers
			root.add_child(make_box(Vector3(2.3, 0.24, 2.1), Color("#595e66"), Vector3(0, 0.12, 0), 0.72, 0.2))
			root.add_child(make_box(Vector3(1.85, 1.05, 0.44), Color("#0d9488"), Vector3(0, 0.76, -0.78), 0.48, 0.15))
			root.add_child(make_box(Vector3(1.85, 1.05, 0.44), Color("#0d9488"), Vector3(0, 0.76, 0.78), 0.48, 0.15))
			root.add_child(make_box(Vector3(1.95, 0.34, 1.98), Color("#115e59"), Vector3(0, 1.42, 0), 0.52, 0.25))
			var roller_wrap: Node3D = Node3D.new()
			roller_wrap.position = Vector3(0, 0.96, 0)
			var r1: MeshInstance3D = make_cylinder(0.24, 0.24, 1.18, Color("#cbd5e1"), 10, Vector3.ZERO, 0.35, 0.65)
			r1.rotation_degrees = Vector3(90, 0, 0)
			roller_wrap.add_child(r1)
			roller_wrap.add_child(make_box(Vector3(0.56, 0.08, 1.14), Color("#2dd4bf"), Vector3.ZERO))
			root.add_child(roller_wrap)
			spinner = roller_wrap

		&"workshop":
			# Cozy gabled woodcraft workshop building
			root.add_child(make_box(Vector3(2.7, 0.26, 2.35), Color("#6b5c4e"), Vector3(0, 0.13, 0), 0.9))
			root.add_child(make_box(Vector3(2.5, 1.65, 2.15), Color("#d9a466"), Vector3(0, 1.08, 0), 0.82))
			# Pitched roof
			var roof: MeshInstance3D = make_prism(Vector3(2.9, 1.0, 2.55), Color("#b4532a"), Vector3(0, 2.4, 0), 0.8)
			root.add_child(roof)
			# Front warm doorway + side window
			root.add_child(make_box(Vector3(0.85, 1.05, 0.08), Color("#6e4421"), Vector3(0, 0.78, 1.08)))
			root.add_child(make_box(Vector3(0.62, 0.52, 0.08), Color("#fef08a"), Vector3(-0.78, 1.18, 1.08), 0.25))
			root.add_child(make_box(Vector3(0.62, 0.52, 0.08), Color("#fef08a"), Vector3(0.78, 1.18, 1.08), 0.25))
			# Small spinning gear emblem above roof door
			var gear: Node3D = Node3D.new()
			gear.position = Vector3(0, 1.62, 1.14)
			gear.add_child(make_box(Vector3(0.45, 0.12, 0.08), Color("#f59e0b"), Vector3.ZERO, 0.4, 0.5))
			gear.add_child(make_box(Vector3(0.12, 0.45, 0.08), Color("#f59e0b"), Vector3.ZERO, 0.4, 0.5))
			root.add_child(gear)
			spinner = gear

		&"boiler":
			# Red furnace boiler with tall smokestack & glowing firebox
			root.add_child(make_box(Vector3(2.2, 0.26, 2.0), Color("#4f4d4b"), Vector3(0, 0.13, 0), 0.85))
			root.add_child(make_box(Vector3(1.65, 1.4, 1.55), Color("#c2410c"), Vector3(-0.15, 0.96, 0), 0.65, 0.25))
			root.add_child(make_box(Vector3(0.72, 0.58, 0.08), Color("#fb923c"), Vector3(-0.15, 0.72, 0.79), 0.3))
			# Tall smokestack
			root.add_child(make_cylinder(0.28, 0.34, 2.6, Color("#475569"), 10, Vector3(0.62, 1.55, -0.35), 0.6, 0.4))
			root.add_child(make_cylinder(0.35, 0.35, 0.22, Color("#dc2626"), 10, Vector3(0.62, 2.72, -0.35), 0.5, 0.3))

		&"sawdust_press":
			# Purple hydraulic MDF press with animated vertical piston
			root.add_child(make_box(Vector3(2.2, 0.26, 2.0), Color("#595e66"), Vector3(0, 0.13, 0), 0.72, 0.2))
			root.add_child(make_box(Vector3(0.36, 1.75, 1.55), Color("#6d28d9"), Vector3(-0.82, 1.1, 0), 0.55, 0.25))
			root.add_child(make_box(Vector3(0.36, 1.75, 1.55), Color("#6d28d9"), Vector3(0.82, 1.1, 0), 0.55, 0.25))
			root.add_child(make_box(Vector3(2.05, 0.36, 1.7), Color("#4c1d95"), Vector3(0, 2.0, 0), 0.55, 0.3))
			var press_head: Node3D = Node3D.new()
			press_head.position = Vector3(0, 1.28, 0)
			press_head.add_child(make_cylinder(0.16, 0.16, 0.75, Color("#cbd5e1"), 8, Vector3(0, 0.35, 0), 0.3, 0.7))
			press_head.add_child(make_box(Vector3(1.15, 0.26, 1.15), Color("#a78bfa"), Vector3(0, 0, 0), 0.45, 0.3))
			root.add_child(press_head)
			piston = press_head

		_:
			root.add_child(build_crate_mesh(Color("#94a3b8"), Color("#475569"), 1.2))

	return {
		"root": root,
		"spinner": spinner,
		"piston": piston
	}


static func build_worker_model(worker_id: StringName) -> Dictionary:
	var root: Node3D = Node3D.new()
	var axe_pivot: Node3D = null

	if worker_id == &"carrier":
		# Cute yellow low-poly Forklift 3D
		root.add_child(make_box(Vector3(1.15, 0.45, 0.86), Color("#facc15"), Vector3(-0.08, 0.4, 0), 0.5, 0.15))
		root.add_child(make_box(Vector3(0.45, 0.5, 0.84), Color("#ca8a04"), Vector3(-0.48, 0.52, 0), 0.6, 0.2))
		# Safety cage
		root.add_child(make_box(Vector3(0.08, 0.88, 0.08), Color("#1f2937"), Vector3(-0.36, 1.02, -0.34), 0.6, 0.5))
		root.add_child(make_box(Vector3(0.08, 0.88, 0.08), Color("#1f2937"), Vector3(-0.36, 1.02, 0.34), 0.6, 0.5))
		root.add_child(make_box(Vector3(0.08, 0.88, 0.08), Color("#1f2937"), Vector3(0.24, 1.02, -0.34), 0.6, 0.5))
		root.add_child(make_box(Vector3(0.08, 0.88, 0.08), Color("#1f2937"), Vector3(0.24, 1.02, 0.34), 0.6, 0.5))
		root.add_child(make_box(Vector3(0.76, 0.09, 0.8), Color("#1f2937"), Vector3(-0.06, 1.46, 0), 0.55, 0.45))
		# Tiny driver head
		root.add_child(make_cylinder(0.18, 0.18, 0.32, Color("#f2c6a0"), 8, Vector3(-0.08, 0.9, 0)))
		root.add_child(make_cylinder(0.2, 0.2, 0.12, Color("#2563eb"), 8, Vector3(-0.08, 1.08, 0)))
		# Front mast & forks + carried log/crate
		root.add_child(make_box(Vector3(0.1, 1.15, 0.1), Color("#334155"), Vector3(0.56, 0.72, -0.26), 0.5, 0.5))
		root.add_child(make_box(Vector3(0.1, 1.15, 0.1), Color("#334155"), Vector3(0.56, 0.72, 0.26), 0.5, 0.5))
		root.add_child(make_box(Vector3(0.62, 0.07, 0.12), Color("#64748b"), Vector3(0.86, 0.28, -0.24), 0.4, 0.6))
		root.add_child(make_box(Vector3(0.62, 0.07, 0.12), Color("#64748b"), Vector3(0.86, 0.28, 0.24), 0.4, 0.6))
		var cargo: Node3D = build_crate_mesh(Color("#e5b575"), Color("#8f5f2e"), 0.42)
		cargo.position = Vector3(0.86, 0.32, 0.0)
		root.add_child(cargo)
		# 4 wheels
		for wx: float in [-0.36, 0.34]:
			for wz: float in [-0.46, 0.46]:
				var w: MeshInstance3D = make_cylinder(0.22, 0.22, 0.16, Color("#1f242b"), 8, Vector3(wx, 0.22, wz), 0.9)
				w.rotation_degrees = Vector3(90, 0, 0)
				root.add_child(w)
		return {"root": root, "axe_pivot": null}

	# Capsule-style low-poly human worker
	var shirt_color: Color = Color("#dc2626") if worker_id == &"lumberjack" else Color("#16a34a")
	var hat_color: Color = Color("#ea580c") if worker_id == &"lumberjack" else Color("#22c55e")

	# Legs
	root.add_child(make_box(Vector3(0.18, 0.36, 0.18), Color("#334155"), Vector3(-0.12, 0.18, 0)))
	root.add_child(make_box(Vector3(0.18, 0.36, 0.18), Color("#334155"), Vector3(0.12, 0.18, 0)))
	# Torso
	root.add_child(make_box(Vector3(0.5, 0.56, 0.32), shirt_color, Vector3(0, 0.64, 0)))
	# Head + hat
	root.add_child(make_cylinder(0.22, 0.22, 0.38, Color("#f2c6a0"), 8, Vector3(0, 1.12, 0)))
	root.add_child(make_cylinder(0.26, 0.28, 0.18, hat_color, 8, Vector3(0, 1.34, 0)))

	if worker_id == &"lumberjack":
		axe_pivot = Node3D.new()
		axe_pivot.position = Vector3(0.32, 0.72, 0.0)
		axe_pivot.add_child(make_box(Vector3(0.08, 0.72, 0.08), Color("#784920"), Vector3(0, 0.28, 0)))
		axe_pivot.add_child(make_box(Vector3(0.28, 0.22, 0.09), Color("#cbd5e1"), Vector3(0.14, 0.58, 0), 0.3, 0.8))
		root.add_child(axe_pivot)
	elif worker_id == &"forester":
		var sp: Node3D = build_sapling(Color("#86efac"))
		sp.position = Vector3(0.36, 0.35, 0.0)
		sp.scale = Vector3(0.45, 0.45, 0.45)
		root.add_child(sp)

	return {"root": root, "axe_pivot": axe_pivot}


static func build_log_truck_model(cab_color: Color = Color("#ea580c")) -> Dictionary:
	var root: Node3D = Node3D.new()
	# Heavy timber hauler chassis facing +X
	root.add_child(make_box(Vector3(4.1, 0.28, 1.7), Color("#27272a"), Vector3(0, 0.5, 0), 0.72))
	# Rear timber bed + vertical log stakes
	root.add_child(make_box(Vector3(2.4, 0.16, 1.75), Color("#854d0e"), Vector3(-0.78, 0.72, 0), 0.88))
	for sx: float in [-1.72, -0.78, 0.14]:
		root.add_child(make_box(Vector3(0.11, 0.92, 0.11), Color("#52525b"), Vector3(sx, 1.24, -0.84), 0.5, 0.5))
		root.add_child(make_box(Vector3(0.11, 0.92, 0.11), Color("#52525b"), Vector3(sx, 1.24, 0.84), 0.5, 0.5))
	# Cab facing +X
	root.add_child(make_box(Vector3(1.18, 1.2, 1.66), cab_color, Vector3(1.38, 1.24, 0), 0.42, 0.15))
	root.add_child(make_box(Vector3(0.52, 0.64, 1.62), cab_color.lightened(0.08), Vector3(1.98, 0.96, 0), 0.42, 0.15))
	root.add_child(make_box(Vector3(0.08, 0.46, 1.32), Color("#bae6fd"), Vector3(2.0, 1.44, 0), 0.15, 0.2))
	root.add_child(make_box(Vector3(0.14, 0.22, 1.76), Color("#94a3b8"), Vector3(2.24, 0.5, 0), 0.4, 0.6))
	# Dynamic log cargo holder positioned on top of rear bed
	var cargo_holder: Node3D = Node3D.new()
	cargo_holder.position = Vector3(-0.78, 0.8, 0.0)
	root.add_child(cargo_holder)

	# Articulated hydraulic knuckle-boom Log Crane mounted between cab & rear bed
	var crane_base: Node3D = Node3D.new()
	crane_base.position = Vector3(0.52, 0.72, 0.0)
	root.add_child(crane_base)
	crane_base.add_child(make_cylinder(0.28, 0.34, 0.68, Color("#facc15"), 10, Vector3(0, 0.34, 0), 0.45, 0.2))
	crane_base.add_child(make_box(Vector3(0.46, 0.32, 0.46), Color("#1f2937"), Vector3(0, 0.72, 0), 0.55, 0.4))

	var crane_boom1: Node3D = Node3D.new()
	crane_boom1.position = Vector3(0.0, 0.82, 0.0)
	crane_base.add_child(crane_boom1)
	crane_boom1.add_child(make_box(Vector3(1.65, 0.2, 0.2), Color("#eab308"), Vector3(0.82, 0, 0), 0.42, 0.25))
	crane_boom1.add_child(make_cylinder(0.06, 0.06, 0.9, Color("#cbd5e1"), 8, Vector3(0.42, -0.18, 0), 0.25, 0.75))

	var crane_boom2: Node3D = Node3D.new()
	crane_boom2.position = Vector3(1.6, 0.0, 0.0)
	crane_boom1.add_child(crane_boom2)
	crane_boom2.add_child(make_cylinder(0.14, 0.14, 0.28, Color("#334155"), 8, Vector3.ZERO, 0.5, 0.5))
	crane_boom2.add_child(make_box(Vector3(1.5, 0.15, 0.15), Color("#f59e0b"), Vector3(0.75, 0, 0), 0.42, 0.25))

	var crane_grapple: Node3D = Node3D.new()
	crane_grapple.position = Vector3(1.48, 0.0, 0.0)
	crane_boom2.add_child(crane_grapple)
	# Vertical hanger cable/link + steel claw jaws
	crane_grapple.add_child(make_cylinder(0.035, 0.035, 0.48, Color("#334155"), 6, Vector3(0, -0.24, 0), 0.5, 0.6))
	crane_grapple.add_child(make_box(Vector3(0.16, 0.12, 0.52), Color("#1f2937"), Vector3(0, -0.46, 0), 0.5, 0.6))
	crane_grapple.add_child(make_box(Vector3(0.14, 0.36, 0.08), Color("#475569"), Vector3(0, -0.64, -0.24), 0.4, 0.7))
	crane_grapple.add_child(make_box(Vector3(0.14, 0.36, 0.08), Color("#475569"), Vector3(0, -0.64, 0.24), 0.4, 0.7))
	var crane_log_holder: Node3D = Node3D.new()
	crane_log_holder.position = Vector3(0, -0.7, 0)
	crane_grapple.add_child(crane_log_holder)

	# 6 Wheels
	for wx: float in [-1.32, -0.32, 1.52]:
		for side: float in [-0.9, 0.9]:
			var w: MeshInstance3D = make_cylinder(0.36, 0.36, 0.22, Color("#1f242b"), 10, Vector3(wx, 0.36, side), 0.92)
			w.rotation_degrees = Vector3(90, 0, 0)
			root.add_child(w)
			var rim: MeshInstance3D = make_cylinder(0.16, 0.16, 0.24, Color("#cbd5e1"), 8, Vector3(wx, 0.36, side), 0.4, 0.5)
			rim.rotation_degrees = Vector3(90, 0, 0)
			root.add_child(rim)
	return {
		"root": root,
		"cargo_holder": cargo_holder,
		"crane_base": crane_base,
		"crane_boom1": crane_boom1,
		"crane_boom2": crane_boom2,
		"crane_grapple": crane_grapple,
		"crane_log_holder": crane_log_holder
	}


static func build_station_worker_model(shirt_color: Color, hat_color: Color) -> Dictionary:
	var root: Node3D = Node3D.new()
	# Legs
	root.add_child(make_box(Vector3(0.16, 0.34, 0.16), Color("#334155"), Vector3(-0.11, 0.17, 0)))
	root.add_child(make_box(Vector3(0.16, 0.34, 0.16), Color("#334155"), Vector3(0.11, 0.17, 0)))
	# Torso / safety vest
	root.add_child(make_box(Vector3(0.46, 0.52, 0.3), shirt_color, Vector3(0, 0.6, 0)))
	# Head + hard hat
	root.add_child(make_cylinder(0.2, 0.2, 0.34, Color("#f2c6a0"), 8, Vector3(0, 1.06, 0)))
	root.add_child(make_cylinder(0.24, 0.26, 0.16, hat_color, 8, Vector3(0, 1.26, 0)))
	# Arms extending forward (+X) ready to carry wood
	var arms: Node3D = Node3D.new()
	arms.position = Vector3(0.16, 0.72, 0.0)
	arms.add_child(make_box(Vector3(0.32, 0.12, 0.12), Color("#f2c6a0"), Vector3(0.12, 0, -0.2)))
	arms.add_child(make_box(Vector3(0.32, 0.12, 0.12), Color("#f2c6a0"), Vector3(0.12, 0, 0.2)))
	root.add_child(arms)
	var carry_holder: Node3D = Node3D.new()
	carry_holder.position = Vector3(0.42, 0.72, 0.0)
	root.add_child(carry_holder)
	return {"root": root, "carry_holder": carry_holder}


