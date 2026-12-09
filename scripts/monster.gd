class_name Monster
extends CharacterBody3D
## The teacher that is no longer a teacher: patrolling, listening, hunting.
## The body is a real 3D rig (MonsterModel) driven by a hand-authored walk cycle.

signal caught_player
signal started_chasing

enum St { PATROL, INVESTIGATE, CHASE }

## Deliberately slower than a walk (3.1) and far slower than a sprint (5.4), so
## you can always walk away from it and never have to gamble on stamina.
const PATROL_SPEED := 1.2
const INVESTIGATE_SPEED := 1.9
const CHASE_SPEED := 2.7
const MAX_EFFECTIVE_CHASE_SPEED := Player.SPRINT_SPEED - 0.1
## It only picks you out when you are out in the open and reasonably close.
const VIEW_DISTANCE := 11.0
const VIEW_DISTANCE_LIT := 15.0
const FOV_DEG := 70.0
const CLOSE_SENSE := 4.0
## Crouched you are effectively invisible: it must be almost on top of you AND
## looking straight at you. This is the way to move around the building.
const HIDDEN_VIEW_DISTANCE := 2.8
const HIDDEN_CLOSE := 1.6
const HIDDEN_FOV := 42.0
const CATCH_DISTANCE := 1.9
const GRAVITY := 20.0
const STEP_LENGTH := 1.15
const SCREAM_DURATION := 1.75

var player: Node3D
var agent: NavigationAgent3D
var model: MonsterModel
var growl: AudioStreamPlayer3D
var scream_audio: AudioStreamPlayer3D
var step_audio: AudioStreamPlayer3D

var state: int = St.PATROL
var active := false
var hidden_view_distance: float = HIDDEN_VIEW_DISTANCE
var hidden_close_distance: float = HIDDEN_CLOSE
var hidden_fov_deg: float = HIDDEN_FOV
var patrol_points: PackedVector3Array = []

var _patrol_index := 0
var _wait := 0.0
var _look := 0.0
var _catch_cd := 0.0
var _facing := Vector3(0, 0, 1)
var _los_timer := 0.0
var _sees := false
var _last_known := Vector3.ZERO
var _step_accum := 0.0
var _step_index := 0
var _step_streams: Array[AudioStream] = []
var _screaming := false
var _scream_t := 0.0
var _want := Vector3.ZERO
var _repath := false
var _last_pos := Vector3.ZERO
var _stuck_time := 0.0
var _unstick_cd := 0.0


func _ready() -> void:
	add_to_group("monster")
	collision_layer = 8
	# 1 = walls and furniture, 2 = chore stations and the exit door. Without the
	# second bit the creature walks straight through every prop in the building.
	collision_mask = 1 | 2

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	# Slimmer than the navmesh clearance (0.6), so the body can never wedge into
	# a gap the baked mesh claims it fits through.
	cap.radius = 0.45
	cap.height = 2.6
	cs.shape = cap
	cs.position = Vector3(0, 1.3, 0)
	add_child(cs)

	agent = NavigationAgent3D.new()
	agent.radius = 0.45
	agent.height = 2.0
	agent.path_desired_distance = 0.7
	agent.target_desired_distance = 1.2
	agent.path_max_distance = 6.0
	agent.avoidance_enabled = false
	add_child(agent)

	model = MonsterModel.new()
	model.name = "Model"
	add_child(model)

	for i in 3:
		_step_streams.append(AssetUtil.load_wav(AssetUtil.audio_path("monster_step_%d" % i)))

	growl = AudioStreamPlayer3D.new()
	growl.name = "Growl"
	growl.stream = AssetUtil.load_wav(AssetUtil.audio_path("growl"), true)
	growl.unit_size = 5.0
	growl.max_distance = 34.0
	growl.volume_db = -16.0
	growl.position = Vector3(0, 1.5, 0)
	add_child(growl)

	scream_audio = AudioStreamPlayer3D.new()
	scream_audio.name = "Scream"
	scream_audio.stream = AssetUtil.load_wav(AssetUtil.audio_path("scream"))
	scream_audio.unit_size = 8.0
	scream_audio.max_distance = 60.0
	scream_audio.volume_db = 3.0
	scream_audio.position = Vector3(0, 2.0, 0)
	add_child(scream_audio)

	step_audio = AudioStreamPlayer3D.new()
	step_audio.name = "Steps"
	step_audio.unit_size = 4.0
	step_audio.max_distance = 28.0
	step_audio.volume_db = -4.0
	step_audio.position = Vector3(0, 0.1, 0)
	add_child(step_audio)

	growl.play()


func set_active(value: bool) -> void:
	active = value
	if not value:
		velocity = Vector3.ZERO
	growl.volume_db = -16.0 if value else -60.0
	if value:
		stop_scream()
		state = St.PATROL
		agent.target_position = _nearest_patrol_point()


