class_name Anomalies
extends Node3D
## Ambient wrongness that lives beside the run: a door shuts on its own, a
## figure stands at the far end of a hall and is gone the moment you look away,
## lights gutter, and sounds drift out of empty rooms.
##
## None of this is a jumpscare. Stray audio never flashes the grab overlay,
## never screams, and never tells the creature where you are.

const MIN_GAP := 11.0
const MAX_GAP := 24.0
## Quiet building noises. Growls and monster steps stay off this list on
## purpose: a drip should not feel like the start of a grab.
const SOUNDS: Array[String] = ["static", "footstep_0", "footstep_1"]
const SILHOUETTE_SECONDS := 8.0
const DOORWAY_SECONDS := 1.7

var player: Player
var level: LevelBuilder
var monster: FloorMonster

## Seconds until the next event, and how long the current one waits.
var _t := 0.0
var _gap := 12.0
## The standing shape, when one is out in a hall or a doorway.
var _shape: Node3D = null
var _shape_t := 0.0
var _shape_seen := false
var _look_away := true
var _sfx: Array[AudioStreamPlayer3D] = []
var _sfx_next := 0
var _creak: AudioStreamPlayer3D
var _last := ""


func _ready() -> void:
	_build_sfx()


## Called on run start and again on every new floor, so the events always
## point at the level that is actually loaded.
func begin(p: Player, l: LevelBuilder, m: FloorMonster) -> void:
	player = p
	level = l
	monster = m
	_t = 0.0
	_gap = randf_range(MIN_GAP, MAX_GAP)
	_hide_shape()
	_last = ""


func last_event() -> String:
	return _last


func silhouette_active() -> bool:
	return _shape != null and is_instance_valid(_shape) and _shape.visible


## Test hook: fire one named beat immediately, ignoring the timer.
func debug_trigger(kind: String) -> bool:
	match kind:
		"silhouette":
			return _corridor_silhouette()
		"door":
			return _slam_door()
		"sound":
			return _stray_sound()
		"light":
			_gutter_lights()
			_last = "light"
			return true
		"whisper":
			_close_whisper()
			_last = "whisper"
			return true
		_:
			return false


func _process(delta: float) -> void:
	if GameState.state != GameState.RunState.PLAYING:
		return
	if player == null or not is_instance_valid(player) or level == null:
		return

	_update_shape(delta)

	_t += delta
	if _t < _gap:
		return
	_t = 0.0
	_gap = randf_range(MIN_GAP, MAX_GAP)
	if monster != null and is_instance_valid(monster) and monster.is_chasing():
		return
	_pick_event()


# ---------------------------------------------------------------- events

func _pick_event() -> void:
	# Weighted so most beats are atmosphere, not a face in yours.
	var roll := randi_range(0, 99)
	var served := false
	if roll < 30:
		served = _stray_sound()
	elif roll < 50:
		_gutter_lights()
		served = true
		_last = "light"
	elif roll < 70:
		served = _corridor_silhouette()
	elif roll < 88:
		served = _slam_door()
	elif roll < 96:
		served = _doorway_shape()
	else:
		_close_whisper()
		served = true
		_last = "whisper"
	if not served:
		_stray_sound()


## A dead tube or two somewhere in the building, never the whole floor.
func _gutter_lights() -> void:
	var spots := level.doorway_spots()
	var center := player.global_position
	if not spots.is_empty():
		center = spots[randi() % spots.size()]["pos"]
	if not level.disturb_lights(center, 7.5, randf_range(1.8, 3.4)):
		level.disturb_lights(player.global_position, 5.0, 1.6)


## A noise from somewhere down the corridor, away from the player.
## Deliberately does not emit GameState.noise: the creature must not treat
## building sounds as a hunt cue, and the UI must not flash a scare.
func _stray_sound() -> bool:
	_last = "sound"
	var origin := _far_doorway()
	if _sfx.is_empty():
		return false
	var p := _sfx[_sfx_next % _sfx.size()]
	_sfx_next += 1
	if p.stream == null:
		return false
	p.global_position = origin
	p.volume_db = randf_range(-22.0, -14.0)
	p.pitch_scale = randf_range(0.82, 1.08)
	p.play()
	return true


## Somebody is standing at the far end of the hall you are looking down.
## The moment the camera turns off them, they are not there.
func _corridor_silhouette() -> bool:
	if _shape != null:
		return false
	var pos := _far_doorway()
	if pos.distance_to(player.global_position) < 10.0:
		return false
	if not _looking_at(pos, 0.55):
		return false
	_spawn_figure(pos)
	_shape_t = SILHOUETTE_SECONDS
	_shape_seen = false
	_look_away = true
	_last = "silhouette"
	return true


## For a beat there is somebody standing in an opening. Then there is not.
func _doorway_shape() -> bool:
	if _shape != null:
		return false
	var spots := level.doorway_spots()
	if spots.is_empty():
		return false
	var spot: Dictionary = spots[randi() % spots.size()]
	var pos: Vector3 = spot["pos"]
	if pos.distance_to(player.global_position) < 5.0:
		return false
	_spawn_figure(pos)
	_shape_t = DOORWAY_SECONDS
	_shape_seen = false
	_look_away = false
	_last = "doorway"
	return true


