extends CharacterBody3D

signal nape_sliced(nape: Area3D)
signal restart_requested
signal confirm_pressed
signal toggle_help_pressed

const GRAVITY := 12.0
const HOOK_RANGE := 85.0
const HOOK_PULL_ACCEL := 22.0
const REEL_ACCEL := 28.0
const GAS_BOOST_ACCEL := 34.0
const MAX_GAS := 100.0
const GAS_DRAIN := 26.0
const GAS_REGEN := 11.0
const MAX_SPEED := 48.0
const AIR_DRAG := 0.22
const GROUND_FRICTION := 6.0
const WALK_SPEED := 6.5
const SLASH_MIN_SPEED := 4.0
const DESKTOP_SLASH_SPEED := 9.0
const SNAP_TURN_DEG := 35.0
const ARENA_LIMIT := 122.0

var is_vr := false
var gameplay_active := false
var demo_mode := false
var demo_boost := false
var demo_move := Vector2.ZERO
var gas := MAX_GAS
var boost_sfx_cooldown := 0.0
var _gas_drain := GAS_DRAIN
var _slash_vr := SLASH_MIN_SPEED
var _slash_desktop := DESKTOP_SLASH_SPEED

var _yaw := 0.0
var _pitch := 0.0
var _snap_ready := true
var _restart_held := false
var _confirm_held := false
var _menu_held := false
var _swing_timer := 0.0
var _step_timer := 0.0
var _bob_phase := 0.0
var _was_on_floor := true

var _hooks := {
	"left": {"active": false, "held": false, "point": Vector3.ZERO, "length": 0.0},
	"right": {"active": false, "held": false, "point": Vector3.ZERO, "length": 0.0},
}
var _prev_blade_pos := {"left": Vector3.ZERO, "right": Vector3.ZERO}
var _blade_speed := {"left": 0.0, "right": 0.0}

@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand
@onready var vignette_mesh: MeshInstance3D = $XROrigin3D/XRCamera3D/Vignette

var _cables := {}
var _dots := {}
var _blades := {}
var _blade_areas := {}
var _sfx: Node
var _gas_particles: CPUParticles3D


func setup(vr_enabled: bool, sfx: Node) -> void:
	is_vr = vr_enabled
	_sfx = sfx
	var cfg := GameConfig.current()
	_gas_drain = float(cfg["gas_drain"])
	_slash_vr = float(cfg["slash_vr"])
	_slash_desktop = float(cfg["slash_desktop"])
	if not is_vr and not demo_mode and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	reset_pose()


func reset_pose() -> void:
	global_position = Vector3(0.0, 0.0 if is_vr else 0.5, 0.0)
	velocity = Vector3.ZERO
	gas = MAX_GAS
	_yaw = 0.0
	_pitch = 0.0
	xr_origin.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	detach_hook("left")
	detach_hook("right")


func set_gameplay_active(active: bool) -> void:
	gameplay_active = active
	if not is_vr and not demo_mode and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE
	if active:
		_hooks["left"]["held"] = true
		_hooks["right"]["held"] = true
	else:
		velocity = Vector3.ZERO
		detach_hook("left")
		detach_hook("right")
		if _gas_particles:
			_gas_particles.emitting = false


func get_hook_states() -> Dictionary:
	var out := {}
	for side in ["left", "right"]:
		var h: Dictionary = _hooks[side]
		if h["active"]:
			out[side] = "active"
		elif _dots.has(side) and (_dots[side] as Node3D).visible:
			out[side] = "ready"
		else:
			out[side] = "idle"
	return out


func _ready() -> void:
	_build_hand_gear("left", left_hand, Color(0.25, 0.72, 1.0))
	_build_hand_gear("right", right_hand, Color(1.0, 0.42, 0.32))
	_build_gas_particles()


func _build_gas_particles() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.97, 1.0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var puff := SphereMesh.new()
	puff.radius = 0.22
	puff.height = 0.44
	puff.radial_segments = 6
	puff.rings = 4
	puff.material = mat
	var p := CPUParticles3D.new()
	p.name = "GasSteam"
	p.emitting = false
	p.amount = 24
	p.lifetime = 0.45
	p.mesh = puff
	p.direction = Vector3(0.0, 0.0, 1.0)
	p.spread = 28.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0.0, 1.5, 0.0)
	p.position = Vector3(0.0, 0.95, 0.28)
	xr_origin.add_child(p)
	_gas_particles = p


