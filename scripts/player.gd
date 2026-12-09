class_name Player
extends CharacterBody3D
## First-person player: walking, sprinting, crouching, flashlight, interaction.

const WALK_SPEED := 3.1
const SPRINT_SPEED := 5.4
const CROUCH_SPEED := 1.5
const MOUSE_SENS := 0.0021
const ACCEL := 11.0
const GRAVITY := 20.0

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const STAND_EYE := 1.62
const CROUCH_EYE := 0.9

const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 15.0
const STAMINA_REGEN := 16.0
const BATTERY_MAX := 100.0
const BATTERY_DRAIN := 0.5

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var ray: RayCast3D
var step_player: AudioStreamPlayer
var breath_player: AudioStreamPlayer
var hand: MeshInstance3D

var active := false
var crouching := false
var sprinting := false
var stamina := STAMINA_MAX
var battery := BATTERY_MAX
var flashlight_on := true
var current_speed := 0.0
## Dimmed while the creature is in your face, so it is lit rather than blown out.
var flashlight_scale := 1.0
var _fov_target := 78.0

var interact_target: Interactable = null
var interact_prompt := ""
var interact_locked := false
var interact_progress := 0.0
var hidden_in_furniture := false
var current_hide_spot: Interactable = null
var _hide_cooldown: float = 0.0
var _saved_player_layer: int = 4
var _saved_player_mask: int = 1 | 2
var _saved_stand_height: float = STAND_HEIGHT

var _capsule: CapsuleShape3D
var _capsule_node: CollisionShape3D
var _pitch := 0.0
var _bob := 0.0
var _step_accum := 0.0
var _foot := 0
var _hold := 0.0
var _regen_delay := 0.0
var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_dur := 0.6


func _ready() -> void:
	add_to_group("player")
	collision_layer = 4
	collision_mask = 1 | 2

	_capsule_node = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.35
	_capsule.height = STAND_HEIGHT
	_capsule_node.shape = _capsule
	_capsule_node.position = Vector3(0, STAND_HEIGHT * 0.5, 0)
	add_child(_capsule_node)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, STAND_EYE, 0)
	add_child(head)

	hand = MeshInstance3D.new()
	hand.name = "Hand"
	hand.position = Vector3(0.18, -0.12, 0)
	head.add_child(hand)
	
	# Create a simple hand mesh from primitives
	var hand_root := Node3D.new()
	hand_root.name = "HandRoot"
	hand.add_child(hand_root)
	
	# Palm
	var palm := BoxMesh.new()
	palm.size = Vector3(0.08, 0.14, 0.22)
	var palm_mi := MeshInstance3D.new()
	palm_mi.mesh = palm
	palm_mi.position = Vector3(0, 0.07, 0)
	palm_mi.material_override = _create_hand_material()
	hand_root.add_child(palm_mi)
	
	# Thumb base
	var thumb := SphereMesh.new()
	thumb.radius = 0.04
	var thumb_mi := MeshInstance3D.new()
	thumb_mi.mesh = thumb
	thumb_mi.position = Vector3(0.08, 0.02, 0.08)
	thumb_mi.material_override = _create_hand_material()
	hand_root.add_child(thumb_mi)
	
	# Index finger base
	var idx_base := SphereMesh.new()
	idx_base.radius = 0.03
	var idx_base_mi := MeshInstance3D.new()
	idx_base_mi.mesh = idx_base
	idx_base_mi.position = Vector3(0.04, 0.05, 0.12)
	idx_base_mi.material_override = _create_hand_material()
	hand_root.add_child(idx_base_mi)
	
	# Middle finger base
	var mid_base := SphereMesh.new()
	mid_base.radius = 0.03
	var mid_base_mi := MeshInstance3D.new()
	mid_base_mi.mesh = mid_base
	mid_base_mi.position = Vector3(0, 0.05, 0.12)
	mid_base_mi.material_override = _create_hand_material()
	hand_root.add_child(mid_base_mi)
	
	# Ring finger base
	var ring_base := SphereMesh.new()
	ring_base.radius = 0.03
	var ring_base_mi := MeshInstance3D.new()
	ring_base_mi.mesh = ring_base
	ring_base_mi.position = Vector3(-0.04, 0.05, 0.12)
	ring_base_mi.material_override = _create_hand_material()
	hand_root.add_child(ring_base_mi)
	
	# Pinky finger base
	var pinky_base := SphereMesh.new()
	pinky_base.radius = 0.03
	var pinky_base_mi := MeshInstance3D.new()
	pinky_base_mi.mesh = pinky_base
	pinky_base_mi.position = Vector3(-0.08, 0.05, 0.08)
	pinky_base_mi.material_override = _create_hand_material()
	hand_root.add_child(pinky_base_mi)
	
	hand.position = Vector3(0.18, -0.12, 0)
	
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 78.0
	camera.near = 0.05
	camera.far = 120.0
	camera.current = true
	head.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(0.18, -0.12, 0)
	flashlight.spot_range = 22.0
	flashlight.spot_angle = 35.0
	flashlight.spot_angle_attenuation = 1.3
	flashlight.spot_attenuation = 1.2
	flashlight.light_energy = 3.4
	flashlight.light_color = Color(1.0, 0.96, 0.85)
	flashlight.light_volumetric_fog_energy = 1.8
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.03
	flashlight.shadow_normal_bias = 1.0
	flashlight.shadow_blur = 1.2
	head.add_child(flashlight)

	ray = RayCast3D.new()
	ray.name = "InteractRay"
	ray.target_position = Vector3(0, 0, -3.2)
	ray.collision_mask = 1 | 2
	ray.collide_with_areas = false
	ray.enabled = true
	head.add_child(ray)

	step_player = AudioStreamPlayer.new()
	step_player.name = "Footsteps"
	step_player.volume_db = -6.0
	add_child(step_player)

	breath_player = AudioStreamPlayer.new()
	breath_player.name = "Breath"
	breath_player.stream = AssetUtil.load_wav(AssetUtil.audio_path("static"), true)
	breath_player.volume_db = -40.0
	add_child(breath_player)
	breath_player.play()


