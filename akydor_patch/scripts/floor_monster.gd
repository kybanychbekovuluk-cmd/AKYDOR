class_name FloorMonster
extends Monster

const LongNeckModelScript := preload("res://scripts/long_neck_model.gd")
## One active floor-specific threat. Each creature has a distinct detection rule.

var floor_variant: int = 0
var _last_player_position: Vector3 = Vector3.ZERO
var _pulse: float = 0.0
var _trick_cooldown: float = 0.0
var _effective_chase_speed: float = Monster.CHASE_SPEED
var _variant_speed_initialized: bool = false
var _stalker_time: float = 0.0

func _ready() -> void:
	# Create base physics/audio/agent, then replace only the visual rig.
	super._ready()
	if not _variant_speed_initialized:
		_apply_variant_stats()
	var old_model: MonsterModel = model
	remove_child(old_model)
	old_model.free()
	var unique_model: FloorMonsterModel = LongNeckModelScript.new()
	unique_model.variant = floor_variant
	unique_model.name = "Model"
	add_child(unique_model)
	model = unique_model
	_apply_variant_stats()
	if floor_variant == 1:
		var proximity_audio: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		proximity_audio.name = "EarWhine"
		proximity_audio.stream = growl.stream
		proximity_audio.volume_db = -27.0
		proximity_audio.unit_size = 7.0
		proximity_audio.max_distance = 24.0
		add_child(proximity_audio)
		proximity_audio.play()
	elif floor_variant == 2:
		var low_pulse: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		low_pulse.name = "MorokPulse"
		low_pulse.stream = AssetUtil.load_wav(AssetUtil.audio_path("heartbeat"), true)
		low_pulse.volume_db = -26.0
		low_pulse.unit_size = 9.0
		low_pulse.max_distance = 30.0
		add_child(low_pulse)
		low_pulse.play()

func _apply_variant_stats() -> void:
	_variant_speed_initialized = true
	hidden_view_distance = Monster.HIDDEN_VIEW_DISTANCE
	hidden_close_distance = Monster.HIDDEN_CLOSE
	hidden_fov_deg = Monster.HIDDEN_FOV
	_effective_chase_speed = Monster.CHASE_SPEED
	match floor_variant:
		0:
			name = "Первый этаж — Скребун"
			growl.volume_db = -19.0
			_effective_chase_speed = Monster.CHASE_SPEED
			model.scale = Vector3(0.94, 0.92, 0.94)
		1:
			name = "Второй этаж — Слухач"
			growl.volume_db = -13.0
			model.scale = Vector3(1.08, 1.05, 1.08)
			_effective_chase_speed = Monster.MAX_EFFECTIVE_CHASE_SPEED
			hidden_view_distance = 4.0
			hidden_close_distance = 2.2
			hidden_fov_deg = 58.0
			_effective_chase_speed = Monster.MAX_EFFECTIVE_CHASE_SPEED
		2:
			name = "Третий этаж — Морок"
			growl.volume_db = -8.0
			model.scale = Vector3(1.17, 1.12, 1.17)
			hidden_view_distance = 5.0
			hidden_close_distance = 2.6
			hidden_fov_deg = 80.0
			_effective_chase_speed = Monster.MAX_EFFECTIVE_CHASE_SPEED - 0.4
	if bool(model.get("custom_body")):
		model.scale = Vector3.ONE

func set_floor_variant(value: int) -> void:
	floor_variant = clampi(value, 0, 2)
	if is_node_ready():
		_stalker_time = 0.0
		var old_model: MonsterModel = model
		remove_child(old_model)
		old_model.free()
		var replacement: FloorMonsterModel = LongNeckModelScript.new()
		replacement.variant = floor_variant
		replacement.name = "Model"
		add_child(replacement)
		model = replacement
		_apply_variant_stats()