func _build_hand_gear(side: String, hand: Node3D, dot_color: Color) -> void:
	var blade_root := Node3D.new()
	blade_root.name = "BladeRoot"
	hand.add_child(blade_root)

	var hilt_mat := StandardMaterial3D.new()
	hilt_mat.albedo_color = Color(0.14, 0.16, 0.18)
	hilt_mat.metallic = 0.6
	hilt_mat.roughness = 0.42
	_add_gear_box(blade_root, Vector3(0.042, 0.046, 0.19), Vector3.ZERO, hilt_mat)
	# Crossguard collar and trigger frame.
	_add_gear_box(blade_root, Vector3(0.075, 0.09, 0.03), Vector3(0.0, 0.0, -0.1), hilt_mat)
	_add_gear_box(blade_root, Vector3(0.018, 0.055, 0.14), Vector3(0.0, -0.045, -0.01), hilt_mat)
	_add_gear_box(blade_root, Vector3(0.022, 0.018, 0.08), Vector3(0.028, 0.02, -0.06), hilt_mat)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.88, 0.91, 0.95)
	steel_mat.metallic = 0.88
	steel_mat.roughness = 0.18
	_add_gear_box(blade_root, Vector3(0.012, 0.062, 1.04), Vector3(0.0, 0.0, -0.63), steel_mat)
	# Iconic snap-off segment lines along the blade.
	var seam_mat := StandardMaterial3D.new()
	seam_mat.albedo_color = Color(0.28, 0.3, 0.34)
	for seg_i in 4:
		var z := -0.32 - float(seg_i) * 0.21
		_add_gear_box(blade_root, Vector3(0.016, 0.064, 0.008), Vector3(0.0, 0.0, z), seam_mat)

	var area := Area3D.new()
	area.name = "BladeArea"
	area.monitoring = true
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 0.45, 1.55)
	shape.shape = box
	shape.position = Vector3(0.0, 0.0, -0.78)
	area.add_child(shape)
	blade_root.add_child(area)
	area.area_entered.connect(_on_blade_area_entered.bind(side))
	_blades[side] = blade_root
	_blade_areas[side] = area

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.88, 0.9, 0.94)
	cable_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cable := MeshInstance3D.new()
	var cable_mesh := BoxMesh.new()
	cable_mesh.size = Vector3(0.018, 0.018, 1.0)
	cable_mesh.material = cable_mat
	cable.mesh = cable_mesh
	cable.top_level = true
	cable.visible = false
	add_child(cable)
	_cables[side] = cable

	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = dot_color
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.no_depth_test = true
	var dot := MeshInstance3D.new()
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.22
	dot_mesh.height = 0.44
	dot_mesh.radial_segments = 8
	dot_mesh.rings = 4
	dot_mesh.material = dot_mat
	dot.mesh = dot_mesh
	dot.top_level = true
	dot.visible = false
	add_child(dot)
	_dots[side] = dot