func reset_look() -> void:
	_pitch = 0.0
	head.rotation.x = 0.0
	_bob = 0.0
	_hold = 0.0


## Shakes the camera. Used when the teacher grabs you.
func add_shake(amp: float, duration: float) -> void:
	_shake_amp = maxf(_shake_amp, amp)
	_shake_dur = maxf(0.01, duration)
	_shake_time = maxf(_shake_time, duration)


## Narrowing the lens is what turns a grab into a face-filling jump scare.
func set_fov_target(fov: float) -> void:
	_fov_target = fov


## Drags the view onto a point and holds it there. The grab uses this so the
## thing filling the screen is the creature's face, not whatever wall you were
## staring at when it took you.
func force_look_at(point: Vector3, weight: float) -> void:
	var to := point - head.global_position
	if to.length() < 0.01:
		return
	var w := clampf(weight, 0.0, 1.0)
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), w)
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	_pitch = lerpf(_pitch, clampf(want_pitch, -1.45, 1.45), w)
	head.rotation.x = _pitch


func _process(delta: float) -> void:
	# The lens is animated: the grab zooms it right onto the creature's face.
	if camera != null and not is_equal_approx(camera.fov, _fov_target):
		camera.fov = lerpf(camera.fov, _fov_target, clampf(delta * 7.0, 0.0, 1.0))
	if _shake_time <= 0.0:
		return
	_shake_time = maxf(0.0, _shake_time - delta)
	var k := _shake_time / _shake_dur
	head.position.x = randf_range(-1.0, 1.0) * _shake_amp * k
	head.rotation.z = randf_range(-1.0, 1.0) * _shake_amp * 0.6 * k
	head.rotation.x = _pitch + randf_range(-1.0, 1.0) * _shake_amp * 0.5 * k
	if _shake_time <= 0.0:
		head.position.x = 0.0
		head.rotation.z = 0.0
		head.rotation.x = _pitch


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		rotation.y -= mm.relative.x * MOUSE_SENS
		_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENS, -1.45, 1.45)
		head.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	_hide_cooldown = maxf(0.0, _hide_cooldown - delta)
	if hidden_in_furniture:
		velocity = Vector3.ZERO
		if Input.is_action_just_pressed("interact"):
			leave_hide_spot()
		return
	if not active:
		velocity = Vector3.ZERO
		interact_target = null
		interact_prompt = ""
		interact_progress = 0.0
		return

	_update_flashlight(delta)
	_update_movement(delta)
	_update_stamina(delta)
	_update_interaction(delta)
	_update_bob_and_steps(delta)


