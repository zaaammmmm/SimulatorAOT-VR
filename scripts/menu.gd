extends Node3D

const MAIN_SCENE := "res://scenes/main.tscn"

var is_vr := false
var _showing_instructions := false
var _trigger_held := false
var _b_held := false
var _stick_ready := true
var _titan_model: Node3D
var _orbit_time := 0.0
var _demo_mode := false

var _title_box: VBoxContainer
var _help_box: VBoxContainer
var _btn_start: Button
var _btn_help: Button
var _btn_back: Button
var _diff_btns: Array[Button] = []

@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand
@onready var sfx: Node = $Sfx


func _ready() -> void:
	_demo_mode = OS.get_cmdline_user_args().has("--demo")
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		is_vr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
	elif DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	sfx.set_in_game(false)
	_spawn_backdrop_titan()
	_build_ui()
	_set_page(false)


func _spawn_backdrop_titan() -> void:
	if not ResourceLoader.exists("res://assets/models/titan.glb"):
		return
	var packed := load("res://assets/models/titan.glb") as PackedScene
	if packed == null:
		return
	_titan_model = packed.instantiate()
	_titan_model.position = Vector3(0.0, 0.0, -34.0)
	_titan_model.scale = Vector3.ONE * 9.5
	add_child(_titan_model)

	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.56, 0.14, 0.12)
	skin.roughness = 0.72
	var muscle := StandardMaterial3D.new()
	muscle.albedo_color = Color(0.36, 0.07, 0.07)
	muscle.roughness = 0.75
	_paint(_titan_model, skin, muscle)

	var anim := _find_anim(_titan_model)
	if anim and anim.has_animation("idle"):
		anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("idle")
		anim.speed_scale = 0.55