func demo_set_look(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = clampf(pitch, deg_to_rad(-78.0), deg_to_rad(78.0))
	xr_origin.rotation.y = _yaw
	camera.rotation.x = _pitch


func demo_swing() -> void:
	_swing_timer = 0.28
	if _sfx:
		_sfx.play_slash()


func _unhandled_input(event: InputEvent) -> void:
	if is_vr or demo_mode or DisplayServer.get_name() == "headless":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		elif event.keycode == KEY_TAB:
			toggle_help_pressed.emit()
		elif event.keycode == KEY_R:
			restart_requested.emit()
		elif (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER) and not gameplay_active:
			confirm_pressed.emit()
		elif (event.keycode == KEY_E or event.keycode == KEY_F) and gameplay_active:
			_swing_timer = 0.28
			if _sfx:
				_sfx.play_slash()
	elif event is InputEventMouseButton and event.pressed:
		if gameplay_active and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0024
		_pitch = clampf(_pitch - event.relative.y * 0.0024, deg_to_rad(-80.0), deg_to_rad(80.0))
		xr_origin.rotation.y = _yaw
		camera.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	if not is_vr:
		_update_desktop_hands(delta)
	else:
		_update_snap_turn()
		var vr_confirm := (
			left_hand.get_float("trigger") > 0.65
			or right_hand.get_float("trigger") > 0.65
			or left_hand.is_button_pressed("ax_button")
			or right_hand.is_button_pressed("ax_button")
		)
		if vr_confirm and not _confirm_held and not gameplay_active:
			confirm_pressed.emit()
		_confirm_held = vr_confirm

		var vr_menu := left_hand.is_button_pressed("menu_button") or right_hand.is_button_pressed("menu_button")
		if vr_menu and not _menu_held:
			toggle_help_pressed.emit()
		_menu_held = vr_menu

	_update_blade_speeds(delta)
	if gameplay_active:
		_read_inputs_and_hooks()
		_apply_movement(delta)
		_check_active_slashes()
		if _sfx:
			_sfx.set_wind_speed(velocity.length())
	_update_visuals()

	if boost_sfx_cooldown > 0.0:
		boost_sfx_cooldown -= delta


func _update_desktop_hands(delta: float) -> void:
	var cam_xf := camera.global_transform
	var center_hit := _raycast_grapple(cam_xf.origin, -cam_xf.basis.z)
	var aim_point: Vector3 = cam_xf.origin - cam_xf.basis.z * HOOK_RANGE
	if center_hit != Vector3.INF and cam_xf.origin.distance_to(center_hit) >= 6.0:
		aim_point = center_hit

	var swing_offset := 0.0
	if _swing_timer > 0.0:
		_swing_timer -= delta
		swing_offset = sin((_swing_timer / 0.28) * PI) * 0.9

	var l_pos := cam_xf * Vector3(-0.34, -0.24, -0.52 - swing_offset * 0.35)
	var r_pos := cam_xf * Vector3(0.34, -0.24, -0.52 - swing_offset * 0.35)
	left_hand.global_position = l_pos
	right_hand.global_position = r_pos
	_safe_look_at(left_hand, aim_point)
	_safe_look_at(right_hand, aim_point)
	if swing_offset > 0.0:
		left_hand.rotate_y(-swing_offset)
		right_hand.rotate_y(swing_offset)


func _update_snap_turn() -> void:
	var stick_x := right_hand.get_vector2("primary").x
	if absf(stick_x) > 0.65 and _snap_ready:
		xr_origin.rotate_y(deg_to_rad(-SNAP_TURN_DEG * signf(stick_x)))
		_snap_ready = false
	elif absf(stick_x) < 0.35:
		_snap_ready = true


func _update_blade_speeds(delta: float) -> void:
	for side in ["left", "right"]:
		var blade: Node3D = _blades[side]
		var tip := blade.global_transform * Vector3(0.0, 0.0, -0.75)
		if _prev_blade_pos[side] != Vector3.ZERO and delta > 0.0:
			_blade_speed[side] = tip.distance_to(_prev_blade_pos[side]) / delta
		_prev_blade_pos[side] = tip


func _read_inputs_and_hooks() -> void:
	var left_trig := false
	var right_trig := false
	var restart_btn := false

	if is_vr:
		left_trig = left_hand.get_float("trigger") > 0.55 or left_hand.is_button_pressed("trigger_click")
		right_trig = right_hand.get_float("trigger") > 0.55 or right_hand.is_button_pressed("trigger_click")
		restart_btn = left_hand.is_button_pressed("by_button") or right_hand.is_button_pressed("by_button")
	elif not demo_mode and DisplayServer.get_name() != "headless":
		left_trig = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		right_trig = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if restart_btn and not _restart_held:
		restart_requested.emit()
	_restart_held = restart_btn

	if not demo_mode:
		_process_hook_input("left", left_hand, left_trig)
		_process_hook_input("right", right_hand, right_trig)


func _process_hook_input(side: String, hand: XRController3D, pressed: bool) -> void:
	var h: Dictionary = _hooks[side]
	if pressed and not h["held"]:
		try_attach_hook(side, hand.global_position, -hand.global_transform.basis.z)
	elif not pressed and h["active"]:
		detach_hook(side)
	h["held"] = pressed


func try_attach_hook(side: String, origin: Vector3, direction: Vector3) -> bool:
	var hit := _raycast_grapple(origin, direction)
	if hit == Vector3.INF:
		return false
	var h: Dictionary = _hooks[side]
	h["active"] = true
	h["point"] = hit
	h["length"] = global_position.distance_to(hit)
	if _sfx:
		_sfx.play_hook()
	_pulse_haptic(side, 0.45, 0.08)
	return true


func detach_hook(side: String) -> void:
	var h: Dictionary = _hooks[side]
	h["active"] = false


func _raycast_grapple(origin: Vector3, direction: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * HOOK_RANGE)
	query.exclude = [get_rid()]
	var result := space.intersect_ray(query)
	if result.is_empty():
		return Vector3.INF
	var collider: Object = result["collider"]
	if collider is Node and collider.is_in_group("grappleable"):
		return result["position"]
	return Vector3.INF


func _is_boosting() -> bool:
	if is_vr:
		return (
			left_hand.get_float("grip") > 0.55
			or right_hand.get_float("grip") > 0.55
			or left_hand.is_button_pressed("grip_click")
			or right_hand.is_button_pressed("grip_click")
			or left_hand.is_button_pressed("ax_button")
			or right_hand.is_button_pressed("ax_button")
		)
	if demo_mode:
		return demo_boost
	if DisplayServer.get_name() == "headless":
		return false
	return Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)


