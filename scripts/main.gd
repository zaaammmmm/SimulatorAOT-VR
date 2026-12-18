extends Node3D

enum State { INTRO, PLAYING, PAUSED, GAME_OVER }

var xr_interface: XRInterface
var is_vr := false
var state: State = State.INTRO
var _kill_flash_timer := 0.0

@onready var player: CharacterBody3D = $Player
@onready var titan_manager: Node3D = $TitanManager
@onready var sfx: Node = $Sfx


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface and xr_interface.is_initialized():
		is_vr = true
		print("OpenXR initialized successfully")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
	else:
		print("OpenXR not initialized; running desktop fallback")

	player.setup(is_vr, sfx)
	titan_manager.set_player(player)
	player.nape_sliced.connect(_on_nape_sliced)
	player.restart_requested.connect(_on_restart_requested)
	player.confirm_pressed.connect(_on_confirm_pressed)
	player.toggle_help_pressed.connect(_on_toggle_help_pressed)
	titan_manager.stats_changed.connect(_on_stats_changed)
	titan_manager.titan_slain.connect(_on_titan_slain)

	_enter_intro()


func _process(delta: float) -> void:
	if _kill_flash_timer > 0.0:
		_kill_flash_timer -= delta
		if _kill_flash_timer <= 0.0:
			player.show_kill_flash(false)


func _enter_intro() -> void:
	state = State.INTRO
	player.set_gameplay_active(false)
	titan_manager.set_active(false)
	sfx.set_in_game(false)
	player.set_hud_text("")
	player.show_kill_flash(false)
	var body := (
		"104th Cadet Corps — Hutan Pohon Raksasa\n"
		+ "Misi: Tebas tengkuk merah Titan dalam 60 detik.\n\n"
		+ _controls_text()
	)
	var prompt := "Tekan [TRIGGER] untuk Mulai" if is_vr else "Tekan [SPASI / KLIK] untuk Mulai"
	player.show_menu("ODM GEAR TRAINING", body, prompt)


func start_game() -> void:
	state = State.PLAYING
	player.hide_menu()
	player.reset_pose()
	player.set_gameplay_active(true)
	titan_manager.restart(true)
	sfx.set_in_game(true)
	sfx.play_start()


func _enter_game_over() -> void:
	state = State.GAME_OVER
	player.set_gameplay_active(false)
	sfx.set_in_game(false)
	sfx.play_end()
	player.set_hud_text("")
	var s: int = titan_manager.score
	var rank := "S" if s >= 10 else ("A" if s >= 7 else ("B" if s >= 4 else "C"))
	var body := (
		"Skor: %d Titan\nRekor Terbaik: %d Titan\nPeringkat: %s"
		% [s, titan_manager.best_score, rank]
	)
	var prompt := "Tekan [TRIGGER / B / Y] untuk Ulang" if is_vr else "Tekan [R / SPASI / KLIK] untuk Ulang"
	player.show_menu("MISI SELESAI", body, prompt)


func _controls_text() -> String:
	if is_vr:
		return (
			"Kontrol PICO 4:\n"
			+ "Trigger Kiri/Kanan: Tembak Hook\n"
			+ "Grip / A / X: Reel + Gas Boost\n"
			+ "Ayun Tangan: Tebas Tengkuk\n"
			+ "Stick Kanan: Putar 35 derajat"
		)
	return (
		"Kontrol Desktop:\n"
		+ "Mouse: Bidik  |  Klik Kiri/Kanan: Hook\n"
		+ "Space / Shift: Reel + Gas Boost\n"
		+ "E / F: Tebas  |  WASD: Gerak\n"
		+ "Tab: Instruksi  |  R: Restart  |  Esc: Kursor"
	)


func _on_confirm_pressed() -> void:
	if state == State.INTRO or state == State.GAME_OVER:
		start_game()
	elif state == State.PAUSED:
		state = State.PLAYING
		player.hide_menu()
		player.set_gameplay_active(true)
		titan_manager.set_active(true)
		sfx.set_in_game(true)


func _on_toggle_help_pressed() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
		player.set_gameplay_active(false)
		titan_manager.set_active(false)
		sfx.set_in_game(false)
		player.show_menu("INSTRUKSI", _controls_text(), "Tekan [TAB / SPASI] untuk Lanjut")
	elif state == State.PAUSED:
		_on_confirm_pressed()


func _on_restart_requested() -> void:
	if state == State.PLAYING or state == State.GAME_OVER or state == State.PAUSED:
		start_game()


func _on_nape_sliced(nape: Area3D) -> void:
	if state == State.PLAYING:
		titan_manager.register_slice(nape)


func _on_titan_slain(_pos: Vector3) -> void:
	sfx.play_titan_death()
	_kill_flash_timer = 1.0
	player.show_kill_flash(true)


func _on_stats_changed(score: int, time_left: float, active: bool) -> void:
	if state == State.PLAYING and not active and time_left <= 0.0:
		_enter_game_over()
		return
	if state != State.PLAYING:
		return
	var gas_pct := int(round(player.gas))
	var compass: String = titan_manager.get_nearest_titan_direction(
		player.camera.global_position, player.camera.global_transform.basis
	)
	player.set_hud_text(
		"SCORE: %d  |  TIME: %ds  |  GAS: %d%%\n%s"
		% [score, int(ceil(time_left)), gas_pct, compass]
	)
