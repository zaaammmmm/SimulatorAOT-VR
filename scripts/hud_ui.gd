extends Node

signal resume_pressed
signal restart_pressed
signal menu_pressed

var _is_vr := false
var _hud_layer: Control
var _overlay: CenterContainer
var _score_label: Label
var _combo_label: Label
var _time_label: Label
var _time_bar: ProgressBar
var _time_fill: StyleBoxFlat
var _compass_label: Label
var _gas_bar: ProgressBar
var _gas_fill: StyleBoxFlat
var _gas_label: Label
var _speed_bar: ProgressBar
var _speed_label: Label
var _hook_l: Panel
var _hook_r: Panel
var _kill_label: Label
var _crosshair: Control
var _crosshair_rects: Array[ColorRect] = []
var _slash_hint: Label
var _fps_label: Label
var _diff_label: Label
var _fps_timer := 0.0
var _ov_title: Label
var _ov_rank: Label
var _ov_body: Label
var _ov_btn_resume: Button
var _ov_hint: Label
var _kill_timer := 0.0


func build(is_vr: bool, camera: Camera3D, round_duration: float = 60.0, diff_name: String = "NORMAL") -> void:
	_is_vr = is_vr
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_hud_layer = Control.new()
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud_layer)

	_build_top_bar()
	_build_corner_badges(root, diff_name)
	_build_bottom_gauges()
	_build_center_widgets()
	_build_overlay(root)
	_time_bar.max_value = round_duration
	_time_bar.value = round_duration

	if is_vr:
		var vp := SubViewport.new()
		vp.size = Vector2i(1280, 720)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.add_child(root)
		add_child(vp)

		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.0, 1.12)
		quad.mesh = qm
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = vp.get_texture()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		mat.render_priority = 122
		quad.material_override = mat
		quad.position = Vector3(0.0, 0.0, -1.65)
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camera.add_child(quad)
	else:
		var layer := CanvasLayer.new()
		layer.add_child(root)
		add_child(layer)


func _build_top_bar() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_top", 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_DARK, Color(0.28, 0.56, 0.38, 0.6), 14, 12))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(pill)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(row)

	var score_box := VBoxContainer.new()
	score_box.add_child(UiTheme.make_label("SKOR", 12, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_score_label = UiTheme.make_label("0", 28, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	score_box.add_child(_score_label)
	row.add_child(score_box)

	var time_box := VBoxContainer.new()
	time_box.add_theme_constant_override("separation", 4)
	var time_head := HBoxContainer.new()
	time_head.alignment = BoxContainer.ALIGNMENT_CENTER
	time_head.add_theme_constant_override("separation", 8)
	time_head.add_child(UiTheme.make_label("WAKTU", 12, UiTheme.MUTED))
	_time_label = UiTheme.make_label("60s", 22, UiTheme.TEXT)
	time_head.add_child(_time_label)
	time_box.add_child(time_head)
	_time_bar = UiTheme.make_bar(UiTheme.ACCENT_BRIGHT, Vector2(210, 10))
	_time_bar.max_value = 60.0
	_time_fill = _time_bar.get_theme_stylebox("fill") as StyleBoxFlat
	time_box.add_child(_time_bar)
	row.add_child(time_box)

	_combo_label = UiTheme.make_label("", 22, UiTheme.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
	_combo_label.custom_minimum_size = Vector2(74, 0)
	row.add_child(_combo_label)

	var comp_pill := PanelContainer.new()
	comp_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	comp_pill.add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.05, 0.08, 0.06, 0.65), Color(0.95, 0.35, 0.25, 0.45), 10, 6))
	_compass_label = UiTheme.make_label("TITAN  --", 15, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	comp_pill.add_child(_compass_label)
	vbox.add_child(comp_pill)


func _build_corner_badges(root: Control, diff_name: String) -> void:
	# Top-left: current difficulty badge.
	var tl := MarginContainer.new()
	tl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl.add_theme_constant_override("margin_top", 20)
	tl.add_theme_constant_override("margin_left", 24)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_DARK, UiTheme.ACCENT, 10, 8))
	dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diff_label = UiTheme.make_label("LEVEL: " + diff_name, 14, UiTheme.GOLD)
	dp.add_child(_diff_label)
	tl.add_child(dp)
	root.add_child(tl)

	# Top-right: live FPS counter (visible during gameplay and overlays).
	var tr := MarginContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.add_theme_constant_override("margin_top", 20)
	tr.add_theme_constant_override("margin_right", 24)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fp := PanelContainer.new()
	fp.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_DARK, Color(0.35, 0.48, 0.4, 0.55), 10, 8))
	fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_label = UiTheme.make_label("FPS: --", 15, UiTheme.ACCENT_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	_fps_label.custom_minimum_size = Vector2(72, 0)
	fp.add_child(_fps_label)
	fp.visible = not OS.has_feature("movie")
	tr.add_child(fp)
	root.add_child(tr)


func _build_bottom_gauges() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_DARK, Color(0.28, 0.52, 0.38, 0.5), 14, 14))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)

	_hook_l = _make_hook_dot("L")
	row.add_child(_hook_l)

	var gas_box := VBoxContainer.new()
	gas_box.add_theme_constant_override("separation", 4)
	var gh := HBoxContainer.new()
	gh.add_child(UiTheme.make_label("GAS ODM", 12, UiTheme.CYAN))
	var gsp := Control.new()
	gsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh.add_child(gsp)
	_gas_label = UiTheme.make_label("100%", 14, UiTheme.TEXT)
	gh.add_child(_gas_label)
	gas_box.add_child(gh)
	_gas_bar = UiTheme.make_bar(UiTheme.CYAN, Vector2(180, 12))
	_gas_fill = _gas_bar.get_theme_stylebox("fill") as StyleBoxFlat
	gas_box.add_child(_gas_bar)
	row.add_child(gas_box)

	var spd_box := VBoxContainer.new()
	spd_box.add_theme_constant_override("separation", 4)
	var sh := HBoxContainer.new()
	sh.add_child(UiTheme.make_label("KECEPATAN", 12, UiTheme.GOLD))
	var ssp := Control.new()
	ssp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(ssp)
	_speed_label = UiTheme.make_label("0 m/s", 14, UiTheme.TEXT)
	sh.add_child(_speed_label)
	spd_box.add_child(sh)
	_speed_bar = UiTheme.make_bar(UiTheme.GOLD, Vector2(140, 12))
	_speed_bar.max_value = 48.0
	spd_box.add_child(_speed_bar)
	row.add_child(spd_box)

	_hook_r = _make_hook_dot("R")
	row.add_child(_hook_r)


