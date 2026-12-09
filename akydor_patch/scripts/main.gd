extends Node3D
## Root of the game: builds the world, owns the run loop.

const PostFXScript := preload("res://scripts/post_fx.gd")

var level: LevelBuilder
var player: Player
var monster: FloorMonster
var ui: GameUI
var events: Anomalies
var world_env: WorldEnvironment
var post_fx: CanvasLayer
var menu_cam: Camera3D
var menu_spot: SpotLight3D
var _menu_t := 0.0

var ambience: AudioStreamPlayer
var heartbeat: AudioStreamPlayer
var scare: AudioStreamPlayer
var chime: AudioStreamPlayer
var escape_snd: AudioStreamPlayer
var chase_sting: AudioStreamPlayer

var _busy := false
var _elapsed := 0.0
## True while the creature has hold of the player, so the camera stays on it.
var _grab := false

## The end menu floats over a slow 3D take instead of a flat black plate:
## "" = none, "win" = past the exit door, "lose" = orbit on the creature.
var _end_mode := ""
var _end_t := 0.0
var _end_center := Vector3.ZERO
var _end_focus := Vector3.ZERO
var _end_dir := Vector3.ZERO
var end_cam: Camera3D
var end_light: SpotLight3D


func _ready() -> void:
	randomize()
	GameState.reset_run()

	_setup_environment()
	post_fx = PostFXScript.new()
	post_fx.name = "PostFX"
	add_child(post_fx)
	_new_level()

	player = Player.new()
	player.name = "Player"
	add_child(player)

	monster = FloorMonster.new()
	monster.name = "Monster"
	add_child(monster)
	monster.player = player
	monster.set_floor_variant(GameState.floor_index)
	monster.patrol_points = level.patrol_points
	monster.caught_player.connect(_on_monster_caught)
	monster.started_chasing.connect(_on_started_chasing)

	# Ambient wrongness lives beside the run: a door shuts itself, a silhouette
	# waits at the far end of a hall, tubes die, quiet sounds. None of it is a
	# jumpscare, and none of it tells the creature where you are.
	events = Anomalies.new()
	events.name = "Anomalies"
	add_child(events)
	events.begin(player, level, monster)

	_setup_audio()

	ui = GameUI.new()
	ui.name = "UI"
	add_child(ui)
	ui.play_requested.connect(_on_play)
	ui.restart_requested.connect(_on_play)
	ui.quit_requested.connect(_quit)

	_place_actors()
	_setup_menu_camera()
	GameState.set_state(GameState.RunState.MENU)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_menu_world(true)
	ui.show_title()


# ---------------------------------------------------------------- world

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.008, 0.009, 0.012)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.18, 0.17, 0.16)
	e.ambient_light_energy = 0.22
	# wet-concrete reflections and bounce light off the walls; set both to false
	# if the game runs too slowly on a weaker GPU
	e.ssr_enabled = true
	e.ssr_max_steps = 48
	e.ssr_fade_in = 0.15
	e.ssr_fade_out = 2.0
	e.ssr_depth_tolerance = 0.2
	e.ssil_enabled = true
	e.ssil_radius = 3.0
	e.ssil_intensity = 1.0
	e.sdfgi_enabled = false
	e.ssao_enabled = true
	e.ssao_radius = 1.15
	e.ssao_intensity = 1.6
	e.ssao_power = 1.5
	e.ssao_detail = 0.4
	e.ssao_horizon = 0.06
	e.glow_enabled = true
	e.glow_normalized = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 0.95
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.fog_enabled = true
	e.fog_light_color = Color(0.07, 0.07, 0.08)
	e.fog_light_energy = 0.55
	e.fog_density = 0.026
	e.fog_sky_affect = 0.0
	e.fog_aerial_perspective = 0.0
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.014
	e.volumetric_fog_albedo = Color(0.42, 0.4, 0.38)
	e.volumetric_fog_emission = Color(0.02, 0.02, 0.02)
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.tonemap_white = 6.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.90
	e.adjustment_contrast = 1.14
	e.adjustment_brightness = 1.02
	we.environment = e
	world_env = we
	add_child(we)


func _new_level() -> void:
	if level != null:
		remove_child(level)
		level.queue_free()
	level = LevelBuilder.new()
	level.name = "Level"
	level.floor_index = GameState.floor_index
	add_child(level)
	for id in level.stations:
		var st: Interactable = level.stations[id]
		st.activated.connect(_on_station_activated)
	level.exit_door.activated.connect(_on_station_activated)
	_apply_floor_mood()


