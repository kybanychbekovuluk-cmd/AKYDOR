extends Node
## Drives the REAL main.tscn headlessly to verify the end-to-end run loop:
## chores -> exit unlocks -> win screen, and 3 catches -> lose screen.
## Run:  godot --headless --path . res://tests/main_flow_test.tscn

var _pass := 0
var _fail := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  | ", label)
	else:
		_fail += 1
		print("  FAIL  | ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Find a walkable spot ~1.9 m from `pos`, clear of every other station.
func _stand_near(main: Node, pos: Vector3, skip_id: String = "") -> Vector3:
	var map: RID = main.level.nav_region.get_navigation_map()
	var dirs: Array[Vector3] = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]
	for dir in dirs:
		var cand: Vector3 = pos + dir * 1.9
		cand.y = 0.05
		var snapped := NavigationServer3D.map_get_closest_point(map, cand)
		if snapped.distance_to(cand) >= 0.6:
			continue
		if _clear_of_other_stations(main, cand, skip_id):
			return cand
	return pos + Vector3(0, 0.05, 1.9)


func _clear_of_other_stations(main: Node, cand: Vector3, skip_id: String) -> bool:
	for other_id in main.level.stations:
		if str(other_id) == skip_id:
			continue
		var other: Interactable = main.level.stations[other_id]
		if cand.distance_to(other.global_position) < 1.6:
			return false
	return true


func _face(player: Node3D, target: Vector3) -> void:
	var d := target - player.global_position
	d.y = 0.0
	if d.length() > 0.01:
		player.rotation.y = atan2(-d.x, -d.z)


func _count_nodes(root: Node) -> int:
	var total := 0
	for child in root.get_children():
		total += 1 + _count_nodes(child)
	return total


func _hold_interact(seconds: float) -> void:
	Input.action_press("interact")
	var n := int(seconds * 60.0)
	for i in n:
		await get_tree().physics_frame
	Input.action_release("interact")


