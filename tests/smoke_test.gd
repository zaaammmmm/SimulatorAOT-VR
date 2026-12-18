extends SceneTree


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		quit(1)


func _init() -> void:
	# 1. Verify separate menu scene loads cleanly.
	var menu_packed := load("res://scenes/menu.tscn") as PackedScene
	_check(menu_packed != null, "Failed to load menu.tscn")
	var menu := menu_packed.instantiate()
	root.add_child(menu)
	await process_frame
	menu.queue_free()
	await process_frame

	# 2. Verify main gameplay scene loads cleanly and starts active.
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Failed to load main.tscn")
	var main := packed.instantiate()
	root.add_child(main)

	await process_frame
	await physics_frame

	var grappleables := get_nodes_in_group("grappleable")
	_check(grappleables.size() == 42, "Expected 36 trees + 6 titan bodies, got %d" % grappleables.size())

	var titans := main.get_node("TitanManager")
	_check(titans.get_child_count() == 6, "Expected 6 titans, got %d" % titans.get_child_count())
	_check(titans.is_active, "Expected main scene to start active")

	# Verify Titans spawn spread out across the forest (not clumped together).
	var min_pair := INF
	for i in titans.get_child_count():
		for j in range(i + 1, titans.get_child_count()):
			var a := (titans.get_child(i) as Node3D).position
			var b := (titans.get_child(j) as Node3D).position
			min_pair = minf(min_pair, Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)))
	_check(min_pair >= 20.0, "Titans spawned too close together (min=%.1fm)" % min_pair)

	var player := main.get_node("Player")
	_check(not player.is_vr and player.gameplay_active, "Expected active desktop fallback")

	# 3. Verify Titans actually translate across the ground instead of walking in place.
	var t0 := titans.get_child(0) as Node3D
	var start_pos := t0.position
	for _i in 10:
		await process_frame
	_check(t0.position.distance_to(start_pos) > 0.05 or titans.get_titan_mode(t0) == "idle", "Titan stayed frozen while not idle")

	# Verify Titans do not overlap tree trunks after collision resolution.
	var forest_node := main.get_node("Forest")
	var trees: Array = forest_node.tree_colliders
	_check(trees.size() >= 36, "Expected tree_colliders populated")
	var sample_tree: Dictionary = trees[0]
	var t_test := titans.get_child(0) as Node3D
	t_test.position = Vector3((sample_tree["pos"] as Vector2).x, 0.0, (sample_tree["pos"] as Vector2).y)
	titans._resolve_tree_collisions(t_test, 8.0)
	var pushed_dist := Vector2(t_test.position.x, t_test.position.z).distance_to(sample_tree["pos"] as Vector2)
	_check(pushed_dist >= float(sample_tree["radius"]) + 8.0 * 0.44 - 0.05, "Titan failed to push out of tree trunk")

	# 4. Verify grapple hook attachment & hook status dictionary.
	var forest := main.get_node("Forest")
	var first_tree: Node3D = null
	var best_dist := INF
	for child in forest.get_children():
		if child is StaticBody3D and child.is_in_group("grappleable"):
			var d := (child as Node3D).global_position.length()
			if d < best_dist:
				best_dist = d
				first_tree = child as Node3D
	var aim_pos := first_tree.global_position + Vector3(0.0, 12.0, 0.0)
	var dir := (aim_pos - Vector3(0.0, 2.0, 0.0)).normalized()
	_check(player.try_attach_hook("left", Vector3(0.0, 2.0, 0.0), dir), "Hook failed to attach")
	_check(player.get_hook_states()["left"] == "active", "Expected left hook state active")
	player.detach_hook("left")

	# 5. Verify slice triggers falling death state ("dying") and blocks duplicate kills.
	var first_nape: Area3D = t0.get_meta("nape_area")
	_check(titans.register_slice(first_nape), "Expected first slice to score")
	_check(titans.get_titan_mode(t0) == "dying", "Expected titan to enter dying/falling state")
	_check(not titans.register_slice(first_nape), "Duplicate slice while dying should be ignored")
	_check(titans.score == 1 and titans.combo == 1, "Expected score=1 combo=1")

	titans.restart(true)
	_check(titans.score == 0 and titans.combo == 0 and titans.is_active, "Restart did not reset")

	print("SMOKE_TEST_PASSED")
	quit(0)
