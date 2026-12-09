extends Node
## Headless integration test for the core loop.
## Run:  godot --headless --path . res://tests/integration_test.tscn

var _pass := 0
var _fail := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  | ", label)
	else:
		_fail += 1
		print("  FAIL  | ", label)


## World-space box round every mesh under `node`.
func _mesh_aabb(node: Node) -> AABB:
	var acc := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = m.global_transform * m.get_aabb()
		if first:
			acc = b
			first = false
		else:
			acc = acc.merge(b)
	return acc


func _ready() -> void:
	print("=== integration test ===")
	GameState.reset_run()

	# ---- data ------------------------------------------------------------
	var ids := {}
	for t in GameState.TASKS:
		ids[str(t["id"])] = true
	_check(GameState.TASKS.size() >= 12, "chore pool has grown (%d chores)" % GameState.TASKS.size())
	_check(GameState.floor_count() >= 3, "several floors exist (%d)" % GameState.floor_count())
	var all_known := true
	for fl in GameState.FLOOR_TASKS:
		for fid in fl:
			if not ids.has(str(fid)):
				all_known = false
	_check(all_known, "each floor only asks for chores that exist")
	_check(GameState.active_tasks().size() >= 6,
		"the first floor asks for %d chores" % GameState.active_tasks().size())

	# the creature must be outrunnable, but only while you still have breath
	_check(Monster.CHASE_SPEED < Player.SPRINT_SPEED,
		"chase speed %.1f is below the sprint %.1f" % [Monster.CHASE_SPEED, Player.SPRINT_SPEED])
	_check(Monster.CHASE_SPEED < Player.WALK_SPEED,
		"chase speed %.1f is under even a walk (%.1f), so you can always leave" % [Monster.CHASE_SPEED, Player.WALK_SPEED])
	_check(Monster.HIDDEN_VIEW_DISTANCE < Monster.VIEW_DISTANCE * 0.5,
		"crouching cuts how far it can see you (%.1f m vs %.1f m)" % [Monster.HIDDEN_VIEW_DISTANCE, Monster.VIEW_DISTANCE])

	var root := Node3D.new()
	root.name = "TestRoot"
	add_child(root)

	var level := LevelBuilder.new()
	root.add_child(level)
	for i in 3:
		await get_tree().physics_frame

	# ---- level / navmesh -------------------------------------------------
	var polys: int = level.nav_region.navigation_mesh.get_polygon_count()
	_check(polys > 50, "navmesh baked with polygons (%d)" % polys)

	for i in 12:
		await get_tree().physics_frame
	var map: RID = level.nav_region.get_navigation_map()

	var p1 := NavigationServer3D.map_get_path(map, Vector3(21.5, 0.1, 3.0), Vector3(21.5, 0.1, 29.5), true)
	_check(p1.size() > 2, "walkable path north corridor -> exit (%d pts)" % p1.size())

	var p2 := NavigationServer3D.map_get_path(map, Vector3(3.5, 0.1, 4.0), Vector3(40.0, 0.1, 10.0), true)
	_check(p2.size() > 2, "walkable path own room -> kitchen (%d pts)" % p2.size())

	var p3 := NavigationServer3D.map_get_path(map, Vector3(3.5, 0.1, 22.0), Vector3(40.0, 0.1, 22.0), true)
	_check(p3.size() > 2, "walkable path common room -> laundry (%d pts)" % p3.size())

	# ---- spawn orientation ------------------------------------------------
	# A wrong yaw here plants the player's nose against a wall the moment the
	# run starts, and the sign is easy to get backwards by algebra. Measure the
	# clear run in front of the spawn instead of trusting a derivation.
	var saved_floor: int = GameState.floor_index
	for fi in GameState.floor_count():
		GameState.floor_index = fi
		var probe := LevelBuilder.new()
		probe.floor_index = fi
		root.add_child(probe)
		for i in 3:
			await get_tree().physics_frame
		# Godot's forward for yaw y is (-sin y, 0, -cos y)
		var yaw: float = probe.player_yaw()
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var from: Vector3 = probe.player_spawn() + Vector3(0, 1.4, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 6.0)
		q.collision_mask = 1
		var hit := probe.get_world_3d().direct_space_state.intersect_ray(q)
		_check(hit.is_empty(),
			"floor %d spawn faces down the room, not into a wall" % (fi + 1))
		root.remove_child(probe)
		probe.queue_free()
		await get_tree().physics_frame
	GameState.floor_index = saved_floor

	# ---- the creature must be big and heavy, not a stick ------------------
	var mdl := MonsterModel.new()
	root.add_child(mdl)
	await get_tree().process_frame
	var box := _mesh_aabb(mdl)
	print("  creature bounds: %.2f tall, %.2f wide" % [box.size.y, box.size.x])
	_check(box.size.y > 2.5, "the creature stands over 2.5 m (%.2f m)" % box.size.y)
	_check(box.size.x > 0.75, "it is broad rather than spindly (%.2f m across)" % box.size.x)

	var lowest_claw := INF
	for ex in mdl.find_children("Elbow*", "Node3D", true, false):
		for part in ex.find_children("*", "MeshInstance3D", true, false):
			lowest_claw = minf(lowest_claw, (part as MeshInstance3D).global_position.y)
	var knee_y: float = mdl._knees[0].global_position.y
	_check(lowest_claw < knee_y,
		"the claws hang at or below the knees (%.2f vs knee %.2f)" % [lowest_claw, knee_y])

	var jaw: Node3D = mdl._jaw
	_check(jaw != null and jaw.get_child_count() > 4,
		"the hinged maw is built (%d parts)" % (jaw.get_child_count() if jaw != null else 0))
	root.remove_child(mdl)
	mdl.queue_free()

	# ---- stations --------------------------------------------------------
	_check(level.stations.size() == GameState.active_tasks().size(),
		"one station per chore this floor (%d)" % level.stations.size())
	_check(level.nav_region.navigation_mesh.agent_radius >= 0.6,
		"navmesh bakes with wide clearance (%.2f m)" % level.nav_region.navigation_mesh.agent_radius)
	_check(level.exit_door != null and level.exit_door.kind == "exit", "exit door built")
	_check(not level.exit_door.can_activate(), "exit locked before chores")

	var bed: Interactable = level.stations["bed"]
	_check(bed != null and bed.collision_layer == 2, "station is on the interactable layer")

	# mimic what main.gd wires up, so completing a station marks the chore done
	for id in level.stations:
		var st: Interactable = level.stations[id]
		st.activated.connect(GameState.complete_task)

	# ---- player interaction ---------------------------------------------
	var player := Player.new()
	root.add_child(player)
	player.global_position = Vector3(3.4, 0.05, 4.2)
	player.rotation.y = 0.0
	player.active = true
	for i in 5:
		await get_tree().physics_frame

	var found := [false]
	for i in 30:
		await get_tree().physics_frame
		if player.interact_target != null:
			found[0] = true
			break
	_check(found[0], "player looking at the bed finds an interactable (target=%s)" % [player.interact_target])

	Input.action_press("interact")
	for i in 300:
		await get_tree().physics_frame
		if GameState.is_task_done("bed"):
			break
	Input.action_release("interact")
	_check(GameState.is_task_done("bed"), "holding [E] completes the chore")
	_check(bed.done, "station marked done after the interaction")

	# ---- monster senses --------------------------------------------------
	var monster := Monster.new()
	root.add_child(monster)
	monster.player = player
	monster.patrol_points = level.patrol_points
	monster.global_position = Vector3(21.5, 0.05, 20.0)
	monster.set_active(true)
	for i in 3:
		await get_tree().physics_frame

	# out-of-range noise must not be heard
	monster.state = Monster.St.PATROL
	monster.hear_noise(Vector3(2.0, 0.0, 2.0), 6.0)
	_check(monster.state == Monster.St.PATROL, "quiet noise far away is ignored")

	# loud noise nearby must be investigated
	monster.hear_noise(Vector3(21.5, 0.0, 24.0), 30.0)
	_check(monster.state == Monster.St.INVESTIGATE, "loud noise nearby starts an investigation")

	# ---- crouching keeps you off its radar ------------------------------
	# Eight metres apart in the open corridor, the creature staring right at you.
	monster.set_active(false)
	player.global_position = Vector3(21.5, 0.05, 16.5)
	player.velocity = Vector3.ZERO
	monster.global_position = Vector3(21.5, 0.05, 8.5)
	monster.rotation.y = PI
	monster._facing = Vector3(0, 0, 1)
	var gap := monster.global_position.distance_to(player.global_position)

	Input.action_release("crouch")
	for i in 4:
		await get_tree().physics_frame
	var seen_standing: bool = monster._can_see_player()

	Input.action_press("crouch")
	for i in 4:
		await get_tree().physics_frame
	var crouched_actually: bool = player.crouching
	var seen_crouched: bool = monster._can_see_player()
	Input.action_release("crouch")

	_check(seen_standing, "standing in the open %.0f m away, it sees you" % gap)
	_check(crouched_actually, "crouch input reaches the player")
	_check(not seen_crouched, "the same spot crouched, it looks straight past you")
	monster.set_active(true)

	# ---- monster chase + catch ------------------------------------------
	var caught := [false]
	monster.caught_player.connect(func() -> void: caught[0] = true)
	player.global_position = Vector3(21.5, 0.05, 22.5)
	monster.global_position = Vector3(21.5, 0.05, 19.0)
	monster.state = Monster.St.CHASE
	var saw_chase := [false]
	for i in 260:
		await get_tree().physics_frame
		if monster.is_chasing():
			saw_chase[0] = true
		if caught[0]:
			break
	_check(saw_chase[0], "monster enters chase state when the player is visible")
	_check(caught[0], "monster reaches and catches the player")

	# ---- anti-stuck ------------------------------------------------------
	var probe := Vector3(21.5, 0.05, 16.5)
	var snapped := monster._on_navmesh(probe)
	var off := Vector2(snapped.x - probe.x, snapped.z - probe.z).length()
	_check(off < 1.0, "monster clamps a target onto the navmesh (%.2f m off)" % off)

	monster._last_pos = monster.global_position
	monster._stuck_time = 2.0
	monster._unstick_cd = 0.0
	monster._repath = false
	monster.velocity = Vector3(4.0, 0.0, 0.0)
	monster._update_stuck(0.016)
	_check(monster._repath, "a wedged monster forces a fresh path")

	# ---- win condition ---------------------------------------------------
	for id in GameState.active_tasks():
		GameState.complete_task(str(id))
	_check(GameState.all_tasks_done(), "every chore on this floor can be completed")
	_check(level.exit_door.can_activate(), "exit unlocks once this floor's chores are done")

	print("=== %d passed, %d failed ===" % [_pass, _fail])
	print("RESULT: ", "OK" if _fail == 0 else "FAILURES")
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)