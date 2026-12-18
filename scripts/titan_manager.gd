extends Node3D

signal stats_changed(score: int, time_left: float, active: bool)
signal titan_slain(pos: Vector3)

const TITAN_SCENE_PATH := "res://assets/models/titan.glb"

@export var target_count: int = 6
@export var round_duration: float = 60.0
@export var spawn_min_radius: float = 24.0
@export var spawn_max_radius: float = 82.0

var score := 0
var best_score := 0
var time_left := 60.0
var is_active := false

var _rng := RandomNumberGenerator.new()
var _titan_scene: PackedScene
var _nape_mat: StandardMaterial3D
var _muscle_mat: StandardMaterial3D
var _skin_mats: Array[StandardMaterial3D] = []
var _steam_mesh: SphereMesh
var _targets: Array[Node3D] = []
var _pulse_time := 0.0
var _player_ref: Node3D


func _ready() -> void:
	_rng.seed = 42
	if ResourceLoader.exists(TITAN_SCENE_PATH):
		_titan_scene = load(TITAN_SCENE_PATH) as PackedScene

	_muscle_mat = StandardMaterial3D.new()
	_muscle_mat.albedo_color = Color(0.42, 0.09, 0.08)
	_muscle_mat.roughness = 0.72

	for tint in [
		Color(0.82, 0.68, 0.56), # Armored / tan
		Color(0.78, 0.58, 0.48), # Pure titan flesh
		Color(0.58, 0.14, 0.12), # Colossal / skinless
	]:
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = 0.68
		_skin_mats.append(m)

	_nape_mat = StandardMaterial3D.new()
	_nape_mat.albedo_color = Color(1.0, 0.16, 0.1)
	_nape_mat.emission_enabled = true
	_nape_mat.emission = Color(1.0, 0.24, 0.1)
	_nape_mat.emission_energy_multiplier = 2.6

	var steam_mat := StandardMaterial3D.new()
	steam_mat.albedo_color = Color(0.95, 0.96, 0.98, 0.55)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_steam_mesh = SphereMesh.new()
	_steam_mesh.radius = 1.6
	_steam_mesh.height = 3.2
	_steam_mesh.radial_segments = 8
	_steam_mesh.rings = 5
	_steam_mesh.material = steam_mat

	for i in target_count:
		var t := _create_titan(i)
		add_child(t)
		_targets.append(t)
		_place_titan(t)

	# Keep Titans visible during intro, but countdown starts paused.
	time_left = round_duration
	is_active = false
	stats_changed.emit(score, time_left, is_active)


func set_player(player: Node3D) -> void:
	_player_ref = player


func set_active(active: bool) -> void:
	is_active = active
	stats_changed.emit(score, time_left, is_active)


func restart(start_immediately: bool = true) -> void:
	score = 0
	time_left = round_duration
	is_active = start_immediately
	for t in _targets:
		t.visible = true
		var nape: Area3D = t.get_meta("nape_area")
		if is_instance_valid(nape):
			nape.set_deferred("monitorable", true)
		_place_titan(t)
	stats_changed.emit(score, time_left, is_active)


func _process(delta: float) -> void:
	_pulse_time += delta * 4.5
	_nape_mat.emission_energy_multiplier = 2.1 + sin(_pulse_time) * 0.7

	# Keep nape hitbox aligned with the animated neck bone.
	for t in _targets:
		if not t.visible or not t.has_meta("neck_bone"):
			continue
		var ba: BoneAttachment3D = t.get_meta("neck_bone")
		var nape: Area3D = t.get_meta("nape_area")
		var ts: float = t.get_meta("titan_scale", 8.0)
		if is_instance_valid(ba) and is_instance_valid(nape):
			nape.global_position = ba.global_position - t.global_transform.basis.z * (0.17 * ts)

	if not is_active:
		return

	# Slowly turn Titans to face the player for looming presence.
	if _player_ref != null:
		for t in _targets:
			if not t.visible:
				continue
			var to_p := _player_ref.global_position - t.global_position
			to_p.y = 0.0
			if to_p.length_squared() > 4.0:
				var target_yaw := atan2(to_p.x, to_p.z)
				t.rotation.y = lerp_angle(t.rotation.y, target_yaw, 0.35 * delta)
				# Slow heavy stride forward when far enough.
				if to_p.length() > 16.0:
					t.position += to_p.normalized() * 1.4 * delta

	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		is_active = false
		best_score = maxi(best_score, score)
	stats_changed.emit(score, time_left, is_active)


func register_slice(nape: Area3D) -> bool:
	if not is_active or nape == null:
		return false
	var target: Node3D = nape.get_meta("titan_root", nape.get_parent()) as Node3D
	if target == null or not target.visible:
		return false

	score += 1
	best_score = maxi(best_score, score)
	var hit_pos := nape.global_position
	_spawn_steam(hit_pos)
	target.visible = false
	nape.set_deferred("monitorable", false)
	titan_slain.emit(hit_pos)
	stats_changed.emit(score, time_left, is_active)

	var timer := get_tree().create_timer(2.2)
	timer.timeout.connect(_respawn_titan.bind(target, nape))
	return true