func _apply_movement(delta: float) -> void:
	var boosting := _is_boosting()
	var active_points: Array[Vector3] = []

	for side in ["left", "right"]:
		var h: Dictionary = _hooks[side]
		if not h["active"]:
			continue
		var anchor: Vector3 = h["point"]
		active_points.append(anchor)
		var to_anchor := anchor - (global_position + Vector3.UP * 1.1)
		var dist := to_anchor.length()
		if dist > 0.5:
			var dir := to_anchor / dist
			var pull := HOOK_PULL_ACCEL + (REEL_ACCEL if boosting else 0.0)
			velocity += dir * pull * delta
			if dist > h["length"]:
				var outward := velocity.dot(-dir)
				if outward > 0.0:
					velocity += dir * outward * 0.92
			h["length"] = minf(h["length"], dist)
			if boosting:
				h["length"] = maxf(2.0, h["length"] - 22.0 * delta)

	if _gas_particles:
		_gas_particles.emitting = boosting and gas > 0.0

	if boosting and gas > 0.0:
		var boost_dir := -camera.global_transform.basis.z
		if active_points.size() == 2:
			var mid := (active_points[0] + active_points[1]) * 0.5
			boost_dir = (boost_dir * 0.45 + (mid - global_position).normalized() * 0.55).normalized()
		elif active_points.size() == 1:
			boost_dir = (boost_dir * 0.6 + (active_points[0] - global_position).normalized() * 0.4).normalized()
		velocity += boost_dir * GAS_BOOST_ACCEL * delta
		gas = maxf(0.0, gas - _gas_drain * delta)
		if boost_sfx_cooldown <= 0.0:
			boost_sfx_cooldown = 0.22
			if _sfx:
				_sfx.play_boost()
			_pulse_haptic("left", 0.2, 0.06)
			_pulse_haptic("right", 0.2, 0.06)
	else:
		gas = minf(MAX_GAS, gas + GAS_REGEN * delta)

	# Light WASD movement for desktop positioning or ground walk.
	if not is_vr and DisplayServer.get_name() != "headless":
		var move := demo_move if demo_mode else Vector2.ZERO
		if not demo_mode:
			if Input.is_key_pressed(KEY_W):
				move.y += 1.0
			if Input.is_key_pressed(KEY_S):
				move.y -= 1.0
			if Input.is_key_pressed(KEY_D):
				move.x += 1.0
			if Input.is_key_pressed(KEY_A):
				move.x -= 1.0
		if move.length_squared() > 0.0:
			move = move.normalized()
			var fwd := -xr_origin.global_transform.basis.z
			fwd.y = 0.0
			var right := xr_origin.global_transform.basis.x
			right.y = 0.0
			var wish := (fwd.normalized() * move.y + right.normalized() * move.x)
			var accel := 24.0 if is_on_floor() else 6.0
			velocity += wish * accel * delta

	velocity.y -= GRAVITY * delta

	if is_on_floor() and active_points.is_empty():
		var horiz := Vector2(velocity.x, velocity.z)
		horiz = horiz.move_toward(Vector2.ZERO, GROUND_FRICTION * delta * (1.0 + horiz.length() * 0.25))
		velocity.x = horiz.x
		velocity.z = horiz.y
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity *= maxf(0.0, 1.0 - AIR_DRAG * delta)

	if velocity.length() > MAX_SPEED:
		velocity = velocity.normalized() * MAX_SPEED

	var pre_vel_y := velocity.y
	move_and_slide()
	var on_floor := is_on_floor()

	# Landing thud & grounded walking footsteps (+ subtle desktop-only head-bob).
	if on_floor and not _was_on_floor and pre_vel_y < -4.5:
		if _sfx:
			_sfx.play_land()
	if on_floor:
		var ground_speed := Vector2(velocity.x, velocity.z).length()
		if ground_speed > 1.2:
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = clampf(0.54 - ground_speed * 0.02, 0.28, 0.48)
				if _sfx:
					_sfx.play_footstep()
			if not is_vr:
				_bob_phase += delta * (7.5 + ground_speed * 0.45)
				camera.position.y = lerpf(camera.position.y, 1.65 + sin(_bob_phase) * 0.04, 10.0 * delta)
		elif not is_vr:
			camera.position.y = lerpf(camera.position.y, 1.65, 10.0 * delta)
	else:
		_step_timer = 0.1
		if not is_vr:
			camera.position.y = lerpf(camera.position.y, 1.65, 6.0 * delta)
	_was_on_floor = on_floor

	# Soft arena boundary.
	var horiz_pos := Vector2(global_position.x, global_position.z)
	if horiz_pos.length() > ARENA_LIMIT:
		var inward := -Vector3(horiz_pos.x, 0.0, horiz_pos.y).normalized()
		velocity += inward * 25.0 * delta
		global_position.x = clampf(global_position.x, -ARENA_LIMIT - 4.0, ARENA_LIMIT + 4.0)
		global_position.z = clampf(global_position.z, -ARENA_LIMIT - 4.0, ARENA_LIMIT + 4.0)
	if global_position.y < -10.0:
		reset_pose()