func stop_scream() -> void:
	_screaming = false
	if model != null:
		model.reset_pose()


## Staged by main during a catch: hurl the body at the camera and scream.
func play_scream_at(spot: Vector3, target: Node3D) -> void:
	active = false
	velocity = Vector3.ZERO
	global_position = spot
	if target != null:
		var d := target.global_position - global_position
		d.y = 0.0
		if d.length() > 0.01:
			rotation.y = atan2(-d.x, -d.z)
			_facing = d.normalized()
	model.reset_pose()
	_screaming = true
	_scream_t = 0.0
	scream_audio.play()


## Where to stage the body so it lunges out of the dark from ground you can
## actually stand on. A grab in a corner would otherwise plant half the creature
## inside the wall, which reads as it phasing through the building.
func stage_spot_for(target: Node3D, distance: float) -> Vector3:
	var cam: Camera3D = target.get("camera") as Camera3D
	var dir := -target.global_transform.basis.z
	if cam != null:
		dir = -cam.global_transform.basis.z
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3(0, 0, -1)
	dir = dir.normalized()

	var here := target.global_position
	# straight ahead if there is floor there, then swing round until there is
	var offsets: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]
	for offset in offsets:
		var d := dir.rotated(Vector3.UP, offset)
		var want := here + d * distance
		var probe := _on_navmesh(want)
		if probe.distance_to(want) > 0.9:
			continue
		var flat := Vector3(probe.x, 0.02, probe.z)
		if flat.distance_to(here) > 1.1:
			return flat
	return here + dir * 1.1


func _nearest_patrol_point() -> Vector3:
	var best := global_position
	var best_d := INF
	for p in patrol_points:
		var d := global_position.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = p
	return best


func teleport_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_last_known = pos
	state = St.PATROL
	_catch_cd = 4.0
	stop_scream()
	agent.target_position = pos


func hear_noise(pos: Vector3, loudness: float) -> void:
	if not active or _screaming:
		return
	if state == St.CHASE:
		return
	if global_position.distance_to(pos) <= loudness:
		_last_known = pos
		state = St.INVESTIGATE
		_wait = 0.0
		_look = 2.5


func is_chasing() -> bool:
	return state == St.CHASE


func _physics_process(delta: float) -> void:
	if not active or player == null:
		velocity = Vector3.ZERO
		return

	_catch_cd = maxf(0.0, _catch_cd - delta)
	_update_senses(delta)

	match state:
		St.PATROL:
			_do_patrol(delta)
		St.INVESTIGATE:
			_do_investigate(delta)
		St.CHASE:
			_do_chase(delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5

	move_and_slide()
	_update_stuck(delta)
	_drive_model(delta)
	_update_growl()
	_check_catch()


func _process(delta: float) -> void:
	if model == null:
		return
	if _screaming:
		_scream_t += delta
		model.set_scream(_scream_t / SCREAM_DURATION)
		return
	if not active:
		model.animate(delta, 0.0, MonsterModel.Mode.IDLE)


func _update_senses(delta: float) -> void:
	_los_timer -= delta
	if _los_timer <= 0.0:
		_los_timer = 0.1
		_sees = _can_see_player()
	if _sees:
		var was := state
		_last_known = player.global_position
		state = St.CHASE
		if was != St.CHASE:
			started_chasing.emit()


func _can_see_player() -> bool:
	if player == null:
		return false
	# Crouching is how you survive this building: the creature looks straight
	# past you unless it is nearly on top of you and facing your way.
	if bool(player.get("hidden_in_furniture")):
		return false
	var hidden := bool(player.get("crouching"))

	var eye := global_position + Vector3(0, 2.3, 0)
	var target := player.global_position + Vector3(0, 0.7 if hidden else 1.2, 0)
	var to := target - eye
	var dist := to.length()

	var max_dist := VIEW_DISTANCE
	if bool(player.get("flashlight_on")):
		max_dist = VIEW_DISTANCE_LIT
	if hidden:
		max_dist = hidden_view_distance
	if dist > max_dist:
		return false

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, target)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	if not space.intersect_ray(q).is_empty():
		return false

	var angle := rad_to_deg(acos(clampf(_facing.dot(to.normalized()), -1.0, 1.0)))
	if hidden:
		return dist < hidden_close_distance and angle <= hidden_fov_deg * 0.5
	if dist < CLOSE_SENSE:
		return true
	return angle <= FOV_DEG * 0.5


func _do_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		return
	if _wait > 0.0:
		_wait -= delta
		_slow_down(delta)
		_look_around(delta)
		return
	if agent.is_navigation_finished():
		_patrol_index = (_patrol_index + 1) % patrol_points.size()
		agent.target_position = patrol_points[_patrol_index]
		_wait = randf_range(0.6, 2.2)
		return
	_steer(patrol_points[_patrol_index], PATROL_SPEED, delta)


