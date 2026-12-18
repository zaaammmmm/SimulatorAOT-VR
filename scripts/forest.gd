extends Node3D

@export var tree_count: int = 36
@export var perimeter_count: int = 20
@export var area_radius: float = 108.0
@export var min_clear_radius: float = 15.0

var tree_colliders: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 104

	var bark_mat := _make_pbr(
		"res://assets/textures/bark_brown_02_diff.jpg",
		"res://assets/textures/bark_brown_02_nor.jpg",
		"res://assets/textures/bark_brown_02_rough.jpg",
		Vector3(3.5, 13.0, 1.0),
		Color(0.92, 0.86, 0.8)
	)
	var moss_mat := _make_pbr(
		"res://assets/textures/moss_wood_diff.jpg",
		"res://assets/textures/moss_wood_nor.jpg",
		"res://assets/textures/moss_wood_rough.jpg",
		Vector3(2.5, 3.5, 1.0),
		Color(0.85, 0.92, 0.78)
	)
	var rock_mat := _make_pbr(
		"res://assets/textures/rock_boulder_dry_diff.jpg",
		"res://assets/textures/rock_boulder_dry_nor.jpg",
		"res://assets/textures/rock_boulder_dry_rough.jpg",
		Vector3(2.0, 2.0, 1.0),
		Color(0.76, 0.8, 0.74)
	)

	var canopy_mats: Array[StandardMaterial3D] = []
	for tint in [
		Color(0.24, 0.44, 0.18),
		Color(0.18, 0.36, 0.15),
		Color(0.30, 0.50, 0.21),
	]:
		canopy_mats.append(_make_pbr(
			"res://assets/textures/canopy_diff.jpg",
			"res://assets/textures/canopy_nor.jpg",
			"",
			Vector3(3.0, 3.0, 1.0),
			tint,
			0.9
		))

	# Shared unit meshes scaled per tree to minimize GPU state changes.
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.62
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 12
	trunk_mesh.material = bark_mat

	var root_mesh := CylinderMesh.new()
	root_mesh.top_radius = 0.22
	root_mesh.bottom_radius = 0.75
	root_mesh.height = 1.0
	root_mesh.radial_segments = 8
	root_mesh.material = moss_mat

	var branch_mesh := CylinderMesh.new()
	branch_mesh.top_radius = 0.18
	branch_mesh.bottom_radius = 0.45
	branch_mesh.height = 1.0
	branch_mesh.radial_segments = 7
	branch_mesh.material = bark_mat

	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.0
	canopy_mesh.height = 1.35
	canopy_mesh.radial_segments = 10
	canopy_mesh.rings = 6

	var positions: Array[Vector2] = []
	for i in tree_count:
		var pos := _pick_tree_pos(positions, min_clear_radius, area_radius, 11.0)
		positions.append(pos)
		var h := _rng.randf_range(54.0, 78.0)
		var r := _rng.randf_range(2.2, 3.7)
		_spawn_tree(Vector3(pos.x, 0.0, pos.y), h, r, trunk_mesh, root_mesh, branch_mesh, canopy_mesh, canopy_mats, true)

	for i in perimeter_count:
		var angle := (float(i) / float(perimeter_count)) * TAU + _rng.randf_range(-0.1, 0.1)
		var dist := _rng.randf_range(area_radius + 6.0, area_radius + 24.0)
		var h := _rng.randf_range(68.0, 92.0)
		var r := _rng.randf_range(3.2, 5.2)
		_spawn_tree(Vector3(cos(angle) * dist, 0.0, sin(angle) * dist), h, r, trunk_mesh, root_mesh, branch_mesh, canopy_mesh, canopy_mats, false)

	_scatter_props(rock_mat, moss_mat, canopy_mats[1])


