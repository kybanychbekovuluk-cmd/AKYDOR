class_name CorridorEvents
extends Node3D
## Rare, non-repeating atmosphere beats. Nothing here is on a fixed script:
## one event fires at a time, at an irregular interval, and a few of them are
## one-offs. The rule is that the corridor is never obviously "doing something".

@export_group("Pacing")
## Nothing happens for this long after the scene starts. Let the player settle.
@export var first_delay := 15.0
@export var min_gap := 20.0
@export var max_gap := 38.0

@export_group("Silhouette")
## It only appears while it is still far away, and it is gone before you arrive.
@export var silhouette_reveal_distance := 20.0
@export var silhouette_lifetime := 7.0
@export var silhouette_min_distance := 26.0

var player: Node3D
## Left untyped on purpose: the two subsystems are plain Node3D trees with a
## script attached, and a global class name would make this file fail to parse
## whenever the editor class cache has not caught up with a fresh script.
var geometry = null
var audio = null

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _gap := 15.0
var _last := ""
var _silhouette: Node3D
var _sil_t := 0.0
var _sil_seen := false
var _pending_light = null
var _pending_z := 0.0
var _shift_done := false


func _ready() -> void:
	_rng.randomize()
	_gap = first_delay


func setup(p: Node3D, g, a) -> void:
	player = p
	geometry = g
	audio = a
	_t = 0.0
	_gap = first_delay
	_pending_light = null
	_shift_done = false
	_build_silhouette()


func last_event() -> String:
	return _last


func silhouette_active() -> bool:
	return _silhouette != null and is_instance_valid(_silhouette) and _silhouette.visible


func debug_trigger(kind: String) -> bool:
	match kind:
		"silhouette":
			return _event_silhouette()
		"door":
			return _event_door()
		"steps":
			return _event_steps()
		"silence":
			return _event_silence()
		"light":
			return _event_light_death()
		"detail":
			return _event_detail()
		_:
			return false


func _process(delta: float) -> void:
	if player == null or geometry == null or not is_instance_valid(player):
		return

	_update_silhouette(delta)

	# a light that dies exactly as the player walks under it
	if _pending_light != null:
		if not is_instance_valid(_pending_light):
			_pending_light = null
		elif player.global_position.z < _pending_z:
			_pending_light.kill()
			_pending_light = null

	_t += delta
	if _t < _gap:
		return
	_t = 0.0
	_gap = _rng.randf_range(min_gap, max_gap)
	_pick_event()


# ---------------------------------------------------------------- events

func _pick_event() -> void:
	var options: Array[String] = ["silhouette", "light", "door", "steps", "silence", "detail"]
	options.erase(_last)
	var pick := str(options[_rng.randi() % options.size()])
	_last = pick
	var served := false
	match pick:
		"silhouette":
			served = _event_silhouette()
		"light":
			served = _event_light_death()
		"door":
			served = _event_door()
		"steps":
			served = _event_steps()
		"silence":
			served = _event_silence()
		_:
			served = _event_detail()
	if not served:
		_event_steps()


## Somebody is standing at the far end of the corridor. Turn the camera and
## they are gone. Staring does not make them walk closer.
func _event_silhouette() -> bool:
	if _silhouette == null or _silhouette.visible:
		return false
	var anchor: Vector3 = geometry.silhouette_anchor
	if player.global_position.distance_to(anchor) < silhouette_min_distance:
		return false
	if not _looking_at(anchor, 0.48):
		return false
	_silhouette.global_position = anchor
	var look := player.global_position
	look.y = anchor.y
	if look.distance_to(anchor) > 0.4:
		_silhouette.look_at(look, Vector3.UP)
	_silhouette.visible = true
	_sil_t = silhouette_lifetime
	_sil_seen = false
	return true


func _update_silhouette(delta: float) -> void:
	if _silhouette == null or not _silhouette.visible:
		return
	_sil_t -= delta
	var looking := _looking_at(_silhouette.global_position, 0.28)
	if looking:
		_sil_seen = true
	elif _sil_seen:
		_silhouette.visible = false
		return
	var close := player.global_position.distance_to(_silhouette.global_position) < silhouette_reveal_distance
	if _sil_t <= 0.0 or close:
		_silhouette.visible = false