func get_nearest_titan_direction(origin: Vector3, cam_basis: Basis) -> String:
	var best_dist := INF
	var best_pos := Vector3.ZERO
	for t in _targets:
		if not t.visible:
			continue
		var d := origin.distance_to(t.global_position + Vector3.UP * 12.0)
		if d < best_dist:
			best_dist = d
			best_pos = t.global_position
	if best_dist == INF:
		return "TITAN: --"
	var to_t := (best_pos - origin)
	to_t.y = 0.0
	if to_t.length_squared() < 0.01:
		return "TITAN: ^ 0m"
	to_t = to_t.normalized()
	var fwd := -cam_basis.z
	fwd.y = 0.0
	var right := cam_basis.x
	right.y = 0.0
	var f_dot := fwd.normalized().dot(to_t)
	var r_dot := right.normalized().dot(to_t)
	var arrow := "^"
	if f_dot < -0.35:
		arrow = "v"
	elif r_dot > 0.35:
		arrow = ">"
	elif r_dot < -0.35:
		arrow = "<"
	return "TITAN: %s %dm" % [arrow, int(round(best_dist))]


func _spawn_steam(pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.82
	p.amount = 22
	p.lifetime = 1.4
	p.mesh = _steam_mesh
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3(0.0, 2.5, 0.0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 2.0
	p.position = pos
	p.emitting = true
	add_child(p)
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


func _respawn_titan(target: Node3D, nape: Area3D) -> void:
	if not is_instance_valid(target) or not is_instance_valid(nape):
		return
	_place_titan(target)
	target.visible = true
	nape.set_deferred("monitorable", true)


func _create_titan(idx: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Titan_%d" % idx
	var skin_mat := _skin_mats[idx % _skin_mats.size()]
	var titan_scale := _rng.randf_range(7.2, 9.6)

	var nape := Area3D.new()
	nape.name = "Nape"
	nape.add_to_group("titan_nape")
	nape.monitoring = false
	nape.monitorable = true
	nape.set_meta("titan_root", root)

	var nape_vis := MeshInstance3D.new()
	var nape_mesh := BoxMesh.new()
	nape_mesh.size = Vector3(1.5, 1.35, 0.55)
	nape_mesh.material = _nape_mat
	nape_vis.mesh = nape_mesh
	nape.add_child(nape_vis)

	var nape_col := CollisionShape3D.new()
	var nape_shape := BoxShape3D.new()
	nape_shape.size = Vector3(2.4, 2.2, 1.5)
	nape_col.shape = nape_shape
	nape.add_child(nape_col)

	var attached_to_bone := false
	if _titan_scene != null:
		var model := _titan_scene.instantiate()
		model.scale = Vector3.ONE * titan_scale
		root.add_child(model)
		_apply_titan_materials(model, skin_mat)

		var anim := _find_node_by_class(model, "AnimationPlayer") as AnimationPlayer
		if anim != null:
			var clips := ["walk", "idle", "sneak_pose"]
			var chosen: String = clips[idx % clips.size()]
			if anim.has_animation(chosen):
				var a := anim.get_animation(chosen)
				a.loop_mode = Animation.LOOP_LINEAR
				anim.play(chosen)
				anim.speed_scale = _rng.randf_range(0.5, 0.72)

		var skel := _find_node_by_class(model, "Skeleton3D") as Skeleton3D
		if skel != null:
			var neck_idx := -1
			for b_i in skel.get_bone_count():
				if "neck" in skel.get_bone_name(b_i).to_lower():
					neck_idx = b_i
					break
			if neck_idx >= 0:
				var ba := BoneAttachment3D.new()
				ba.bone_idx = neck_idx
				skel.add_child(ba)
				root.set_meta("neck_bone", ba)
				root.set_meta("titan_scale", titan_scale)
				nape.position = Vector3(0.0, 1.48 * titan_scale, -0.18 * titan_scale)
				root.add_child(nape)
				attached_to_bone = true

	if not attached_to_bone:
		var fallback_body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.6, 13.0, 1.8)
		bm.material = skin_mat
		fallback_body.mesh = bm
		fallback_body.position.y = 6.5
		root.add_child(fallback_body)
		nape.position = Vector3(0.0, 1.48 * titan_scale, -0.16 * titan_scale)
		root.add_child(nape)

	root.set_meta("nape_area", nape)
	return root


func _apply_titan_materials(node: Node, skin_mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s_i in mi.mesh.get_surface_count():
				var orig := mi.mesh.surface_get_material(s_i)
				var mname := orig.resource_name.to_lower() if orig != null else ""
				if "joint" in mname:
					mi.set_surface_override_material(s_i, _muscle_mat)
				else:
					mi.set_surface_override_material(s_i, skin_mat)
	for child in node.get_children():
		_apply_titan_materials(child, skin_mat)


func _find_node_by_class(node: Node, cname: String) -> Node:
	if node.get_class() == cname:
		return node
	for child in node.get_children():
		var found := _find_node_by_class(child, cname)
		if found != null:
			return found
	return null


func _place_titan(target: Node3D) -> void:
	var angle := _rng.randf() * TAU
	var dist := _rng.randf_range(spawn_min_radius, spawn_max_radius)
	target.position = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
	target.rotation = Vector3(0.0, atan2(-cos(angle), -sin(angle)), 0.0)