func _paint(node: Node, skin: Material, muscle: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var orig := mi.mesh.surface_get_material(i)
				var n := orig.resource_name.to_lower() if orig else ""
				mi.set_surface_override_material(i, muscle if "joint" in n else skin)
	for c in node.get_children():
		_paint(c, skin, muscle)


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim(c)
		if f:
			return f
	return null


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 0)
	card.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_DARK, UiTheme.ACCENT, 18, 34))
	center.add_child(card)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	card.add_child(stack)

	# --- Title Page ---
	_title_box = VBoxContainer.new()
	_title_box.add_theme_constant_override("separation", 12)
	stack.add_child(_title_box)

	if ResourceLoader.exists("res://icon.svg"):
		var crest := TextureRect.new()
		crest.texture = load("res://icon.svg")
		crest.custom_minimum_size = Vector2(76, 76)
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_title_box.add_child(crest)

	_title_box.add_child(UiTheme.make_label("104TH CADET CORPS", 15, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_title_box.add_child(UiTheme.make_label("ODM GEAR VR", 44, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var sub := UiTheme.make_label("Simulasi Manuver Hutan Pohon Raksasa", 17, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_title_box.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	_title_box.add_child(spacer)

	_title_box.add_child(UiTheme.make_label("TINGKAT KESULITAN", 13, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 10)
	_title_box.add_child(diff_row)
	for i in GameConfig.PRESETS.size():
		var b := Button.new()
		b.text = GameConfig.PRESETS[i]["name"]
		UiTheme.style_button(b, false)
		b.custom_minimum_size = Vector2(118, 40)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_set_difficulty.bind(i))
		diff_row.add_child(b)
		_diff_btns.append(b)
	_refresh_diff_buttons()

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 6)
	_title_box.add_child(spacer2)

	_btn_start = Button.new()
	_btn_start.text = "MULAI LATIHAN"
	_btn_start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_btn_start, true)
	_btn_start.pressed.connect(start_game)
	_title_box.add_child(_btn_start)

	_btn_help = Button.new()
	_btn_help.text = "INSTRUKSI"
	_btn_help.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_btn_help, false)
	_btn_help.pressed.connect(_set_page.bind(true))
	_title_box.add_child(_btn_help)

	var btn_quit := Button.new()
	btn_quit.text = "KELUAR"
	btn_quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(btn_quit, false)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	_title_box.add_child(btn_quit)

	if is_vr:
		var hint := UiTheme.make_label("[Trigger] Mulai  |  [Stick] Level  |  [B/Y] Instruksi", 15, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		_title_box.add_child(hint)

	# --- Instructions Page ---
	_help_box = VBoxContainer.new()
	_help_box.add_theme_constant_override("separation", 12)
	stack.add_child(_help_box)

	_help_box.add_child(UiTheme.make_label("INSTRUKSI MISI", 30, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var mission := UiTheme.make_label(
		"Tebas tengkuk merah Titan sebanyak mungkin sebelum waktu habis (75 / 60 / 50 detik sesuai level).\nHook dapat menancap pada batang pohon raksasa maupun tubuh Titan.",
		16, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER
	)
	mission.autowrap_mode = TextServer.AUTOWRAP_WORD
	_help_box.add_child(mission)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 26)
	_help_box.add_child(cols)

	var vr_rows: Array = [
		["Trigger Kiri / Kanan", "Tembak & tahan Hook"],
		["Grip / A / X", "Reel-in + Gas Boost"],
		["Ayun Tangan", "Tebas Tengkuk Titan"],
		["Stick Kanan", "Snap Turn 35 derajat"],
		["Menu (Kiri)", "Jeda / Instruksi"],
		["B / Y", "Restart / Menu"],
	]
	var pc_rows: Array = [
		["Mouse", "Lihat & Bidik"],
		["Klik Kiri / Kanan", "Tembak & tahan Hook"],
		["Space / Shift", "Reel-in + Gas Boost"],
		["E / F (atau cepat)", "Tebas Tengkuk Titan"],
		["WASD", "Jalan / Geser Ringan"],
		["Tab / R / Esc", "Jeda / Restart / Kursor"],
	]
	cols.add_child(_make_control_card("PICO 4 (VR)", vr_rows, UiTheme.CYAN))
	cols.add_child(_make_control_card("DESKTOP (TESTING)", pc_rows, UiTheme.GOLD))

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	_help_box.add_child(btn_row)

	_btn_back = Button.new()
	_btn_back.text = "KEMBALI"
	_btn_back.custom_minimum_size = Vector2(200, 48)
	UiTheme.style_button(_btn_back, false)
	_btn_back.custom_minimum_size = Vector2(200, 48)
	_btn_back.pressed.connect(_set_page.bind(false))
	btn_row.add_child(_btn_back)

	var btn_go := Button.new()
	btn_go.text = "MULAI"
	UiTheme.style_button(btn_go, true)
	btn_go.custom_minimum_size = Vector2(200, 48)
	btn_go.pressed.connect(start_game)
	btn_row.add_child(btn_go)

	if is_vr:
		var vp := SubViewport.new()
		vp.size = Vector2i(1180, 720)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.add_child(root_ctrl)
		add_child(vp)

		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.2, 1.55)
		quad.mesh = qm
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = vp.get_texture()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		mat.render_priority = 120
		quad.material_override = mat
		quad.position = Vector3(0.0, 0.0, -2.2)
		camera.add_child(quad)
	else:
		var layer := CanvasLayer.new()
		layer.add_child(root_ctrl)
		add_child(layer)


func _make_control_card(heading: String, rows: Array, key_color: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_PANEL, Color(key_color.r, key_color.g, key_color.b, 0.45), 12, 16))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)
	vb.add_child(UiTheme.make_label(heading, 15, key_color, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	for pair in rows:
		grid.add_child(UiTheme.make_label(pair[0], 14, key_color))
		grid.add_child(UiTheme.make_label(pair[1], 14, UiTheme.TEXT))
	vb.add_child(grid)
	return pc


func _set_difficulty(idx: int) -> void:
	GameConfig.difficulty = clampi(idx, 0, GameConfig.PRESETS.size() - 1)
	_refresh_diff_buttons()


func _refresh_diff_buttons() -> void:
	for i in _diff_btns.size():
		var active := i == GameConfig.difficulty
		UiTheme.style_button(_diff_btns[i], active)
		_diff_btns[i].custom_minimum_size = Vector2(118, 40)
		_diff_btns[i].add_theme_font_size_override("font_size", 16)


func _set_page(show_help: bool) -> void:
	_showing_instructions = show_help
	_title_box.visible = not show_help
	_help_box.visible = show_help
	if DisplayServer.get_name() != "headless":
		(_btn_back if show_help else _btn_start).grab_focus()


func start_game() -> void:
	sfx.play_start()
	get_tree().change_scene_to_file(MAIN_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if is_vr or DisplayServer.get_name() == "headless":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _showing_instructions:
			_set_page(false)
		elif event.keycode == KEY_1:
			start_game()
		elif event.keycode == KEY_2:
			_set_page(not _showing_instructions)


func _process(delta: float) -> void:
	_orbit_time += delta
	if _demo_mode:
		if _orbit_time >= 4.2 and _orbit_time < 7.8 and not _showing_instructions:
			_set_page(true)
		elif _orbit_time >= 7.8:
			_demo_mode = false
			start_game()
			return
	if not is_vr:
		camera.rotation.y = sin(_orbit_time * 0.22) * 0.14
		camera.rotation.x = 0.08 + sin(_orbit_time * 0.15) * 0.03
	else:
		var trig := (
			left_hand.get_float("trigger") > 0.65
			or right_hand.get_float("trigger") > 0.65
			or left_hand.is_button_pressed("ax_button")
			or right_hand.is_button_pressed("ax_button")
		)
		var b_btn := left_hand.is_button_pressed("by_button") or right_hand.is_button_pressed("by_button")
		if trig and not _trigger_held:
			start_game()
		if b_btn and not _b_held:
			_set_page(not _showing_instructions)
		var sx := right_hand.get_vector2("primary").x
		if absf(sx) > 0.65 and _stick_ready and not _showing_instructions:
			_set_difficulty(GameConfig.difficulty + (1 if sx > 0.0 else -1))
			_stick_ready = false
		elif absf(sx) < 0.35:
			_stick_ready = true
		_trigger_held = trig
		_b_held = b_btn