## A tube ahead goes out a beat after you pass beneath it.
func _event_light_death() -> bool:
	var best = null
	var best_ahead := 999.0
	for l in geometry.lights:
		if not is_instance_valid(l) or l.dead:
			continue
		var ahead: float = player.global_position.z - l.global_position.z
		if ahead > 8.0 and ahead < 26.0 and ahead < best_ahead:
			best_ahead = ahead
			best = l
	if best == null:
		return false
	_pending_light = best
	_pending_z = best.global_position.z + 1.2
	return true


## A door behind you pulls itself shut. If every leaf is already closed, one
## cracks open just far enough to slam.
func _event_door() -> bool:
	if geometry.door_pivots.is_empty():
		return false
	var pivot: Node3D = null
	var best_ajar := 0.0
	for p in geometry.door_pivots:
		if not is_instance_valid(p):
			continue
		if p.global_position.z > player.global_position.z + 1.2:
			var ajar := absf(p.rotation.y)
			if ajar >= best_ajar:
				best_ajar = ajar
				pivot = p
	if pivot == null:
		for p in geometry.door_pivots:
			if is_instance_valid(p) and p.global_position.z > player.global_position.z + 1.2:
				pivot = p
				break
	if pivot == null:
		pivot = geometry.door_pivots[0]
		if not is_instance_valid(pivot):
			return false
	if absf(pivot.rotation.y) < 0.08:
		var side := -1.0 if pivot.position.x < 0.0 else 1.0
		pivot.rotation.y = -side * 0.42
	var tw := create_tween()
	tw.tween_property(pivot, "rotation:y", 0.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if audio != null:
		audio.play_creak(pivot.global_position)
	return true


func _looking_at(world_pos: Vector3, min_dot: float) -> bool:
	var cam: Camera3D = null
	if player is Player:
		cam = (player as Player).camera
	if cam == null:
		return false
	var to := (world_pos + Vector3(0.0, 1.5, 0.0)) - cam.global_position
	if to.length() < 0.25:
		return false
	var fwd := -cam.global_transform.basis.z
	return fwd.dot(to.normalized()) >= min_dot


## Steps at the other end of the corridor. Nobody there.
func _event_steps() -> bool:
	if audio == null:
		return false
	var origin := Vector3(_rng.randf_range(-0.8, 0.8), 0.0, player.global_position.z - _rng.randf_range(14.0, 24.0))
	origin.z = maxf(origin.z, -geometry.corridor_length + 2.0)
	return audio.play_footsteps(origin)


## The whole room tone drops away for a few seconds. The worst sound is none.
func _event_silence() -> bool:
	if audio == null:
		return false
	audio.duck(4.5)
	return true


## Something behind you is not where you left it.
func _event_detail() -> bool:
	if _shift_done or geometry.shift_prop == null or not is_instance_valid(geometry.shift_prop):
		return false
	if geometry.shift_prop.global_position.z < player.global_position.z + 4.0:
		return false
	_shift_done = true
	var prop: Node3D = geometry.shift_prop
	var tw := create_tween()
	tw.tween_property(prop, "rotation:z", prop.rotation.z + 1.4, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(prop, "position:y", 0.12, 1.8)
	if audio != null:
		audio.play_creak(prop.global_position)
	return true


# ---------------------------------------------------------------- silhouette

func _build_silhouette() -> void:
	if _silhouette != null and is_instance_valid(_silhouette):
		_silhouette.queue_free()
	var body := Node3D.new()
	body.name = "Silhouette"
	body.visible = false
	add_child(body)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.008, 0.008, 0.012)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var torso := MeshInstance3D.new()
	torso.name = "Torso"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.27
	capsule.height = 1.7
	torso.mesh = capsule
	torso.material_override = mat
	torso.position = Vector3(0, 0.86, 0)
	body.add_child(torso)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var sphere := SphereMesh.new()
	sphere.radius = 0.15
	sphere.height = 0.3
	head.mesh = sphere
	head.material_override = mat
	head.position = Vector3(0, 1.86, 0)
	body.add_child(head)

	_silhouette = body