func _make_hook_dot(letter: String) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(36, 36)
	p.add_theme_stylebox_override("panel", UiTheme.panel_box(Color(0.1, 0.14, 0.12, 0.8), Color(0.4, 0.48, 0.44, 0.5), 18, 0))
	var l := UiTheme.make_label(letter, 16, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _set_hook_dot(p: Panel, state: String, accent: Color) -> void:
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	var l := p.get_child(0) as Label
	if state == "active":
		sb.bg_color = accent
		sb.border_color = Color.WHITE
		l.add_theme_color_override("font_color", Color(0.04, 0.06, 0.05))
	elif state == "ready":
		sb.bg_color = Color(accent.r, accent.g, accent.b, 0.25)
		sb.border_color = accent
		l.add_theme_color_override("font_color", Color.WHITE)
	else:
		sb.bg_color = Color(0.08, 0.11, 0.1, 0.75)
		sb.border_color = Color(0.35, 0.42, 0.38, 0.4)
		l.add_theme_color_override("font_color", UiTheme.MUTED)


func _build_center_widgets() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(center)

	_crosshair = Control.new()
	_crosshair.custom_minimum_size = Vector2(20, 20)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.visible = not _is_vr
	for rect in [
		Rect2(9, 2, 2, 5),
		Rect2(9, 13, 2, 5),
		Rect2(2, 9, 5, 2),
		Rect2(13, 9, 5, 2),
	]:
		var cr := ColorRect.new()
		cr.position = rect.position
		cr.size = rect.size
		cr.color = Color(1.0, 1.0, 1.0, 0.78)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(cr)
		_crosshair_rects.append(cr)
	center.add_child(_crosshair)

	_slash_hint = UiTheme.make_label("TEBAS [E/F]!" if not _is_vr else "AYUN TEBAS!", 15, UiTheme.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
	_slash_hint.set_anchors_preset(Control.PRESET_CENTER)
	_slash_hint.offset_left = -90
	_slash_hint.offset_right = 90
	_slash_hint.offset_top = 18
	_slash_hint.offset_bottom = 42
	_slash_hint.visible = false
	_hud_layer.add_child(_slash_hint)

	_kill_label = UiTheme.make_label("", 32, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_kill_label.set_anchors_preset(Control.PRESET_CENTER)
	_kill_label.offset_left = -220
	_kill_label.offset_right = 220
	_kill_label.offset_top = -120
	_kill_label.offset_bottom = -65
	_kill_label.visible = false
	_hud_layer.add_child(_kill_label)


func _build_overlay(root: Control) -> void:
	_overlay = CenterContainer.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	root.add_child(_overlay)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	card.add_theme_stylebox_override("panel", UiTheme.panel_box(UiTheme.BG_DARK, UiTheme.GOLD, 18, 30))
	_overlay.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	_ov_title = UiTheme.make_label("PAUSE", 34, UiTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_ov_title)

	_ov_rank = UiTheme.make_label("", 54, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_ov_rank)

	_ov_body = UiTheme.make_label("", 17, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_ov_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_ov_body)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	box.add_child(sp)

	_ov_btn_resume = Button.new()
	_ov_btn_resume.text = "LANJUTKAN"
	_ov_btn_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_ov_btn_resume, true)
	_ov_btn_resume.pressed.connect(func() -> void: resume_pressed.emit())
	box.add_child(_ov_btn_resume)

	var btn_restart := Button.new()
	btn_restart.text = "MAIN LAGI"
	btn_restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(btn_restart, false)
	btn_restart.pressed.connect(func() -> void: restart_pressed.emit())
	box.add_child(btn_restart)

	var btn_menu := Button.new()
	btn_menu.text = "MENU UTAMA"
	btn_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(btn_menu, false)
	btn_menu.pressed.connect(func() -> void: menu_pressed.emit())
	box.add_child(btn_menu)

	_ov_hint = UiTheme.make_label("", 14, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_ov_hint)


func update_stats(score: int, combo: int, time_left: float, gas: float, speed: float, compass: String, hooks: Dictionary, nape_near: bool = false) -> void:
	_score_label.text = str(score)
	_combo_label.text = "x%d!" % combo if combo >= 2 else ""
	_time_label.text = "%ds" % int(ceil(time_left))
	_time_bar.value = time_left
	if time_left <= 7.0:
		_time_fill.bg_color = UiTheme.CORAL
	elif time_left <= 15.0:
		_time_fill.bg_color = UiTheme.GOLD
	else:
		_time_fill.bg_color = UiTheme.ACCENT_BRIGHT

	_compass_label.text = compass
	_gas_bar.value = gas
	_gas_label.text = "%d%%" % int(round(gas))
	_gas_fill.bg_color = UiTheme.CORAL if gas < 25.0 else UiTheme.CYAN

	_speed_bar.value = speed
	_speed_label.text = "%d m/s" % int(round(speed))

	_set_hook_dot(_hook_l, hooks.get("left", "idle"), UiTheme.CYAN)
	_set_hook_dot(_hook_r, hooks.get("right", "idle"), UiTheme.CORAL)

	var ch_color := UiTheme.CORAL if nape_near else Color(1.0, 1.0, 1.0, 0.78)
	for cr in _crosshair_rects:
		cr.color = ch_color
	if _slash_hint:
		_slash_hint.visible = nape_near


func show_kill(combo: int) -> void:
	_kill_label.text = "TITAN SLAIN!  x%d" % combo if combo >= 2 else "TITAN SLAIN!  +1"
	_kill_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_kill_label.visible = true
	_kill_timer = 1.15


func show_pause() -> void:
	_hud_layer.visible = false
	_overlay.visible = true
	_ov_title.text = "JEDA"
	_ov_rank.visible = false
	_ov_btn_resume.visible = true
	_ov_body.text = (
		"PICO 4 (VR): Trigger Hook | Grip/A/X Boost | Ayun Tebas | Stick Putar | Menu Jeda\n"
		+ "Desktop: Klik Hook | Space/Shift Boost | E/F Tebas | WASD Jalan | Tab Jeda"
	)
	_ov_hint.text = "[Trigger] Lanjut  |  [Menu] Lanjut  |  [B/Y] Ulang" if _is_vr else "[Tab] Lanjut  |  [R] Ulang"


func show_game_over(score: int, best: int, max_combo: int, diff_name: String = "NORMAL") -> void:
	_hud_layer.visible = false
	_overlay.visible = true
	_ov_title.text = "MISI SELESAI"
	var rank := "S" if score >= 10 else ("A" if score >= 7 else ("B" if score >= 4 else "C"))
	_ov_rank.text = "RANK " + rank
	_ov_rank.visible = true
	_ov_btn_resume.visible = false
	_ov_body.text = "Level: %s\nSkor: %d Titan\nRekor Terbaik: %d Titan\nMax Combo: x%d" % [diff_name, score, best, max_combo]
	_ov_hint.text = "[Trigger] Main Lagi" if _is_vr else "[R] Main Lagi"


func hide_overlay() -> void:
	_overlay.visible = false
	_hud_layer.visible = true


func _process(delta: float) -> void:
	_fps_timer -= delta
	if _fps_timer <= 0.0 and _fps_label != null:
		_fps_timer = 0.25
		var fps := Engine.get_frames_per_second()
		_fps_label.text = "FPS: %d" % fps
		var col := UiTheme.ACCENT_BRIGHT if fps >= 72 else (UiTheme.GOLD if fps >= 45 else UiTheme.CORAL)
		_fps_label.add_theme_color_override("font_color", col)

	if _kill_timer > 0.0:
		_kill_timer -= delta
		if _kill_timer <= 0.0:
			_kill_label.visible = false
		elif _kill_timer < 0.35:
			_kill_label.modulate.a = _kill_timer / 0.35
