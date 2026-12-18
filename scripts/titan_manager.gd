extends Node3D

signal stats_changed(score: int, time_left: float, active: bool)
signal titan_slain(pos: Vector3, combo: int)
signal titan_fell(pos: Vector3)

const TITAN_SCENE_PATH := "res://assets/models/titan.glb"
const COMBO_WINDOW := 8.5
const MIN_SPAWN_SEP := 34.0
const MIN_TITAN_SEP := 24.0

@export var target_count: int = 6
@export var round_duration: float = 60.0
@export var spawn_min_radius: float = 30.0
@export var spawn_max_radius: float = 88.0

var _speed_mult := 1.0
var _nape_scale := 1.32
var _chase_radius := 52.0

var score := 0
var best_score := 0
var combo := 0
var max_combo := 0
var combo_timer := 0.0
var time_left := 60.0
var is_active := false

var _rng := RandomNumberGenerator.new()
var _titan_scene: PackedScene
var _nape_mat: StandardMaterial3D
var _muscle_mat: StandardMaterial3D
var _skin_mats: Array[StandardMaterial3D] = []
var _steam_mesh: SphereMesh
var _targets: Array[Node3D] = []
var _state := {}
var _trees: Array[Dictionary] = []
var _pulse_time := 0.0
var _player_ref: Node3D


