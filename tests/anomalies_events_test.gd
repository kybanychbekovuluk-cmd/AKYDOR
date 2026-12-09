extends Node
## Unusual ambient events: a door shuts itself, a hall silhouette vanishes
## when the camera turns, and stray sounds do not count as a grab cue.
## Run: godot --headless --path . res://tests/anomalies_events_test.tscn

var _pass := 0
var _fail := 0
var _noises := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  | ", label)
	else:
		_fail += 1
		print("  FAIL  | ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _face(body: Node3D, target: Vector3) -> void:
	var d := target - body.global_position
	d.y = 0.0
	if d.length() > 0.01:
		body.rotation.y = atan2(-d.x, -d.z)


func _ready() -> void:
	print("=== anomalies events test ===")
	GameState.reset_run()
	GameState.set_state(GameState.RunState.PLAYING)
	GameState.noise_made.connect(func(_p: Vector3, _l: float) -> void: _noises += 1)

	var root := Node3D.new()
	root.name = "TestRoot"
	add_child(root)

	var level := LevelBuilder.new()
	level.name = "Level"
	root.add_child(level)
	await _frames(8)

	var player := Player.new()
	player.name = "Player"
	root.add_child(player)
	player.global_position = Vector3(21.5, 0.05, 16.5)
	player.active = false
	await _frames(4)

	var events := Anomalies.new()
	events.name = "Anomalies"
	root.add_child(events)
	events.begin(player, level, null)
	await _frames(2)

	_check(level.room_doors.size() > 0, "level exposes push doors for ambient slams")
	_check(Anomalies.SOUNDS.find("growl") < 0, "ambient pool does not include a growl")
	_check(Anomalies.SOUNDS.find("scream") < 0, "ambient pool does not include a scream")

	# ---- door slams itself, then sits closed and pushable again ----------
	var door: PushDoor = level.room_doors[0] as PushDoor
	_check(door != null, "first room door is a PushDoor")
	var slammed := door.slam_shut(0.35, 40.0)
	_check(slammed, "closed door can still stage a slam from ajar")
	await _frames(40)
	_check(absf(door.leaf_angle()) < 0.08, "leaf rests shut after the slam (%.3f rad)" % door.leaf_angle())
	_check(not door.is_swung_open(), "door is not latched open after slamming")
	_check(not door.is_moving(), "slam motion finished")

	var event_slam := events.debug_trigger("door")
	_check(event_slam, "anomaly layer can slam a distant door")
	_check(events.last_event() == "door", "last event is the door slam")

	# ---- silhouette at the far end, gone when the camera turns -----------
	var far: Vector3 = level.doorway_spots()[0]["pos"]
	var best_d := 0.0
	for s in level.doorway_spots():
		var p: Vector3 = s["pos"]
		var d: float = p.distance_to(player.global_position)
		if d > best_d:
			best_d = d
			far = p
	_face(player, far)
	await _frames(3)
	var shown := events.debug_trigger("silhouette")
	_check(shown, "silhouette appears while looking down the hall")
	_check(events.silhouette_active(), "silhouette node is visible")
	# hold the look so the figure registers as seen
	await _frames(8)
	_check(events.silhouette_active(), "staring does not instantly dismiss it")
	player.rotation.y += PI
	await _frames(6)
	_check(not events.silhouette_active(), "turning the camera makes the figure vanish")

	# ---- sounds stay atmosphere: no hunt cue -----------------------------
	var before := _noises
	var sounded := events.debug_trigger("sound")
	_check(sounded, "stray sound still plays")
	await _frames(4)
	_check(_noises == before, "stray sound does not emit GameState.noise (%d -> %d)" % [before, _noises])

	print("=== %d passed, %d failed ===" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