func _update_flashlight(delta: float) -> void:
	if Input.is_action_just_pressed("flashlight") and battery > 0.0:
		flashlight_on = not flashlight_on
	if flashlight_on and battery > 0.0:
		battery = maxf(0.0, battery - BATTERY_DRAIN * delta)
		if battery <= 0.0:
			flashlight_on = false
			GameState.request_message("Фонарик сел.", 3.0)
	flashlight.visible = flashlight_on and battery > 0.0
	# dying battery flicker
	if flashlight_on:
		var low := battery < 25.0
		if low:
			flashlight.light_energy = 3.4 * flashlight_scale * (0.55 + 0.45 * randf())
		else:
			flashlight.light_energy = 3.4 * flashlight_scale


func _update_stamina(delta: float) -> void:
	if sprinting and current_speed > 0.5:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		_regen_delay = 1.0
	else:
		_regen_delay = maxf(0.0, _regen_delay - delta)
		if _regen_delay <= 0.0:
			stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
	# exhausted panting
	var tired := 1.0 - stamina / STAMINA_MAX
	breath_player.volume_db = lerpf(-60.0, -14.0, clampf(tired * 1.4, 0.0, 1.0))


func _update_movement(delta: float) -> void:
	var fwd_input := 0.0
	var side_input := 0.0
	if Input.is_action_pressed("move_forward"):
		fwd_input += 1.0
	if Input.is_action_pressed("move_back"):
		fwd_input -= 1.0
	if Input.is_action_pressed("move_right"):
		side_input += 1.0
	if Input.is_action_pressed("move_left"):
		side_input -= 1.0

	crouching = Input.is_action_pressed("crouch")
	var want_sprint := Input.is_action_pressed("sprint") and not crouching and stamina > 2.0 and fwd_input > 0.0
	sprinting = want_sprint and (fwd_input != 0.0 or side_input != 0.0)

	var body_basis := global_transform.basis
	var fwd := -body_basis.z
	var right := body_basis.x
	fwd.y = 0.0
	right.y = 0.0
	fwd = fwd.normalized()
	right = right.normalized()
	var wish := (fwd * fwd_input + right * side_input)
	if wish.length() > 1.0:
		wish = wish.normalized()

	var speed := WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif sprinting:
		speed = SPRINT_SPEED

	var target := wish * speed
	velocity.x = move_toward(velocity.x, target.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5

	# crouch / stand capsule + eye height
	var target_height := CROUCH_HEIGHT if crouching else STAND_HEIGHT
	var target_eye := CROUCH_EYE if crouching else STAND_EYE
	if not crouching and _capsule.height < STAND_HEIGHT - 0.05:
		# do not stand up into the ceiling
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.2, 0), global_position + Vector3(0, STAND_HEIGHT + 0.05, 0))
		q.collision_mask = 1
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			target_height = CROUCH_HEIGHT
			target_eye = CROUCH_EYE
			crouching = true
	_capsule.height = lerpf(_capsule.height, target_height, clampf(delta * 10.0, 0.0, 1.0))
	_capsule_node.position.y = _capsule.height * 0.5
	head.position.y = lerpf(head.position.y, target_eye, clampf(delta * 10.0, 0.0, 1.0))

	move_and_slide()
	current_speed = Vector2(velocity.x, velocity.z).length()