func _ready() -> void:
	_rng.seed = 42
	var cfg := GameConfig.current()
	target_count = int(cfg["titan_count"])
	round_duration = float(cfg["round_duration"])
	_speed_mult = float(cfg["titan_speed_mult"])
	_nape_scale = float(cfg["nape_scale"])
	_chase_radius = float(cfg["chase_radius"])
	if ResourceLoader.exists(TITAN_SCENE_PATH):
		_titan_scene = load(TITAN_SCENE_PATH) as PackedScene

	_muscle_mat = StandardMaterial3D.new()
	_muscle_mat.albedo_color = Color(0.42, 0.09, 0.08)
	_muscle_mat.roughness = 0.72

	for tint in [
		Color(0.82, 0.68, 0.56),
		Color(0.78, 0.58, 0.48),
		Color(0.58, 0.14, 0.12),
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
	_steam_mesh.radius = 1.8
	_steam_mesh.height = 3.6
	_steam_mesh.radial_segments = 8
	_steam_mesh.rings = 5
	_steam_mesh.material = steam_mat

	for i in target_count:
		var t := _create_titan(i)
		add_child(t)
		_targets.append(t)
		_reset_titan(t)

	restart(true)


func set_player(player: Node3D) -> void:
	_player_ref = player


func set_trees(trees: Array[Dictionary]) -> void:
	_trees = trees


func set_active(active: bool) -> void:
	is_active = active
	for t in _targets:
		var d: Dictionary = _state[t]
		var anim: AnimationPlayer = d["anim"]
		if anim != null and d["mode"] != "dying":
			if active:
				anim.play()
			else:
				anim.pause()
	stats_changed.emit(score, time_left, is_active)


func restart(start_immediately: bool = true) -> void:
	score = 0
	combo = 0
	max_combo = 0
	combo_timer = 0.0
	time_left = round_duration
	is_active = start_immediately
	for t in _targets:
		_reset_titan(t)
	stats_changed.emit(score, time_left, is_active)


func _reset_titan(t: Node3D) -> void:
	var d: Dictionary = _state[t]
	var old_tween: Tween = d["tween"]
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()
	d["tween"] = null
	d["mode"] = "patrol"
	d["idle_timer"] = 0.0
	d["waypoint"] = _rand_point()

	t.visible = true
	var sector: float = float(d["sector_angle"])
	var p := _pick_spread_point(t, sector)
	t.position = p
	t.rotation = Vector3(0.0, atan2(-p.x, -p.z), 0.0)
	d["waypoint"] = _pick_spread_point(t, sector + _rng.randf_range(-0.7, 0.7))

	var nape: Area3D = d["nape"]
	if is_instance_valid(nape):
		nape.set_deferred("monitorable", true)
	var bcol: CollisionShape3D = d["body_col"]
	if is_instance_valid(bcol):
		bcol.set_deferred("disabled", false)

	_play_clip(d, "walk", float(d["walk_speed"]))


func _process(delta: float) -> void:
	_pulse_time += delta * 4.5
	_nape_mat.emission_energy_multiplier = 2.1 + sin(_pulse_time) * 0.7

	if combo_timer > 0.0 and is_active:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0

	for t in _targets:
		if not t.visible:
			continue
		var d: Dictionary = _state[t]
		var ba: BoneAttachment3D = d["neck_bone"]
		var nape: Area3D = d["nape"]
		var ts: float = d["scale"]
		if d["mode"] != "dying" and is_instance_valid(ba) and is_instance_valid(nape):
			nape.global_position = ba.global_position - t.global_transform.basis.z * (0.17 * ts)
		if is_active and d["mode"] != "dying":
			_update_titan_ai(t, d, delta)

	if not is_active:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		is_active = false
		best_score = maxi(best_score, score)
	stats_changed.emit(score, time_left, is_active)


func _update_titan_ai(t: Node3D, d: Dictionary, delta: float) -> void:
	var ts: float = d["scale"]
	var target_pos: Vector3 = d["waypoint"]
	var dist_player := INF
	var player_pos := Vector3.ZERO
	if _player_ref != null:
		player_pos = Vector3(_player_ref.global_position.x, 0.0, _player_ref.global_position.z)
		dist_player = t.position.distance_to(player_pos)

	if dist_player <= 11.5:
		# Stop cleanly and face player instead of walking in place.
		d["mode"] = "idle"
		var to_p := player_pos - t.position
		if to_p.length_squared() > 0.1:
			t.rotation.y = lerp_angle(t.rotation.y, atan2(to_p.x, to_p.z), 1.6 * delta)
		_play_clip(d, "idle", 0.6)
		return

	if dist_player < _chase_radius:
		d["mode"] = "chase"
		# Flank at a unique angle around the player so Titans surround instead of clumping.
		var flank: float = float(d["sector_angle"])
		target_pos = player_pos + Vector3(cos(flank), 0.0, sin(flank)) * 16.0
	elif d["mode"] == "chase":
		d["mode"] = "patrol"
		d["waypoint"] = _pick_spread_point(t, float(d["sector_angle"]) + _rng.randf_range(-0.9, 0.9))
		target_pos = d["waypoint"]

	if d["mode"] == "idle":
		d["idle_timer"] -= delta
		_play_clip(d, "idle", 0.58)
		if d["idle_timer"] <= 0.0:
			d["mode"] = "patrol"
			d["waypoint"] = _rand_point()
		return

	var to_target := target_pos - t.position
	to_target.y = 0.0
	var dist := to_target.length()
	if d["mode"] == "patrol" and dist < 4.5:
		d["mode"] = "idle"
		d["idle_timer"] = _rng.randf_range(1.5, 3.2)
		_play_clip(d, "idle", 0.58)
		return

	if dist > 0.1:
		var dir := to_target / dist
		var desired_yaw := atan2(dir.x, dir.z)
		t.rotation.y = lerp_angle(t.rotation.y, desired_yaw, 1.35 * delta)

		var anim_speed: float = d["walk_speed"]
		if d["mode"] == "chase" and dist_player > 26.0:
			_play_clip(d, "walk", anim_speed * 1.18)
		else:
			_play_clip(d, "walk", anim_speed)

		# Match ground speed to Mixamo stride scaled to Titan height so feet never slide.
		var anim: AnimationPlayer = d["anim"]
		var cur_rate := anim.speed_scale if anim != null else anim_speed
		var move_speed := 1.05 * ts * cur_rate
		var forward := Vector3(sin(t.rotation.y), 0.0, cos(t.rotation.y))
		var sep := Vector3.ZERO
		for other in _targets:
			if other == t or not other.visible:
				continue
			var od: Dictionary = _state[other]
			if od["mode"] == "dying":
				continue
			var diff := t.position - other.position
			diff.y = 0.0
			var odist := diff.length()
			if odist > 0.01 and odist < MIN_TITAN_SEP:
				sep += (diff / odist) * ((MIN_TITAN_SEP - odist) / MIN_TITAN_SEP) * 6.5
		t.position += (forward * move_speed + sep) * delta
		_resolve_tree_collisions(t, ts)
		var horiz := Vector2(t.position.x, t.position.z)
		if horiz.length() > spawn_max_radius + 10.0:
			var clamped := horiz.normalized() * (spawn_max_radius + 10.0)
			t.position.x = clamped.x
			t.position.z = clamped.y
			d["waypoint"] = _rand_point()


func _play_clip(d: Dictionary, clip: String, speed: float) -> void:
	var anim: AnimationPlayer = d["anim"]
	if anim == null or not anim.has_animation(clip):
		return
	if d["clip"] != clip:
		d["clip"] = clip
		anim.play(clip, 0.25)
	anim.speed_scale = speed


func register_slice(nape: Area3D) -> bool:
	if not is_active or nape == null:
		return false
	var target: Node3D = nape.get_meta("titan_root", nape.get_parent()) as Node3D
	if target == null or not _state.has(target):
		return false
	var d: Dictionary = _state[target]
	if d["mode"] == "dying" or not target.visible:
		return false

	score += 1
	best_score = maxi(best_score, score)
	combo = combo + 1 if combo_timer > 0.0 else 1
	max_combo = maxi(max_combo, combo)
	combo_timer = COMBO_WINDOW

	d["mode"] = "dying"
	nape.set_deferred("monitorable", false)
	var bcol: CollisionShape3D = d["body_col"]
	if is_instance_valid(bcol):
		bcol.set_deferred("disabled", true)

	var anim: AnimationPlayer = d["anim"]
	if anim != null:
		anim.pause()

	var hit_pos := nape.global_position
	_spawn_steam(hit_pos, 18)
	_spawn_steam(target.global_position + Vector3.UP * (d["scale"] * 0.9), 14)
	titan_slain.emit(hit_pos, combo)
	stats_changed.emit(score, time_left, is_active)

	# Heavy gravity-accelerated topple, ground slam steam, then evaporate into the floor.
	var fall_dir := 1.0 if _rng.randf() > 0.4 else -1.0
	var tw := create_tween()
	d["tween"] = tw
	tw.tween_property(target, "rotation:x", deg_to_rad(84.0 * fall_dir), 1.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		var ts_val: float = float(d["scale"])
		var impact: Vector3 = target.global_position + Vector3(sin(target.rotation.y), 0.0, cos(target.rotation.y)) * (ts_val * 0.9 * fall_dir)
		_spawn_steam(impact + Vector3.UP * 1.2, 24)
		titan_fell.emit(impact)
	)
	tw.tween_interval(0.35)
	tw.tween_property(target, "position:y", -3.8, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: target.visible = false)
	tw.tween_interval(1.4)
	tw.tween_callback(func() -> void:
		if is_active:
			_reset_titan(target)
	)
	return true


func get_titan_mode(t: Node3D) -> String:
	return _state[t]["mode"] if _state.has(t) else ""


func get_nearest_titan_direction(origin: Vector3, cam_basis: Basis) -> String:
	var best_dist := INF
	var best_pos := Vector3.ZERO
	for t in _targets:
		var d_info: Dictionary = _state[t]
		if not t.visible or d_info["mode"] == "dying":
			continue
		var d := origin.distance_to(t.global_position + Vector3.UP * 12.0)
		if d < best_dist:
			best_dist = d
			best_pos = t.global_position
	if best_dist == INF:
		return "TITAN: --"
	var to_t := best_pos - origin
	to_t.y = 0.0
	if to_t.length_squared() < 0.01:
		return "TITAN  ^  0m"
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
	return "TITAN  %s  %dm" % [arrow, int(round(best_dist))]


func _spawn_steam(pos: Vector3, count: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.82
	p.amount = count
	p.lifetime = 1.4
	p.mesh = _steam_mesh
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3(0.0, 2.6, 0.0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 2.1
	p.position = pos
	p.emitting = true
	add_child(p)
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


func _create_titan(idx: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Titan_%d" % idx
	var skin_mat := _skin_mats[idx % _skin_mats.size()]
	var titan_scale := _rng.randf_range(7.2, 9.5)

	# Grappleable torso so players can hook onto a Titan's shoulders/back.
	var body := StaticBody3D.new()
	body.name = "GrappleBody"
	body.add_to_group("grappleable")
	var bcol := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = titan_scale * 0.28
	cap.height = titan_scale * 1.45
	bcol.shape = cap
	bcol.position.y = titan_scale * 0.85
	body.add_child(bcol)
	root.add_child(body)

	var nape := Area3D.new()
	nape.name = "Nape"
	nape.add_to_group("titan_nape")
	nape.monitoring = false
	nape.monitorable = true
	nape.set_meta("titan_root", root)

	var nape_vis := MeshInstance3D.new()
	var nape_mesh := BoxMesh.new()
	nape_mesh.size = Vector3(1.5, 1.35, 0.55) * _nape_scale
	nape_mesh.material = _nape_mat
	nape_vis.mesh = nape_mesh
	nape.add_child(nape_vis)

	var nape_col := CollisionShape3D.new()
	var nape_shape := BoxShape3D.new()
	nape_shape.size = Vector3(2.4, 2.2, 1.6) * _nape_scale
	nape_col.shape = nape_shape
	nape.add_child(nape_col)
	nape.position = Vector3(0.0, 1.48 * titan_scale, -0.18 * titan_scale)
	root.add_child(nape)

	var anim: AnimationPlayer = null
	var neck_bone: BoneAttachment3D = null
	if _titan_scene != null:
		var model := _titan_scene.instantiate()
		model.scale = Vector3.ONE * titan_scale
		root.add_child(model)
		_apply_titan_materials(model, skin_mat)

		anim = _find_node_by_class(model, "AnimationPlayer") as AnimationPlayer
		if anim != null:
			for cname in ["walk", "idle", "run", "sneak_pose"]:
				if anim.has_animation(cname):
					anim.get_animation(cname).loop_mode = Animation.LOOP_LINEAR

		var skel := _find_node_by_class(model, "Skeleton3D") as Skeleton3D
		if skel != null:
			for b_i in skel.get_bone_count():
				if "neck" in skel.get_bone_name(b_i).to_lower():
					neck_bone = BoneAttachment3D.new()
					neck_bone.bone_idx = b_i
					skel.add_child(neck_bone)
					break

	_state[root] = {
		"mode": "patrol",
		"sector_angle": (float(idx) / float(maxi(1, target_count))) * TAU,
		"waypoint": Vector3.ZERO,
		"idle_timer": 0.0,
		"scale": titan_scale,
		"walk_speed": _rng.randf_range(0.52, 0.66) * _speed_mult,
		"anim": anim,
		"clip": "",
		"nape": nape,
		"body_col": bcol,
		"neck_bone": neck_bone,
		"tween": null,
	}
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
				mi.set_surface_override_material(s_i, _muscle_mat if "joint" in mname else skin_mat)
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


func _resolve_tree_collisions(t: Node3D, titan_scale: float) -> void:
	if _trees.is_empty():
		return
	var titan_r := titan_scale * 0.44
	var p := Vector2(t.position.x, t.position.z)
	for tr in _trees:
		var tp: Vector2 = tr["pos"]
		var min_d: float = float(tr["radius"]) + titan_r
		var diff := p - tp
		var dist_sq := diff.length_squared()
		if dist_sq < min_d * min_d:
			var dist := sqrt(dist_sq)
			var push_dir := diff / dist if dist > 0.001 else Vector2.RIGHT
			p = tp + push_dir * min_d
	t.position.x = p.x
	t.position.z = p.y


func _pick_spread_point(exclude: Node3D, preferred_angle: float) -> Vector3:
	var best := _rand_point()
	var best_min_d := -1.0
	for attempt in 20:
		var spread := 0.45 if attempt < 8 else PI
		var angle := preferred_angle + _rng.randf_range(-spread, spread)
		var dist := _rng.randf_range(spawn_min_radius, spawn_max_radius)
		var cand := Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		var min_d := INF
		if _player_ref != null:
			var pp := Vector3(_player_ref.global_position.x, 0.0, _player_ref.global_position.z)
			min_d = minf(min_d, cand.distance_to(pp))
		else:
			min_d = minf(min_d, cand.length())
		for other in _targets:
			if other == exclude or not other.visible:
				continue
			min_d = minf(min_d, cand.distance_to(Vector3(other.position.x, 0.0, other.position.z)))
		var cand2 := Vector2(cand.x, cand.z)
		for tr in _trees:
			var clearance: float = cand2.distance_to(tr["pos"]) - float(tr["radius"]) - 4.5
			if clearance < 0.0:
				min_d = minf(min_d, clearance)
		if min_d >= MIN_SPAWN_SEP:
			return cand
		if min_d > best_min_d:
			best_min_d = min_d
			best = cand
	return best


func _rand_point() -> Vector3:
	var angle := _rng.randf() * TAU
	var dist := _rng.randf_range(spawn_min_radius, spawn_max_radius)
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
