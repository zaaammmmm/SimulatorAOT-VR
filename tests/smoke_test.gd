extends SceneTree


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		quit(1)


func _init() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Failed to load main.tscn")
	var main := packed.instantiate()
	root.add_child(main)

	await process_frame
	await physics_frame

	var grappleables := get_nodes_in_group("grappleable")
	_check(grappleables.size() == 36, "Expected 36 grappleable trees, got %d" % grappleables.size())

	var titans := main.get_node("TitanManager")
	_check(titans.get_child_count() == 6, "Expected 6 titans, got %d" % titans.get_child_count())
	_check(not titans.is_active, "Expected intro state with timer paused")

	var player := main.get_node("Player")
	_check(not player.is_vr, "Expected desktop fallback in headless mode")
	_check(not player.gameplay_active, "Expected player locked during intro")

	# Start gameplay from intro.
	main.start_game()
	await physics_frame
	_check(titans.is_active and player.gameplay_active, "Expected gameplay active after start_game()")

	var first_tree: Node3D = null
	var best_dist := INF
	for child in grappleables:
		var t := child as Node3D
		var d := t.global_position.length()
		if d < best_dist:
			best_dist = d
			first_tree = t

	var aim_pos := first_tree.global_position + Vector3(0.0, 12.0, 0.0)
	var dir := (aim_pos - Vector3(0.0, 2.0, 0.0)).normalized()
	var attached: bool = player.try_attach_hook("left", Vector3(0.0, 2.0, 0.0), dir)
	_check(attached, "Hook failed to attach to closest tree (dist=%.1f)" % best_dist)

	await physics_frame
	_check(player.velocity.length() > 0.0, "Player velocity did not increase while hooked")
	player.detach_hook("left")

	var compass: String = titans.get_nearest_titan_direction(Vector3.ZERO, Basis.IDENTITY)
	_check(compass.begins_with("TITAN:"), "Invalid compass output: %s" % compass)

	var first_nape: Area3D = titans.get_child(0).get_meta("nape_area")
	_check(titans.register_slice(first_nape), "Expected first slice to score")
	_check(not titans.register_slice(first_nape), "Duplicate slice should be ignored")
	_check(titans.score == 1, "Expected score 1, got %d" % titans.score)

	titans.restart(true)
	_check(titans.score == 0 and titans.is_active, "Restart did not reset score")

	print("SMOKE_TEST_PASSED")
	quit(0)
