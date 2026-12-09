class_name CorridorAudio
extends Node3D
## Spatial audio for the corridor.
##
## Sound files are looked up at runtime. Drop your own into
## res://assets/audio/corridor/ and they are picked up automatically:
##     hum.wav            looping ventilation drone
##     water_drip.wav     single drip
##     metal_creak.wav    single creak
##     vent_wind.wav      looping air movement
##     lamp_buzz.wav      looping electrical buzz
##     step_a/b/c.wav     distant footstep
## Anything missing falls back to a matching file already in
## res://assets/generated/audio/, and if that is missing too the source is
## simply silent instead of erroring.

@export_group("Mix")
@export var ambience_db := -21.0
@export var reverb_bus_name := "CorridorSpace"
@export var reverb_wet := 0.3
@export var reverb_room_size := 0.86
@export var reverb_damping := 0.4

@export_group("Ambient one-shots")
@export var drip_min_gap := 5.0
@export var drip_max_gap := 15.0
@export var creak_min_gap := 14.0
@export var creak_max_gap := 34.0

const SOURCE_CANDIDATES := {
	"hum": ["res://assets/audio/corridor/hum.wav", "res://assets/generated/audio/ambient.wav"],
	"drip": ["res://assets/audio/corridor/water_drip.wav", "res://assets/audio/corridor/drip.wav"],
	"creak": ["res://assets/audio/corridor/metal_creak.wav", "res://assets/audio/corridor/creak.wav"],
	"wind": ["res://assets/audio/corridor/vent_wind.wav", "res://assets/audio/corridor/wind.wav"],
	"buzz": ["res://assets/audio/corridor/lamp_buzz.wav", "res://assets/generated/audio/static.wav"],
	"step_a": ["res://assets/audio/corridor/step_a.wav", "res://assets/generated/audio/footstep_0.wav"],
	"step_b": ["res://assets/audio/corridor/step_b.wav", "res://assets/generated/audio/footstep_1.wav"],
	"step_c": ["res://assets/audio/corridor/step_c.wav", "res://assets/generated/audio/monster_step_0.wav"],
}

var _streams: Dictionary = {}
var _hum: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _buzz: AudioStreamPlayer3D
var _drips: Array[AudioStreamPlayer3D] = []
var _creaks: Array[AudioStreamPlayer3D] = []
var _steps: Array[AudioStreamPlayer3D] = []
var _step_next := 0
var _drip_t := 4.0
var _creak_t := 12.0
var _muted := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_bus()


## Called by the scene root once the geometry exists.
func setup(geometry, player) -> void:
	if geometry == null:
		return
	_load_streams()

	var centre := Vector3(0.0, geometry.corridor_height - 0.4, -geometry.corridor_length * 0.5)
	_hum = _make_3d(_streams.get("hum", null), centre, ambience_db, 60.0, true)
	if _hum != null:
		_hum.name = "VentHum"
		_hum.play()

	if not geometry.vent_points.is_empty():
		_wind = _make_3d(_streams.get("wind", null), geometry.vent_points[0], -30.0, 14.0, true)
		if _wind != null:
			_wind.name = "VentWind"
			_wind.play()

	if not geometry.ceiling_points.is_empty():
		_buzz = _make_3d(_streams.get("buzz", null), geometry.ceiling_points[0], -34.0, 7.0, true)
		if _buzz != null:
			_buzz.name = "LampBuzz"
			_buzz.play()

	# two drip sources and one creak source, moved around the corridor as needed
	for i in 2:
		var pos := _pick_point(geometry, 6.0)
		var p := _make_3d(_streams.get("drip", null), pos, -19.0, 18.0, false)
		if p != null:
			p.name = "Drip%d" % i
			_drips.append(p)
	var creak := _make_3d(_streams.get("creak", null), _pick_point(geometry, 8.0), -17.0, 20.0, false)
	if creak != null:
		creak.name = "Creak"
		_creaks.append(creak)

	# the footstep emitters the event layer borrows
	for key in ["step_a", "step_b", "step_c"]:
		var p := _make_3d(_streams.get(key, null), Vector3.ZERO, -14.0, 30.0, false)
		if p != null:
			p.name = "Steps_%s" % key
			_steps.append(p)

	# the player's own steps belong in the corridor's reverb
	if player is Player:
		var pl := player as Player
		if pl.step_player != null:
			pl.step_player.bus = reverb_bus_name