func _spawn_tree(
	pos: Vector3,
	height: float,
	radius: float,
	trunk_mesh: CylinderMesh,
	root_mesh: CylinderMesh,
	branch_mesh: CylinderMesh,
	canopy_mesh: SphereMesh,
	canopy_mats: Array[StandardMaterial3D],
	grappleable: bool
) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = _rng.randf() * TAU
	tree_colliders.append({"pos": Vector2(pos.x, pos.z), "radius": radius * 1.15})
	if grappleable:
		body.add_to_group("grappleable")

	var trunk := MeshInstance3D.new()
	trunk.mesh = trunk_mesh
	trunk.scale = Vector3(radius, height, radius)
	trunk.position.y = height * 0.5
	body.add_child(trunk)

	# Flared mossy root buttresses anchoring the trunk.
	var root_count := 4
	for r_i in root_count:
		var a := (float(r_i) / float(root_count)) * TAU + _rng.randf_range(-0.25, 0.25)
		var root := MeshInstance3D.new()
		root.mesh = root_mesh
		var rh := _rng.randf_range(7.0, 12.0)
		root.scale = Vector3(radius * 0.85, rh, radius * 0.85)
		root.position = Vector3(cos(a) * radius * 0.72, rh * 0.36, sin(a) * radius * 0.72)
		root.rotation = Vector3(sin(a) * 0.38, 0.0, -cos(a) * 0.38)
		body.add_child(root)

	# Spreading high branches.
	var branch_count := _rng.randi_range(3, 5)
	for b_i in branch_count:
		var a := _rng.randf() * TAU
		var by := height * _rng.randf_range(0.52, 0.84)
		var blen := _rng.randf_range(10.0, 19.0)
		var br := radius * _rng.randf_range(0.32, 0.48)
		var branch := MeshInstance3D.new()
		branch.mesh = branch_mesh
		branch.scale = Vector3(br, blen, br)
		var tilt := _rng.randf_range(0.75, 1.1)
		branch.rotation = Vector3(sin(a) * tilt, 0.0, -cos(a) * tilt)
		var offset_dir := Vector3(cos(a) * sin(tilt), cos(tilt), sin(a) * sin(tilt))
		branch.position = Vector3(0.0, by, 0.0) + offset_dir * (blen * 0.42)
		branch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(branch)

	# Layered canopy clusters.
	var cluster_count := 5
	for c_i in cluster_count:
		var a := (float(c_i) / float(cluster_count)) * TAU + _rng.randf_range(-0.3, 0.3)
		var crown := MeshInstance3D.new()
		crown.mesh = canopy_mesh
		crown.material_override = canopy_mats[_rng.randi() % canopy_mats.size()]
		var cr := radius * _rng.randf_range(3.6, 5.4)
		var ch := cr * _rng.randf_range(0.55, 0.8)
		crown.scale = Vector3(cr, ch, cr)
		var dist := radius * _rng.randf_range(1.2, 3.0) if c_i > 0 else 0.0
		var cy := height + (cr * 0.25 if c_i == 0 else _rng.randf_range(-6.0, 2.5))
		crown.position = Vector3(cos(a) * dist, cy, sin(a) * dist)
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(crown)

	if grappleable:
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius * 0.88
		shape.height = height
		col.shape = shape
		col.position.y = height * 0.5
		body.add_child(col)

	add_child(body)


func _scatter_props(rock_mat: Material, moss_mat: Material, bush_mat: Material) -> void:
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.3
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	rock_mesh.material = rock_mat
	_add_multimesh("Boulders", rock_mesh, 85, func() -> Transform3D:
		var p := _rand_ground_pos(9.0, area_radius + 4.0)
		var s := Vector3(_rng.randf_range(0.8, 3.2), _rng.randf_range(0.5, 1.9), _rng.randf_range(0.8, 3.0))
		var b := Basis.from_euler(Vector3(_rng.randf() * 0.4, _rng.randf() * TAU, _rng.randf() * 0.4)).scaled_local(s)
		return Transform3D(b, Vector3(p.x, s.y * 0.28, p.y))
	)

	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.55
	log_mesh.bottom_radius = 0.72
	log_mesh.height = 1.0
	log_mesh.radial_segments = 8
	log_mesh.material = moss_mat
	_add_multimesh("FallenLogs", log_mesh, 26, func() -> Transform3D:
		var p := _rand_ground_pos(12.0, area_radius)
		var length := _rng.randf_range(6.0, 14.0)
		var rad := _rng.randf_range(0.7, 1.4)
		var b := Basis.from_euler(Vector3(PI * 0.5, _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08))).scaled_local(Vector3(rad, length, rad))
		return Transform3D(b, Vector3(p.x, rad * 0.42, p.y))
	)

	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 1.0
	bush_mesh.height = 1.0
	bush_mesh.radial_segments = 6
	bush_mesh.rings = 3
	bush_mesh.material = bush_mat
	_add_multimesh("Undergrowth", bush_mesh, 130, func() -> Transform3D:
		var p := _rand_ground_pos(7.0, area_radius + 4.0)
		var s := Vector3(_rng.randf_range(1.2, 3.4), _rng.randf_range(0.6, 1.6), _rng.randf_range(1.2, 3.4))
		var b := Basis.from_euler(Vector3(0.0, _rng.randf() * TAU, 0.0)).scaled_local(s)
		return Transform3D(b, Vector3(p.x, s.y * 0.35, p.y))
	)


func _add_multimesh(node_name: String, mesh: Mesh, count: int, make_xf: Callable) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, make_xf.call())
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _pick_tree_pos(existing: Array[Vector2], r_min: float, r_max: float, min_gap: float) -> Vector2:
	for _attempt in 24:
		var p := _rand_ground_pos(r_min, r_max)
		var ok := true
		for other in existing:
			if p.distance_to(other) < min_gap:
				ok = false
				break
		if ok:
			return p
	return _rand_ground_pos(r_min, r_max)


func _rand_ground_pos(r_min: float, r_max: float) -> Vector2:
	var angle := _rng.randf() * TAU
	var dist := sqrt(_rng.randf_range(0.0, 1.0)) * (r_max - r_min) + r_min
	return Vector2(cos(angle) * dist, sin(angle) * dist)


func _make_pbr(
	diff_path: String,
	nor_path: String,
	rough_path: String,
	uv_scale: Vector3,
	tint: Color,
	rough_val: float = 1.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if diff_path != "" and ResourceLoader.exists(diff_path):
		mat.albedo_texture = load(diff_path)
	if nor_path != "" and ResourceLoader.exists(nor_path):
		mat.normal_enabled = true
		mat.normal_scale = 0.9
		mat.normal_texture = load(nor_path)
	if rough_path != "" and ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path)
	mat.roughness = rough_val
	mat.uv1_scale = uv_scale
	return mat