func _do_investigate(delta: float) -> void:
	if _look > 0.0:
		# arrived: sweep around before giving up
		if Vector2(global_position.x - _last_known.x, global_position.z - _last_known.z).length() < 2.0:
			_look -= delta
			_slow_down(delta)
			_look_around(delta, 1.6)
			if _look <= 0.0:
				state = St.PATROL
				if patrol_points.size() > 0:
					agent.target_position = patrol_points[_patrol_index]
			return
	_steer(_last_known, INVESTIGATE_SPEED, delta)


func _do_chase(delta: float) -> void:
	_steer(player.global_position, CHASE_SPEED, delta)


func _steer(target_pos: Vector3, speed: float, delta: float) -> void:
	# Never hand the agent a destination inside geometry. The chase target is the
	# player's exact position, which can sit in a doorway frame; the resulting
	# path then ends in a corner the body cannot reach and it grinds there.
	var goal := _on_navmesh(target_pos)
	_want = goal
	if _repath:
		_repath = false
		# nudge it so the agent sees a real change and rebuilds the path
		agent.target_position = goal + Vector3(0.0, 0.0, 0.02)
	elif agent.target_position.distance_to(goal) > 0.45:
		agent.target_position = goal
	if agent.is_navigation_finished():
		_slow_down(delta)
		return
	var next := agent.get_next_path_position()
	var d := next - global_position
	d.y = 0.0
	if d.length() < 0.05:
		d = goal - global_position
		d.y = 0.0
		if d.length() < 0.05:
			return
	d = d.normalized()
	_facing = d
	velocity.x = d.x * speed
	velocity.z = d.z * speed
	var target_yaw := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))


## Clamps a point onto the walkable mesh.
func _on_navmesh(p: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	# map_get_iteration_id is 0 until the map has synchronised once. Querying
	# before that returns the origin, which would yank the body across the map.
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return p
	return NavigationServer3D.map_get_closest_point(map, p)


## Catches the body pressing into a corner without actually travelling, and digs
## it out. This is the fix for the old "monster stuck in a wall" behaviour.
func _update_stuck(delta: float) -> void:
	_unstick_cd = maxf(0.0, _unstick_cd - delta)
	var wanted := Vector2(velocity.x, velocity.z).length()
	if wanted < 0.5:
		_stuck_time = 0.0
		_last_pos = global_position
		return
	var moved := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
	_last_pos = global_position
	if moved < wanted * delta * 0.4:
		_stuck_time += delta
	else:
		_stuck_time = maxf(0.0, _stuck_time - delta * 2.0)
	if _stuck_time >= 0.55 and _unstick_cd <= 0.0:
		_stuck_time = 0.0
		_unstick_cd = 0.9
		_unstick()


func _unstick() -> void:
	var here := _on_navmesh(global_position)
	var flat := Vector3(here.x, global_position.y, here.z)
	if flat.distance_to(global_position) > 0.02:
		global_position = flat
	_repath = true
	# shuffle sideways for a moment so it does not walk straight back in
	var side := Vector3(-_facing.z, 0.0, _facing.x)
	if randf() < 0.5:
		side = -side
	velocity.x = side.x * 2.4
	velocity.z = side.z * 2.4


func _slow_down(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)


func _look_around(delta: float, speed: float = 0.8) -> void:
	rotation.y += delta * speed
	_facing = -global_transform.basis.z
	_facing.y = 0.0
	_facing = _facing.normalized()


func _drive_model(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()

	var mode := MonsterModel.Mode.IDLE
	if speed > 0.25:
		mode = MonsterModel.Mode.CHASE if state == St.CHASE else MonsterModel.Mode.WALK

	# the head keeps tracking you once it knows roughly where you are
	if player != null and state != St.PATROL:
		var to := player.global_position - global_position
		model.set_head_look(wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI))
	else:
		model.set_head_look(0.0)

	model.animate(delta, speed, mode)

	# heavy footsteps you hear coming down the hall
	if speed > 0.3:
		_step_accum += speed * delta
		if _step_accum >= STEP_LENGTH:
			_step_accum = 0.0
			_step_index = (_step_index + 1) % _step_streams.size()
			step_audio.stream = _step_streams[_step_index]
			step_audio.volume_db = lerpf(-12.0, -2.0, clampf(speed / CHASE_SPEED, 0.0, 1.0))
			step_audio.play()


func _update_growl() -> void:
	var target_db := -20.0
	match state:
		St.INVESTIGATE:
			target_db = -12.0
		St.CHASE:
			target_db = -4.0
	growl.volume_db = lerpf(growl.volume_db, target_db, 0.1)


func _check_catch() -> void:
	if _catch_cd > 0.0 or player == null:
		return
	if global_position.distance_to(player.global_position) <= CATCH_DISTANCE:
		_catch_cd = 5.0
		caught_player.emit()