func _update_visuals() -> void:
	for side in ["left", "right"]:
		var hand := left_hand if side == "left" else right_hand
		var h: Dictionary = _hooks[side]
		var cable: MeshInstance3D = _cables[side]
		var dot: MeshInstance3D = _dots[side]

		if h["active"]:
			var start := hand.global_position
			var end: Vector3 = h["point"]
			var dist := start.distance_to(end)
			cable.visible = dist > 0.05
			if cable.visible:
				cable.global_position = (start + end) * 0.5
				_safe_look_at(cable, end)
				cable.scale = Vector3(1.0, 1.0, dist)
			dot.visible = false
		else:
			cable.visible = false
			var hit := _raycast_grapple(hand.global_position, -hand.global_transform.basis.z)
			dot.visible = hit != Vector3.INF
			if dot.visible:
				dot.global_position = hit
				var dot_scale := clampf(camera.global_position.distance_to(hit) * 0.018, 0.6, 2.6)
				dot.scale = Vector3.ONE * dot_scale

	if vignette_mesh and vignette_mesh.material_override is ShaderMaterial:
		var speed_ratio := clampf((velocity.length() - 10.0) / 30.0, 0.0, 1.0)
		var mat: ShaderMaterial = vignette_mesh.material_override
		mat.set_shader_parameter("intensity", speed_ratio * 0.62)


func _check_active_slashes() -> void:
	# Check current overlapping areas so pressing E/F while already inside a nape still scores.
	for side in ["left", "right"]:
		var area: Area3D = _blade_areas.get(side)
		if area == null:
			continue
		for other in area.get_overlapping_areas():
			_on_blade_area_entered(other, side)
	# Desktop swing assist: crisp reach against nearby napes during an active E/F swing.
	if not is_vr and _swing_timer > 0.0:
		var origin := camera.global_position
		var fwd := -camera.global_transform.basis.z
		for n in get_tree().get_nodes_in_group("titan_nape"):
			var nape := n as Area3D
			if nape == null or not nape.monitorable:
				continue
			var diff := nape.global_position - origin
			var d := diff.length()
			if d <= 5.2 and (d < 1.8 or fwd.dot(diff / d) > 0.35):
				if _sfx:
					_sfx.play_slash()
				nape_sliced.emit(nape)


func is_nape_in_slash_range() -> bool:
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	for n in get_tree().get_nodes_in_group("titan_nape"):
		var nape := n as Area3D
		if nape == null or not nape.monitorable:
			continue
		var diff := nape.global_position - origin
		var d := diff.length()
		if d <= 11.0 and (d < 2.2 or fwd.dot(diff / d) > 0.55):
			return true
	return false


func _on_blade_area_entered(area: Area3D, side: String) -> void:
	if not area.is_in_group("titan_nape"):
		return
	var fast_enough: bool = float(_blade_speed[side]) >= _slash_vr
	if not is_vr and (_swing_timer > 0.0 or velocity.length() >= _slash_desktop):
		fast_enough = true
	if fast_enough:
		if _sfx:
			_sfx.play_slash()
		_pulse_haptic(side, 0.85, 0.16)
		nape_sliced.emit(area)


func _pulse_haptic(side: String, amplitude: float, duration: float) -> void:
	if not is_vr:
		return
	var hand := left_hand if side == "left" else right_hand
	hand.trigger_haptic_pulse("haptic", 120.0, amplitude, duration, 0.0)


func _add_gear_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _safe_look_at(node: Node3D, target: Vector3) -> void:
	var dir := target - node.global_position
	if dir.length_squared() < 0.0001:
		return
	var up := Vector3.UP if absf(dir.normalized().dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	node.look_at(target, up)
