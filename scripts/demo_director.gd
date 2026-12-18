extends Node

# Opt-in cinematic demo autopilot (active only when launched with `-- --demo`).

var _player: CharacterBody3D
var _cam: Camera3D
var _titans: Node3D
var _forest: Node3D

var _t := 0.0
var _yaw := 0.0
var _pitch := 0.08
var _target: Node3D
var _flank_side := 1.0
var _watch_pos := Vector3.ZERO
var _watch_until := 0.0
var _kills := 0
var _hook_timer := 0.0
var _swing_started := false


func init(player: CharacterBody3D, titans: Node3D, forest: Node3D) -> void:
	_player = player
	_cam = player.camera as Camera3D
	_titans = titans
	_forest = forest
	_player.demo_set_look(_yaw, _pitch)


func _physics_process(delta: float) -> void:
	if _player == null or not _player.gameplay_active:
		return
	_t += delta
	if _hook_timer > 0.0:
		_hook_timer -= delta

	# Keep gas healthy during showcase.
	if _player.gas < 30.0:
		_player.gas = minf(100.0, _player.gas + 50.0 * delta)

	var aim_point: Vector3 = _cam.global_position + Vector3(-sin(_yaw), 0.1, -cos(_yaw)) * 25.0
	var look_speed := 3.2
	_player.demo_move = Vector2.ZERO
	_player.demo_boost = false

	if _t < 2.6:
		# 1. Look smoothly around the misty forest & looming Titans.
		var nearest := _find_nearest_titan()
		if nearest != null:
			var base_dir := nearest.global_position - _player.global_position
			base_dir.y = 0.0
			var rotated := base_dir.normalized().rotated(Vector3.UP, sin(_t * 1.15) * 0.42)
			aim_point = _cam.global_position + rotated * 26.0 + Vector3(0.0, 6.0 + sin(_t * 1.4) * 3.5, 0.0)
	elif _t < 4.8:
		# 2. Take a few grounded walking steps (footsteps SFX + head-bob).
		var nearest := _find_nearest_titan()
		if nearest != null:
			var side_dir := (nearest.global_position - _player.global_position).normalized().rotated(Vector3.UP, 0.45)
			aim_point = _cam.global_position + side_dir * 25.0 + Vector3(0.0, 3.0, 0.0)
		_player.demo_move = Vector2(0.0, 1.0)
		look_speed = 3.5
	elif _t < 10.6:
		# 3. High soaring ODM launch into the canopy (hooks strictly to high trees).
		if not _swing_started:
			_swing_started = true
			_fire_tree_hook("left", -0.45, 34.0)
			_fire_tree_hook("right", 0.45, 34.0)
		_player.demo_boost = _t > 5.0 and _t < 9.6
		var cruise_dir := Vector3(-sin(_yaw + 0.12), 0.0, -cos(_yaw + 0.12)).normalized()
		var cruise_vel := cruise_dir * 24.0 + Vector3(0.0, clampf(21.0 - _player.global_position.y, -4.0, 12.0), 0.0)
		_player.velocity = _player.velocity.lerp(cruise_vel, 1.0 - exp(-2.6 * delta))
		aim_point = _cam.global_position + _player.velocity.normalized() * 32.0 + Vector3(0.0, -1.5, 0.0)
		look_speed = 2.8
		if _t > 9.8:
			_player.detach_hook("left")
			_player.detach_hook("right")
	elif _t < 27.0:
		# 4. Hunt & slice two Titans via high curved flank behind the nape (never hitting chest).
		if _t < _watch_until:
			_player.detach_hook("left")
			_player.detach_hook("right")
			_player.demo_boost = false
			aim_point = _watch_pos + Vector3(0.0, 5.0, 0.0)
			# Glide gently upward/backward to admire the toppling Titan & steam.
			_player.velocity = _player.velocity.lerp(Vector3(0.0, 1.5, 0.0), 1.0 - exp(-2.5 * delta))
			look_speed = 4.0
		else:
			if _target == null or not is_instance_valid(_target) or not _target.visible or _titans.get_titan_mode(_target) == "dying":
				_target = _find_nearest_titan()
				_flank_side = 1.0 if (_kills % 2 == 0) else -1.0
				_player.detach_hook("left")
				_player.detach_hook("right")
				_hook_timer = 0.0
			if _target != null:
				var nape: Area3D = _target.get_meta("nape_area")
				var nape_pos: Vector3 = nape.global_position if is_instance_valid(nape) else _target.global_position + Vector3(0.0, 13.0, 0.0)
				var t_fwd := Vector3(sin(_target.rotation.y), 0.0, cos(_target.rotation.y)).normalized()
				var t_back := -t_fwd
				var t_right := Vector3(t_fwd.z, 0.0, -t_fwd.x) * _flank_side

				var to_player := _cam.global_position - _target.global_position
				var to_p_horiz := Vector3(to_player.x, 0.0, to_player.z).normalized()
				var dist_nape: float = _cam.global_position.distance_to(nape_pos)
				var behind_dot := t_back.dot(to_p_horiz)

				# Stage A: if in front of Titan, arc high & wide around its side flank.
				# Stage B: once behind Titan, dive straight into the glowing nape.
				var dest: Vector3
				if behind_dot < 0.25 and dist_nape > 6.5:
					dest = _target.global_position + t_right * 14.0 + t_back * 10.0 + Vector3(0.0, 18.5, 0.0)
				elif dist_nape > 7.5:
					dest = nape_pos + t_back * 4.5 + Vector3(0.0, 2.0, 0.0)
				else:
					dest = nape_pos

				if dist_nape <= 18.0:
					_player.detach_hook("left")
					_player.detach_hook("right")
				elif _hook_timer <= 0.0:
					_hook_timer = 2.0
					_fire_tree_hook("left", -0.35, 24.0)
					_fire_tree_hook("right", 0.35, 24.0)
				_player.demo_boost = dist_nape > 6.5

				var to_dest := dest - _cam.global_position
				var desired_vel := to_dest.normalized() * clampf(to_dest.length() * 1.4, 18.0, 34.0)
				# Avoid clipping the Titan's lower body during flank arc.
				var horiz_d := Vector2(to_player.x, to_player.z).length()
				if horiz_d < 6.5 and _player.global_position.y < 14.0 and behind_dot < 0.25:
					desired_vel += (to_p_horiz * 18.0 + Vector3.UP * 14.0)
				_player.velocity = _player.velocity.lerp(desired_vel, 1.0 - exp(-3.4 * delta))

				aim_point = nape_pos
				look_speed = 4.8

				if dist_nape <= 7.8:
					_player.demo_swing()
					if _titans.register_slice(nape):
						_kills += 1
						print("DEMO_KILL #", _kills, " at t=", snapped(_t, 0.1))
						_watch_pos = _target.global_position
						_watch_until = _t + (2.8 if _kills == 1 else 2.2)
						_player.detach_hook("left")
						_player.detach_hook("right")
						# Vault up & back so the falling Titan fills the frame.
						_player.velocity = (t_back * 0.75 + t_right * 0.35 + Vector3.UP * 0.65).normalized() * 19.0
						_target = null
	else:
		# 5. Cinematic aerial pan finale above the misty forest.
		if _hook_timer <= 0.0:
			_hook_timer = 4.0
			_fire_tree_hook("left", -0.25, 36.0)
			_player.detach_hook("right")
		_player.demo_boost = _t < 29.8
		var pan_vel := Vector3(-sin(_yaw), 0.18, -cos(_yaw)).normalized() * 18.0
		_player.velocity = _player.velocity.lerp(pan_vel, 1.0 - exp(-2.0 * delta))
		var pan_dir := Vector3(-sin(_yaw + 0.35), 0.08, -cos(_yaw + 0.35)).normalized()
		aim_point = _cam.global_position + pan_dir * 30.0
		look_speed = 1.6

	_smooth_look(aim_point, look_speed, delta)