func _process(delta: float) -> void:
	if _muted or _streams.is_empty():
		return
	_drip_t -= delta
	if _drip_t <= 0.0:
		_drip_t = _rng.randf_range(drip_min_gap, drip_max_gap)
		_play_from(_drips, _rng.randf_range(-16.0, -11.0), _rng.randf_range(0.85, 1.15))
	_creak_t -= delta
	if _creak_t <= 0.0:
		_creak_t = _rng.randf_range(creak_min_gap, creak_max_gap)
		_play_from(_creaks, -18.0, _rng.randf_range(0.8, 1.05))


# ---------------------------------------------------------------- events API

func play_footsteps(pos: Vector3) -> bool:
	if _steps.is_empty():
		return false
	var p := _steps[_step_next % _steps.size()]
	_step_next += 1
	if p.stream == null:
		return false
	p.global_position = pos
	p.volume_db = -13.0
	p.pitch_scale = _rng.randf_range(0.86, 1.02)
	p.play()
	return true


func play_creak(pos: Vector3) -> bool:
	if _creaks.is_empty():
		return false
	var p := _creaks[0]
	if p.stream == null:
		return false
	p.global_position = pos
	p.volume_db = -15.0
	p.pitch_scale = _rng.randf_range(0.78, 1.0)
	p.play()
	return true


## Pulls the room tone down to near silence for a few seconds, then lets it
## creep back. The absence of sound is the scare.
func duck(seconds: float) -> void:
	if _hum == null:
		return
	_muted = true
	var tw := create_tween()
	tw.tween_property(_hum, "volume_db", -52.0, 0.7)
	if _wind != null:
		tw.parallel().tween_property(_wind, "volume_db", -50.0, 0.7)
	if _buzz != null:
		tw.parallel().tween_property(_buzz, "volume_db", -55.0, 0.7)
	tw.tween_interval(maxf(0.4, seconds - 1.6))
	tw.tween_property(_hum, "volume_db", ambience_db, 2.6)
	if _wind != null:
		tw.parallel().tween_property(_wind, "volume_db", -30.0, 2.6)
	if _buzz != null:
		tw.parallel().tween_property(_buzz, "volume_db", -34.0, 2.6)
	tw.tween_callback(func() -> void: _muted = false)


# ---------------------------------------------------------------- internals

func _ensure_bus() -> void:
	if AudioServer.get_bus_index(reverb_bus_name) != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, reverb_bus_name)
	AudioServer.set_bus_send(idx, "Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = reverb_room_size
	rev.damping = reverb_damping
	rev.spread = 0.7
	rev.wet = reverb_wet
	rev.dry = 1.0
	rev.predelay_msec = 24.0
	AudioServer.add_bus_effect(idx, rev)


func _load_streams() -> void:
	for key in SOURCE_CANDIDATES.keys():
		var list: Array = SOURCE_CANDIDATES[key]
		var loop: bool = key == "hum" or key == "wind" or key == "buzz"
		for path in list:
			if FileAccess.file_exists(String(path)):
				var s := AssetUtil.load_wav(String(path), loop)
				if s != null:
					_streams[key] = s
					break


func _make_3d(stream: Variant, pos: Vector3, db: float, max_dist: float, loop: bool) -> AudioStreamPlayer3D:
	if not (stream is AudioStream):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = stream as AudioStream
	p.position = pos
	p.volume_db = db
	p.unit_size = 7.0
	p.max_distance = max_dist
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.bus = reverb_bus_name
	add_child(p)
	return p


func _play_from(list: Array[AudioStreamPlayer3D], db: float, pitch: float) -> void:
	for p in list:
		if p != null and p.stream != null:
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return


func _pick_point(geometry, margin: float) -> Vector3:
	return Vector3(
		_rng.randf_range(-0.9, 0.9),
		_rng.randf_range(1.0, 2.2),
		_rng.randf_range(-geometry.corridor_length + margin, -margin))