func _ready() -> void:
	print("=== main flow test ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)

	_check(GameState.state == GameState.RunState.MENU, "boots into the title screen")

	# start a shift exactly like the Play button does
	main.ui.play_requested.emit()
	await _frames(80)
	_check(GameState.state == GameState.RunState.PLAYING, "play starts the run")
	_check(main.player.active, "player is active after starting")
	_check(main.monster.active, "monster is hunting after starting")

	# nothing must complete on its own while the player stands still
	await _frames(300)
	_check(GameState.tasks_done_count() == 0, "no chore completes without player input (%d done)" % GameState.tasks_done_count())

	# park the monster so the chore phase is deterministic
	main.monster.set_active(false)

	# ---- complete this floor's chores through the real interaction path ---
	for task_id in GameState.active_tasks():
		var id := str(task_id)
		var st: Interactable = main.level.stations[id]
		var stand := _stand_near(main, st.global_position, id)
		main.player.global_position = stand
		main.player.velocity = Vector3.ZERO
		_face(main.player, st.global_position)
		await _frames(4)
		var saw_target: bool = main.player.interact_target == st
		var prompt: String = main.player.interact_prompt
		await _hold_interact(st.hold_time + 0.4)
		_check(GameState.is_task_done(id) and saw_target,
			"chore '%s' completed via [E] (stand=%s prompt='%s')" % [id, stand, prompt])

	_check(GameState.all_tasks_done(), "every chore on floor 1 is done")
	_check(main.ui.task_labels.size() == GameState.active_tasks().size(),
		"HUD lists this floor's %d chores" % GameState.active_tasks().size())

	# ---- the exit carries you up a floor; only the last one ends the run ----
	var floors: int = GameState.floor_count()
	for fl in floors:
		var exit_door: Interactable = main.level.exit_door
		_check(exit_door.can_activate(), "exit unlocks once floor %d is finished" % (fl + 1))
		main.player.global_position = _stand_near(main, exit_door.global_position)
		_face(main.player, exit_door.global_position)
		await _frames(4)
		await _hold_interact(exit_door.hold_time + 0.6)

		var guard := 0
		while main._busy and guard < 900:
			await get_tree().physics_frame
			guard += 1
		await _frames(6)

		if fl < floors - 1:
			_check(GameState.state == GameState.RunState.PLAYING,
				"still playing after finishing floor %d" % (fl + 1))
			_check(GameState.floor_index == fl + 1, "climbed to floor %d" % (fl + 2))
			_check(main.level.floor_index == GameState.floor_index,
				"the level was rebuilt for the new floor")
			_check(main.level.stations.size() == GameState.active_tasks().size(),
				"floor %d built its own %d stations" % [fl + 2, main.level.stations.size()])
			_check(GameState.tasks_done_count() == 0, "the new floor's chore list starts empty")
			_check(not main.level.exit_door.can_activate(), "the new floor's exit is chained again")
			_check(main.monster.global_position.distance_to(main.level.enemy_spawn()) < 2.5,
				"the creature is placed on the new floor")
			# clear the remaining floors without walking the whole building again
			for tid in GameState.active_tasks():
				GameState.complete_task(str(tid))
		else:
			_check(GameState.state == GameState.RunState.WON, "the last exit wins the run")
			_check(main.ui.win_panel.visible, "win screen is shown")

	# ---- three catches must lose ----------------------------------------
	GameState.reset_run()
	main.ui.play_requested.emit()
	await _frames(90)
	_check(GameState.state == GameState.RunState.PLAYING, "second run started fresh")
	_check(GameState.catches == 0, "caught counter reset")

	for attempt in 3:
		# wait until the monster is hunting again and the catch cooldown lapsed
		var guard := 0
		while GameState.state == GameState.RunState.PLAYING and guard < 900:
			await get_tree().physics_frame
			guard += 1
			if main.monster.active:
				# stand the monster on top of the player until it lands a grab
				main.monster.global_position = main.player.global_position + Vector3(0.4, 0, 0.4)
			if GameState.catches > attempt:
				break
		_check(GameState.catches == attempt + 1, "catch %d of 3 registered" % (attempt + 1))
		if attempt == 0:
			# let the lunge land before measuring the shot
			await _frames(40)
			var grab_fov: float = main.player.camera.fov
			_check(main._grab, "the grab locks the camera onto the creature")
			_check(grab_fov < 60.0, "the lens slams in on it (fov %.0f)" % grab_fov)
			_check(main.player.flashlight_scale < 0.5,
				"the flashlight drops so the face is lit, not blown out")
			var to_head: Vector3 = main.monster.model.head_position() - main.player.camera.global_position
			var look: Vector3 = -main.player.camera.global_transform.basis.z
			var aim: float = look.normalized().dot(to_head.normalized())
			_check(aim > 0.9, "the view is aimed at its face (aim %.2f)" % aim)
			# guards the sign bug that used to cancel the lunge with a backwards lean
			_check(to_head.length() < 1.2,
				"the lunge really carries its face onto the camera (%.2f m)" % to_head.length())
			_check(main.monster.model._jaw.rotation.x < -0.7,
				"the maw is gaping during the scream (%.2f rad)" % main.monster.model._jaw.rotation.x)

			var model: MonsterModel = main.monster.model
			_check(model != null, "monster drives a 3D rig")
			_check(model != null and _count_nodes(model) > 40, "rig is built from many parts (%d nodes)" % _count_nodes(model))
			_check(main.monster._screaming, "monster is mid-scream right after the grab")
			var gap: float = main.monster.global_position.distance_to(main.player.global_position)
			_check(gap < 3.0, "monster staged in front of the camera (%.2f m)" % gap)
			var snd: AudioStreamPlayer3D = main.monster.scream_audio
			_check(snd.stream != null, "scream sound file is loaded")
			_check(snd.playing, "monster scream is playing during the grab")
			_check(str(main.ui.catch_label.text).contains("1 / 3"),
				"HUD caught counter updates on a catch ('%s')" % main.ui.catch_label.text)
		if GameState.state != GameState.RunState.PLAYING:
			break
		await _frames(30)

	var lose_guard := 0
	while GameState.state != GameState.RunState.LOST and lose_guard < 600:
		await get_tree().physics_frame
		lose_guard += 1
	_check(GameState.state == GameState.RunState.LOST, "three catches ends in a loss")
	_check(main.ui.lose_panel.visible, "lose screen is shown")

	print("=== %d passed, %d failed ===" % [_pass, _fail])
	print("RESULT: ", "OK" if _fail == 0 else "FAILURES")
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)