func _smooth_look(target_pos: Vector3, speed: float, delta: float) -> void:
	var diff: Vector3 = target_pos - _cam.global_position
	if diff.length_squared() < 0.01:
		return
	var target_yaw := atan2(-diff.x, -diff.z)
	var horiz := maxf(0.001, Vector2(diff.x, diff.z).length())
	var target_pitch := atan2(diff.y, horiz)
	var w := 1.0 - exp(-speed * delta)
	_yaw = lerp_angle(_yaw, target_yaw, w)
	_pitch = lerpf(_pitch, target_pitch, w)
	var sway_y := sin(_t * 1.85) * 0.012
	var sway_p := cos(_t * 1.32) * 0.008
	_player.demo_set_look(_yaw + sway_y, _pitch + sway_p)


func _fire_tree_hook(side: String, angle_offset: float, target_y: float) -> void:
	var origin: Vector3 = _cam.global_position
	var tree_pos := _pick_high_tree(angle_offset, target_y)
	_player.try_attach_hook(side, origin, (tree_pos - origin).normalized())


func _find_nearest_titan() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for c in _titans.get_children():
		var t := c as Node3D
		if t == null or not t.visible or not t.has_meta("nape_area") or _titans.get_titan_mode(t) == "dying":
			continue
		var d := _player.global_position.distance_to(t.global_position)
		if d < best_d:
			best_d = d
			best = t
	return best


func _pick_high_tree(angle_offset: float, target_y: float) -> Vector3:
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw)).rotated(Vector3.UP, angle_offset).normalized()
	var best_pos := _player.global_position + fwd * 40.0 + Vector3(0.0, target_y, 0.0)
	var best_score := -INF
	for tr in _forest.tree_colliders:
		var tp: Vector2 = tr["pos"]
		var diff := Vector3(tp.x - _player.global_position.x, 0.0, tp.y - _player.global_position.z)
		var d := diff.length()
		if d < 18.0 or d > 76.0:
			continue
		var align := fwd.dot(diff / d)
		var score := align * 45.0 - absf(d - 42.0) * 0.4
		if score > best_score:
			best_score = score
			best_pos = Vector3(tp.x, target_y, tp.y)
	return best_pos