## Floor 1 is cold, floor 2 has gone sickly green, floor 3 runs on emergency red.
func _apply_floor_mood() -> void:
	if world_env == null or world_env.environment == null:
		return
	var e := world_env.environment
	match GameState.floor_index:
		1:
			e.ambient_light_color = Color(0.12, 0.2, 0.14)
			e.ambient_light_energy = 0.18
			e.fog_light_color = Color(0.05, 0.08, 0.05)
			e.fog_density = 0.038
			e.volumetric_fog_albedo = Color(0.28, 0.38, 0.28)
		2:
			e.ambient_light_color = Color(0.22, 0.09, 0.07)
			e.ambient_light_energy = 0.16
			e.fog_light_color = Color(0.1, 0.03, 0.02)
			e.fog_density = 0.055
			e.volumetric_fog_albedo = Color(0.38, 0.16, 0.12)
		_:
			e.ambient_light_color = Color(0.18, 0.17, 0.16)
			e.ambient_light_energy = 0.22
			e.fog_light_color = Color(0.07, 0.07, 0.08)
			e.fog_density = 0.028
			e.volumetric_fog_albedo = Color(0.42, 0.4, 0.38)


func _setup_menu_camera() -> void:
	menu_cam = Camera3D.new()
	menu_cam.name = "MenuCamera"
	menu_cam.fov = 56.0
	menu_cam.near = 0.08
	menu_cam.far = 120.0
	add_child(menu_cam)

	menu_spot = SpotLight3D.new()
	menu_spot.name = "MenuSpot"
	menu_spot.light_color = Color(1.0, 0.82, 0.68)
	menu_spot.light_energy = 6.5
	menu_spot.spot_range = 38.0
	menu_spot.spot_angle = 38.0
	menu_spot.shadow_enabled = true
	add_child(menu_spot)


func _show_menu_world(on: bool) -> void:
	if menu_cam == null or player == null:
		return
	if on:
		_menu_t = 0.0
		player.visible = false
		player.camera.current = false
		menu_cam.make_current()
		menu_spot.visible = true
		_update_menu_camera(0.0)
		if monster != null:
			monster.global_position = Vector3(28.0, 0.05, 16.5)
			monster.rotation.y = PI * 0.5
			monster.set_active(false)
	else:
		player.visible = true
		menu_spot.visible = false
		player.camera.make_current()


func _update_menu_camera(delta: float) -> void:
	if menu_cam == null:
		return
	_menu_t += delta
	var sway := sin(_menu_t * 0.18)
	var from := Vector3(6.2 + sway * 0.55, 1.58 + sin(_menu_t * 0.22) * 0.06, 16.55 + cos(_menu_t * 0.14) * 0.18)
	var look := Vector3(31.0, 1.22, 16.5)
	menu_cam.look_at_from_position(from, look, Vector3.UP)
	if menu_spot != null:
		menu_spot.look_at_from_position(from + Vector3(0.2, 0.35, 0), look, Vector3.UP)


func _setup_audio() -> void:
	ambience = _make_audio("ambient", true, -17.0)
	heartbeat = _make_audio("heartbeat", true, -45.0)
	scare = _make_audio("jumpscare", false, -3.0)
	chime = _make_audio("task_done", false, -9.0)
	escape_snd = _make_audio("escape", false, -6.0)
	chase_sting = _make_audio("chase_sting", false, -8.0)
	ambience.play()
	heartbeat.play()


## The moment it locks onto you.
func _on_started_chasing() -> void:
	if GameState.state == GameState.RunState.PLAYING:
		chase_sting.play()


