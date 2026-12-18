extends Node3D

enum State { PLAYING, PAUSED, GAME_OVER }

const MENU_SCENE := "res://scenes/menu.tscn"

var xr_interface: XRInterface
var is_vr := false
var state: State = State.PLAYING

@onready var player: CharacterBody3D = $Player
@onready var forest: Node3D = $Forest
@onready var titan_manager: Node3D = $TitanManager
@onready var sfx: Node = $Sfx
@onready var hud: Node = $HudUi


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR")
	if xr_interface and xr_interface.is_initialized():
		is_vr = true
		print("OpenXR initialized successfully")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
	else:
		print("OpenXR not initialized; running desktop fallback")

	var cfg := GameConfig.current()
	player.demo_mode = OS.get_cmdline_user_args().has("--demo")
	player.setup(is_vr, sfx)
	titan_manager.set_trees(forest.tree_colliders)
	titan_manager.set_player(player)
	hud.build(is_vr, player.camera, float(cfg["round_duration"]), String(cfg["name"]))

	if player.demo_mode:
		var dir_script := load("res://scripts/demo_director.gd") as Script
		if dir_script != null:
			var director := Node.new()
			director.name = "DemoDirector"
			director.set_script(dir_script)
			add_child(director)
			director.init(player, titan_manager, forest)

	player.nape_sliced.connect(_on_nape_sliced)
	player.restart_requested.connect(restart_game)
	player.confirm_pressed.connect(_on_confirm_pressed)
	player.toggle_help_pressed.connect(_on_toggle_pause)
	titan_manager.titan_slain.connect(_on_titan_slain)
	titan_manager.titan_fell.connect(_on_titan_fell)
	hud.resume_pressed.connect(_resume_game)
	hud.restart_pressed.connect(restart_game)
	hud.menu_pressed.connect(_go_menu)

	restart_game()


func _process(_delta: float) -> void:
	if state != State.PLAYING:
		return
	if not titan_manager.is_active and titan_manager.time_left <= 0.0:
		_enter_game_over()
		return
	var compass: String = titan_manager.get_nearest_titan_direction(
		player.camera.global_position, player.camera.global_transform.basis
	)
	hud.update_stats(
		titan_manager.score,
		titan_manager.combo,
		titan_manager.time_left,
		player.gas,
		player.velocity.length(),
		compass,
		player.get_hook_states(),
		player.is_nape_in_slash_range()
	)


func restart_game() -> void:
	state = State.PLAYING
	hud.hide_overlay()
	player.reset_pose()
	player.set_gameplay_active(true)
	titan_manager.restart(true)
	sfx.set_in_game(true)
	sfx.play_start()


func _resume_game() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	hud.hide_overlay()
	player.set_gameplay_active(true)
	titan_manager.set_active(true)
	sfx.set_in_game(true)


func _on_toggle_pause() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
		player.set_gameplay_active(false)
		titan_manager.set_active(false)
		sfx.set_in_game(false)
		hud.show_pause()
	elif state == State.PAUSED:
		_resume_game()


func _enter_game_over() -> void:
	state = State.GAME_OVER
	player.set_gameplay_active(false)
	sfx.set_in_game(false)
	sfx.play_end()
	hud.show_game_over(titan_manager.score, titan_manager.best_score, titan_manager.max_combo, String(GameConfig.current()["name"]))


func _on_confirm_pressed() -> void:
	if state == State.GAME_OVER:
		restart_game()
	elif state == State.PAUSED:
		_resume_game()


func _go_menu() -> void:
	if not is_vr and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_nape_sliced(nape: Area3D) -> void:
	if state == State.PLAYING:
		titan_manager.register_slice(nape)


func _on_titan_slain(_pos: Vector3, combo: int) -> void:
	sfx.play_titan_death()
	hud.show_kill(combo)


func _on_titan_fell(_pos: Vector3) -> void:
	sfx.play_titan_fall()