func _process(delta: float) -> void:
	super._process(delta)
	if model == null or _screaming:
		return
	if bool(model.get("custom_body")):
		return
	if floor_variant == 1:
		var pulse: float = 0.5 + 0.5 * sin(_stalker_time * 4.2)
		model.scale = Vector3.ONE * (1.07 + pulse * 0.025)
	elif floor_variant == 2:
		var pulse: float = 0.5 + 0.5 * sin(_stalker_time * 2.8)
		model.scale = Vector3(1.17, 1.12, 1.17) * (1.0 + pulse * 0.025)


func _physics_process(delta: float) -> void:
	if not active or player == null:
		super._physics_process(delta)
		return
	_pulse += delta
	_trick_cooldown = maxf(0.0, _trick_cooldown - delta)
	if floor_variant == 1:
		# The listener can hear even quiet movement: crouch still helps sight, not sound.
		if player.current_speed > 0.15 and not bool(player.get("hidden_in_furniture")) and not player.crouching and _trick_cooldown <= 0.0:
			var distance: float = global_position.distance_to(player.global_position)
			var noise_radius: float = 15.0 if player.sprinting else 12.0 if player.crouching else 13.0
			if distance < noise_radius:
				hear_noise(player.global_position, noise_radius)
				_trick_cooldown = 1.1
	elif floor_variant == 2:
		# Flashlight beams mark their target briefly; this drives Morok's searching.
		if player.current_speed > 0.2 and not bool(player.get("hidden_in_furniture")):
			_last_player_position = player.global_position
		if player.flashlight_on and not bool(player.get("hidden_in_furniture")):
			_last_player_position = player.global_position
		if state == St.INVESTIGATE and _last_player_position != Vector3.ZERO:
			_last_known = _last_player_position
	_stalker_time += delta
	super._physics_process(delta)
	if active and state == St.CHASE and floor_variant == 2 and fmod(_stalker_time, 2.7) < delta:
		_blink_teleport()

func _blink_teleport() -> void:
	if player == null or state != St.CHASE or bool(player.get("hidden_in_furniture")):
		return
	var toward: Vector3 = player.global_position - global_position
	toward.y = 0.0
	if toward.length() < 5.0:
		return
	var desired: Vector3 = player.global_position - toward.normalized() * 3.2
	var snapped: Vector3 = _on_navmesh(desired)
	if snapped.distance_to(desired) > 1.2:
		return
	# It goes dark for a split second, then reappears along the remembered path.
	model.visible = false
	global_position = snapped
	velocity = Vector3.ZERO
	agent.target_position = player.global_position
	var blink_timer: SceneTreeTimer = get_tree().create_timer(0.12)
	blink_timer.timeout.connect(func() -> void:
		if is_instance_valid(model):
			model.visible = true
	)


func _can_see_player() -> bool:
	if floor_variant > 0 and player != null and bool(player.get("hidden_in_furniture")):
		return false
	if player != null and bool(player.get("crouching")) and floor_variant > 0:
		return _can_see_special_crouch()
	return super._can_see_player()

func _can_see_unhidden() -> bool:
	var was_crouching: bool = player.crouching
	player.crouching = false
	var result: bool = super._can_see_player()
	player.crouching = was_crouching
	return result


func _can_see_special_crouch() -> bool:
	if floor_variant == 1:
		# SluKhach uses hearing, not direct sight, to locate crouching movement.
		return false
	# Morok catches light from the flashlight even while you crouch.
	if not bool(player.get("flashlight_on")):
		return false
	return _can_see_unhidden()

func _do_chase(delta: float) -> void:
	if floor_variant == 0:
		# Use the inherited chase behaviour; the first-floor creature is deliberately slower.
		super._do_chase(delta)
	elif floor_variant == 1:
		# SluKhach gets a short burst after hearing you, then tires.
		var burst_speed: float = minf(Monster.MAX_EFFECTIVE_CHASE_SPEED, _effective_chase_speed + (0.25 if fmod(_pulse, 5.0) < 1.0 else 0.0))
		_steer(player.global_position, burst_speed, delta)
	elif floor_variant == 2:
		# Morok cuts off the remembered route; pursuit is faster and more persistent.
		_steer(player.global_position, _effective_chase_speed, delta)
	else:
		super._do_chase(delta)