## A leaf somewhere behind you pulls itself shut. Slow, with a creak.
func _slam_door() -> bool:
	_last = "door"
	if level.room_doors.is_empty():
		return false
	var pick: PushDoor = null
	var best_score := -1.0
	var cam_fwd := _camera_forward()
	for d in level.room_doors:
		var door := d as PushDoor
		if door == null or not is_instance_valid(door):
			continue
		if door.is_moving() or door.occupant_count() > 0:
			continue
		var dist: float = door.global_position.distance_to(player.global_position)
		if dist < 3.2:
			continue
		var to_door := (door.global_position - player.global_position)
		to_door.y = 0.0
		if to_door.length() < 0.2:
			continue
		var toward := cam_fwd.dot(to_door.normalized())
		# Prefer a door you already passed, so the slam is behind you.
		var score := dist
		if toward < 0.15:
			score += 12.0
		if door.is_swung_open():
			score += 8.0
		if score > best_score:
			best_score = score
			pick = door
	if pick == null:
		return false
	var ajar := 0.0 if pick.is_swung_open() else 38.0
	if not pick.slam_shut(1.7, ajar):
		return false
	_play_creak(pick.global_position + Vector3(0.0, 1.4, 0.0))
	return true


## Something breathes right behind the shoulder. Quiet. Not a grab.
func _close_whisper() -> void:
	var behind := player.global_position - (player.global_transform.basis.z * 1.6)
	if not _sfx.is_empty():
		var p := _sfx[_sfx_next % _sfx.size()]
		_sfx_next += 1
		if p.stream != null:
			p.global_position = behind + Vector3(0.0, 1.4, 0.0)
			p.volume_db = -16.0
			p.pitch_scale = 0.78
			p.play()


# ---------------------------------------------------------------- silhouette

func _update_shape(delta: float) -> void:
	if _shape == null:
		return
	if not is_instance_valid(_shape):
		_shape = null
		return
	_shape_t -= delta
	if _look_away:
		var looking := _looking_at(_shape.global_position, 0.32)
		if looking:
			_shape_seen = true
		elif _shape_seen:
			_hide_shape()
			return
	if _shape_t <= 0.0:
		_hide_shape()


func _spawn_figure(pos: Vector3) -> void:
	_hide_shape()
	var body := Node3D.new()
	body.name = "Silhouette"
	add_child(body)
	body.global_position = pos
	var look := player.global_position
	look.y = pos.y
	if look.distance_to(pos) > 0.4:
		body.look_at(look, Vector3.UP)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.01, 0.01, 0.015, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.27
	capsule.height = 1.7
	torso.mesh = capsule
	torso.material_override = mat
	torso.position = Vector3(0.0, 0.86, 0.0)
	body.add_child(torso)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.3
	head.mesh = sphere
	head.material_override = mat
	head.position = Vector3(0.0, 1.86, 0.0)
	body.add_child(head)

	_shape = body


func _hide_shape() -> void:
	_shape_t = 0.0
	_shape_seen = false
	if _shape != null and is_instance_valid(_shape):
		_shape.queue_free()
	_shape = null


# ---------------------------------------------------------------- helpers

func _looking_at(world_pos: Vector3, min_dot: float) -> bool:
	if player == null or player.camera == null:
		return false
	var cam: Camera3D = player.camera
	var to := (world_pos + Vector3(0.0, 1.5, 0.0)) - cam.global_position
	if to.length() < 0.25:
		return false
	return _camera_forward().dot(to.normalized()) >= min_dot


func _camera_forward() -> Vector3:
	if player == null or player.camera == null:
		return Vector3(0, 0, -1)
	return -player.camera.global_transform.basis.z


## A doorway far enough away to feel like another part of the floor.
func _far_doorway() -> Vector3:
	var spots := level.doorway_spots()
	var fallback := player.global_position + Vector3(0.0, 0.0, -8.0)
	if spots.is_empty():
		return fallback
	var best: Vector3 = fallback
	var best_d := 0.0
	for s in spots:
		var p: Vector3 = s["pos"]
		var d := p.distance_to(player.global_position)
		if d > best_d:
			best_d = d
			best = p
	return best


func _play_creak(origin: Vector3) -> void:
	if _creak == null or _creak.stream == null:
		return
	_creak.global_position = origin
	_creak.volume_db = -12.0
	_creak.pitch_scale = randf_range(0.78, 1.0)
	_creak.play()


func _build_sfx() -> void:
	_sfx.clear()
	for i in SOUNDS.size():
		var p := AudioStreamPlayer3D.new()
		p.name = "AnomalySfx%d" % i
		p.stream = AssetUtil.load_wav(AssetUtil.audio_path(SOUNDS[i]), false)
		p.unit_size = 6.0
		p.max_distance = 34.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_sfx.append(p)
	_creak = AudioStreamPlayer3D.new()
	_creak.name = "DoorCreak"
	var creak_path := "res://assets/audio/corridor/metal_creak.wav"
	if FileAccess.file_exists(creak_path):
		_creak.stream = AssetUtil.load_wav(creak_path, false)
	else:
		_creak.stream = AssetUtil.load_wav(AssetUtil.audio_path("static"), false)
	_creak.unit_size = 5.0
	_creak.max_distance = 28.0
	add_child(_creak)