func _make_audio(sound: String, loop: bool, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = sound
	p.stream = AssetUtil.load_wav(AssetUtil.audio_path(sound), loop)
	p.volume_db = db
	add_child(p)
	return p


func _place_actors() -> void:
	player.global_position = level.player_spawn()
	player.velocity = Vector3.ZERO
	if player.hidden_in_furniture:
		player.leave_hide_spot()
	player.rotation.y = level.player_yaw()
	player.reset_look()
	monster.global_position = level.enemy_spawn()
	monster.set_active(false)
	monster.state = Monster.St.PATROL


# ---------------------------------------------------------------- run loop

func _on_play() -> void:
	get_tree().paused = false
	GameState.reset_run()
	if monster != null:
		var old_monster: FloorMonster = monster
		monster = null
		remove_child(old_monster)
		old_monster.queue_free()
	_new_level()
	monster = FloorMonster.new()
	monster.name = "Monster"
	add_child(monster)
	monster.player = player
	monster.set_floor_variant(GameState.floor_index)
	monster.patrol_points = level.patrol_points
	monster.caught_player.connect(_on_monster_caught)
	monster.started_chasing.connect(_on_started_chasing)
	_place_actors()

	player.active = true
	player.stamina = Player.STAMINA_MAX
	player.battery = Player.BATTERY_MAX
	player.flashlight_on = true

	_busy = false
	_elapsed = 0.0
	_end_mode = ""
	_end_t = 0.0
	if end_light != null:
		end_light.visible = false
	ui.refresh_tasks()
	clear_messages()

	GameState.set_state(GameState.RunState.PLAYING)
	_show_menu_world(false)
	ui.show_game()
	ui.fade_to(0.0, 0.4)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	events.begin(player, level, monster)

	await get_tree().create_timer(0.6).timeout
	monster.set_active(true)
	ui.show_message("%s. Доделай здесь всё и найди выход. Оно уже ищет тебя." % GameState.floor_name(), 5.0)


func clear_messages() -> void:
	ui.clear_message()
	ui.update_catches(0)
	ui.set_danger(0.0)
	heartbeat.volume_db = -45.0


func _process(delta: float) -> void:
	if GameState.state == GameState.RunState.MENU:
		_update_menu_camera(delta)
		return
	if GameState.state == GameState.RunState.WON or GameState.state == GameState.RunState.LOST:
		_update_end_camera(delta)
		return
	if GameState.state != GameState.RunState.PLAYING:
		return
	if player == null or monster == null or ui == null:
		return
	_elapsed += delta
	# while the creature has hold of you the view is dragged onto its face
	if _grab and monster.model != null:
		player.force_look_at(monster.model.head_position(), 0.35)
	ui.update_from_player(player)
	var dist := player.global_position.distance_to(monster.global_position)
	var danger := clampf(inverse_lerp(26.0, 4.0, dist), 0.0, 1.0)
	if monster.is_chasing():
		danger = maxf(danger, 0.62)
	ui.set_danger(danger)
	if post_fx != null and post_fx.has_method("set_danger"):
		post_fx.call("set_danger", danger)
	heartbeat.volume_db = lerpf(-45.0, -9.0, danger)


func _on_station_activated(id: String) -> void:
	if id == "exit":
		if GameState.is_last_floor():
			_win()
		else:
			_climb_floor()
		return
	if GameState.is_task_done(id):
		return
	GameState.complete_task(id)
	chime.play()
	var st: Interactable = level.stations.get(id)
	if st != null:
		GameState.emit_noise(st.global_position, 26.0)
	var left := GameState.tasks_total() - GameState.tasks_done_count()
	if left > 0:
		ui.show_message("Готово. Осталось дел: %d" % left, 3.0)
	elif GameState.is_last_floor():
		ui.show_message("Всё сделано! БЕГИ К ВЫХОДУ В КОНЦЕ КОРИДОРА!", 6.0)
	else:
		ui.show_message("На этаже всё чисто. Выход открыт — наверх!", 6.0)


## Finished a floor: fade out, build the one above, drop the player into it.
## Caught count carries over — the creature does not forget.
func _climb_floor() -> void:
	if _busy or GameState.state != GameState.RunState.PLAYING:
		return
	_busy = true
	player.active = false
	monster.set_active(false)
	GameState.advance_floor()
	GameState.set_state(GameState.RunState.PLAYING)
	ui.fade_to(1.0, 0.55)
	await get_tree().create_timer(0.75).timeout

	if monster != null:
		var old_monster: FloorMonster = monster
		monster = null
		remove_child(old_monster)
		old_monster.queue_free()
	_new_level()
	monster = FloorMonster.new()
	monster.name = "Monster"
	add_child(monster)
	monster.player = player
	monster.set_floor_variant(GameState.floor_index)
	monster.patrol_points = level.patrol_points
	monster.caught_player.connect(_on_monster_caught)
	monster.started_chasing.connect(_on_started_chasing)
	_place_actors()
	events.begin(player, level, monster)
	ui.refresh_tasks()
	ui.clear_message()
	ui.fade_to(0.0, 0.6)

	player.active = true
	player.stamina = Player.STAMINA_MAX
	player.reset_look()
	ui.set_danger(0.0)
	heartbeat.volume_db = -45.0
	ui.show_message("%s. Снова найди все дела и выйди. Пойман: %d / %d" % [
		GameState.floor_name(), GameState.catches, GameState.MAX_CATCHES], 5.0)

	await get_tree().create_timer(0.9).timeout
	if GameState.state == GameState.RunState.PLAYING:
		monster.set_active(true)
	_busy = false


func _on_monster_caught() -> void:
	if _busy or GameState.state != GameState.RunState.PLAYING:
		return
	_busy = true
	monster.set_active(false)
	player.active = false
	player.reset_look()
	GameState.add_catch()
	ui.set_danger(1.0)

	# Stage the creature right in front of the camera, then let it lunge and
	# scream. The spot is snapped to walkable ground, so a grab in a corner does
	# not plant half the body inside the wall.
	var spot: Vector3 = monster.stage_spot_for(player, 1.75)
	monster.play_scream_at(spot, player)
	# from here the view is locked onto its face: the 3D body rushes the camera
	# and fills the frame, rather than the flat overlay carrying the scare
	_grab = true
	# slam the lens in on its face and drop the flashlight so it is lit rather
	# than blown out — this is what makes the grab a 3D scare instead of a decal
	player.set_fov_target(40.0)
	player.flashlight_scale = 0.3
	player.add_shake(0.15, 2.1)
	ui.flash_jumpscare(monster.floor_variant)
	scare.play()

	await get_tree().create_timer(2.25).timeout
	_grab = false
	player.set_fov_target(78.0)
	player.flashlight_scale = 1.0
	if GameState.state != GameState.RunState.PLAYING:
		_busy = false
		return
	if GameState.catches >= GameState.MAX_CATCHES:
		_lose()
	else:
		await _respawn()
	_busy = false


func _respawn() -> void:
	var spawn := level.safe_spawns[0]
	var best_d := -1.0
	for p in level.safe_spawns:
		var d := Vector3(p).distance_to(monster.global_position)
		if d > best_d:
			best_d = d
			spawn = p

	player.global_position = spawn
	player.velocity = Vector3.ZERO
	player.stamina = Player.STAMINA_MAX
	player.reset_look()

	var far := level.patrol_points[0]
	var far_d := -1.0
	for p in level.patrol_points:
		var d := Vector3(p).distance_to(spawn)
		if d > far_d:
			far_d = d
			far = p
	monster.teleport_to(far)

	ui.show_message("Ты вырвался из его рук... Пойман: %d / %d" % [GameState.catches, GameState.MAX_CATCHES], 4.0)
	ui.set_danger(0.0)
	player.active = true
	await get_tree().create_timer(1.4).timeout
	if GameState.state == GameState.RunState.PLAYING:
		monster.set_active(true)


func _win() -> void:
	if GameState.state != GameState.RunState.PLAYING:
		return
	player.active = false
	monster.set_active(false)
	escape_snd.play()
	GameState.set_state(GameState.RunState.WON)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.set_danger(0.0)
	ui.clear_message()

	# Live 3D ending: the camera sits outside the exit and slowly pulls back
	# while the door keeps glowing, so the win screen is a real shot, not a
	# black poster.
	var door: Vector3 = player.global_position
	if level != null and level.exit_door != null:
		door = level.exit_door.global_position
	var outward := Vector3(-sin(player.rotation.y), 0.0, -cos(player.rotation.y))
	if outward.length() < 0.01:
		outward = Vector3(0, 0, -1)
	outward = outward.normalized()
	_begin_end_shot("win", door + Vector3(0, 1.15, 0), door + Vector3(0, 1.15, 0), outward, Color(0.62, 0.76, 1.0))

	ui.show_end_screen(true, "ТЫ СБЕЖАЛ", "Ты выбежал в холодную ночь.\nДом отпустил тебя.", [
		{"label": "ВРЕМЯ", "value": _format_time(_elapsed)},
		{"label": "ЭТАЖЕЙ ПРОЙДЕНО", "value": "%d / %d" % [GameState.floor_index + 1, GameState.floor_count()]},
		{"label": "ДЕЛ ВЫПОЛНЕНО", "value": "%d / %d" % [GameState.tasks_done_count(), GameState.tasks_total()]},
		{"label": "ПОЙМАН", "value": "%d раз" % GameState.catches},
	])


func _lose() -> void:
	player.active = false
	monster.set_active(false)
	GameState.set_state(GameState.RunState.LOST)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.clear_message()

	# Live 3D ending: the lens circles the creature standing over you. It never
	# fades to a flat card, so the last thing on screen is still the world.
	var pivot: Vector3 = player.global_position
	var focus: Vector3 = player.global_position + Vector3(0, 1.5, 0)
	if monster != null and is_instance_valid(monster):
		pivot = monster.global_position
		if monster.model != null:
			focus = monster.model.head_position()
	_begin_end_shot("lose", pivot, focus, Vector3.ZERO, Color(1.0, 0.34, 0.28))

	ui.show_end_screen(false, "ОН НАШЁЛ ТЕБЯ", "Оно поймало тебя в третий раз.\nЗаброшка тебя не выпустила.", [
		{"label": "ПРОДЕРЖАЛСЯ", "value": _format_time(_elapsed)},
		{"label": "ЭТАЖ", "value": GameState.floor_name()},
		{"label": "ДЕЛ ВЫПОЛНЕНО", "value": "%d / %d" % [GameState.tasks_done_count(), GameState.tasks_total()]},
		{"label": "ПОЙМАН", "value": "%d раз" % GameState.catches},
	])


# ---------------------------------------------------------------- end shots
## Builds the one camera + key light the win and lose screens live on.

func _setup_end_camera() -> void:
	if end_cam == null:
		end_cam = Camera3D.new()
		end_cam.name = "EndCamera"
		end_cam.fov = 44.0
		end_cam.near = 0.06
		end_cam.far = 140.0
		add_child(end_cam)
	if end_light == null:
		var spot := SpotLight3D.new()
		spot.name = "EndLight"
		spot.light_energy = 5.2
		spot.spot_range = 34.0
		spot.spot_angle = 36.0
		spot.spot_angle_attenuation = 1.4
		spot.shadow_enabled = true
		add_child(spot)
		end_light = spot


## Hand the framebuffer to a scripted shot centred on `center`, looking at
## `focus`. For the win the camera drifts outward along `outward`; for the loss
## it orbits the pivot instead.
func _begin_end_shot(mode: String, center: Vector3, focus: Vector3, outward: Vector3, light_color: Color) -> void:
	_setup_end_camera()
	_grab = false
	_end_mode = mode
	_end_center = center
	_end_focus = focus
	_end_dir = outward
	_end_t = 0.0
	end_light.light_color = light_color
	end_light.visible = true
	if menu_spot != null:
		menu_spot.visible = false
	if player != null:
		player.camera.current = false
		player.reset_look()
		player.visible = mode == "win"
	end_cam.make_current()
	_update_end_camera(0.0)


func _update_end_camera(delta: float) -> void:
	if end_cam == null or _end_mode == "":
		return
	_end_t += delta
	var t := _end_t
	var from: Vector3
	var look: Vector3

	if _end_mode == "lose":
		var pivot := _end_center
		look = _end_focus
		if monster != null and is_instance_valid(monster):
			pivot = monster.global_position
			if monster.model != null:
				look = monster.model.head_position()
		# slow, terrible orbit around the thing standing over you
		var ang := 0.55 + t * 0.075
		var radius := 3.5 - minf(t, 6.0) * 0.06
		from = pivot + Vector3(cos(ang) * radius, 1.45 + sin(t * 0.4) * 0.05, sin(ang) * radius)
	else:
		look = _end_center
		var dir := _end_dir
		if dir.length() < 0.01:
			dir = Vector3(0, 0, -1)
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x)
		# hold on the corridor side of the door: that ground is always walkable,
		# so the shot cannot end up inside a wall
		var pull := 2.3 + minf(t, 9.0) * 0.22
		from = _end_focus - dir * pull + side * (0.3 + t * 0.05)
		from.y = _end_focus.y + 0.32 + sin(t * 0.5) * 0.05

	# keep the lens out of geometry: if the shot would sit in a wall, pull it in
	from = _push_out_of_walls(look, from)
	end_cam.look_at_from_position(from, look, Vector3.UP)
	if end_light != null:
		end_light.look_at_from_position(from + Vector3(0, 0.45, 0) + (look - from).normalized() * 0.4, look, Vector3.UP)


## Walks a ray from `look` to `want` and returns the closest usable camera spot,
## so an ending shot never ends up buried inside the level geometry.
func _push_out_of_walls(look: Vector3, want: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return want
	var skip: Array[RID] = []
	if player != null and is_instance_valid(player):
		skip.append(player.get_rid())
	if monster != null and is_instance_valid(monster):
		skip.append(monster.get_rid())
	var q := PhysicsRayQueryParameters3D.create(look, want, 1, skip)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return want
	var p: Vector3 = hit["position"]
	var away := p - look
	if away.length() < 0.4:
		return want
	return p - away.normalized() * 0.32


func _unhandled_input(event: InputEvent) -> void:
	# Always give the cursor back: the run is mouse-captured while playing.
	if event.is_action_pressed("ui_cancel") and GameState.state != GameState.RunState.PLAYING:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	@warning_ignore("integer_division")
	var minutes := total / 60
	return "%02d:%02d" % [minutes, total % 60]


func _quit() -> void:
	get_tree().quit()