func _update_bob_and_steps(delta: float) -> void:
	if not is_on_floor():
		return
	var horiz := Vector2(velocity.x, velocity.z).length()
	_bob += delta * horiz * 1.7
	var amp := 0.035 if not crouching else 0.018
	head.position.y += sin(_bob * 2.0) * amp
	head.rotation.z = sin(_bob) * 0.012

	if horiz > 0.4:
		_step_accum += horiz * delta
		var stride := 2.3
		if sprinting:
			stride = 2.0
		elif crouching:
			stride = 3.0
		if _step_accum >= stride:
			_step_accum = 0.0
			_foot = 1 - _foot
			step_player.stream = AssetUtil.load_wav(AssetUtil.audio_path("footstep_%d" % _foot))
			step_player.volume_db = -18.0 if crouching else (-6.0 if not sprinting else -3.0)
			step_player.play()
			var loudness := 8.0
			if sprinting:
				loudness = 16.0
			elif crouching:
				loudness = 1.5
			GameState.emit_noise(global_position, loudness)


func toggle_hide_spot(spot: Interactable) -> void:
	if hidden_in_furniture:
		leave_hide_spot()
		return
	if spot == null or _hide_cooldown > 0.0:
		return
	current_hide_spot = spot
	_saved_player_layer = collision_layer
	_saved_player_mask = collision_mask
	_saved_stand_height = _capsule.height
	hidden_in_furniture = true
	spot.set_hide_occupied(true)
	spot.collision_layer = 0
	collision_layer = 0
	collision_mask = 0
	global_position = spot.global_position + spot.hide_position
	velocity = Vector3.ZERO
	crouching = true
	capsule_height_to_crouch()
	_capsule.height = 0.72
	_capsule_node.position.y = 0.36
	head.position.y = 0.52
	if flashlight != null:
		flashlight_on = false
	# Low hiding pose keeps the head and collision capsule inside the furniture.
	GameState.request_message("Ты спрятался. Нажми [E], чтобы выбраться.", 3.0)


func leave_hide_spot() -> void:
	if current_hide_spot != null and is_instance_valid(current_hide_spot):
		current_hide_spot.set_hide_occupied(false)
		current_hide_spot.collision_layer = 2
		global_position = current_hide_spot.global_position + current_hide_spot.hide_position + current_hide_spot.exit_offset
	collision_layer = _saved_player_layer
	collision_mask = _saved_player_mask
	current_hide_spot = null
	hidden_in_furniture = false
	crouching = false
	_hide_cooldown = 0.4
	capsule_height_to_stand()
	GameState.request_message("Ты выбрался из укрытия.", 2.0)


func capsule_height_to_crouch() -> void:
	if _capsule == null:
		return
	_capsule.height = 0.72
	_capsule_node.position.y = 0.36
	head.position.y = 0.52


func capsule_height_to_stand() -> void:
	if _capsule == null:
		return
	_capsule.height = _saved_stand_height
	_capsule_node.position.y = _saved_stand_height * 0.5
	head.position.y = STAND_EYE


func _update_interaction(delta: float) -> void:
	interact_target = null
	interact_prompt = ""
	interact_locked = false

	if ray.is_colliding():
		var col := ray.get_collider()
		if col is Interactable:
			var it := col as Interactable
			if it.is_available():
				interact_target = it
				if it.can_activate():
					interact_prompt = it.prompt
				else:
					interact_prompt = it.locked_message
					interact_locked = true

	if interact_target == null or interact_locked:
		_hold = 0.0
		interact_progress = 0.0
		return

	if Input.is_action_pressed("interact"):
		_hold += delta
		if _hold >= interact_target.hold_time:
			_hold = 0.0
			interact_target.activate()
	else:
		_hold = maxf(0.0, _hold - delta * 3.0)
	interact_progress = clampf(_hold / maxf(0.05, interact_target.hold_time), 0.0, 1.0)


func _create_hand_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.82, 0.72)
	m.roughness = 0.3
	m.metallic = 0.05

	return m
