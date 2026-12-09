class_name HangingVictim
extends Node3D
## A person hung from a ceiling cable along facility walls.
## Visual only: no physics/colliders, so the player can freely walk past.
## Dead bodies hang motionless and sway gently. Dying bodies cling to life,
## breathing shallowly and convulsing intermittently.

@export var alive := false
@export var rng_seed := 1
@export var body_scale := 1.0

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _phase := 0.0
var _sway_x := 0.035
var _sway_z := 0.028
var _twitch_left := 0.0
var _twitch_amp := 0.0
var _next_twitch := 2.5
var _yaw := 0.0

var _neck: Node3D
var _head: Node3D
var _chest: Node3D
var _hips: Node3D
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []

var _rest_head := Vector3.ZERO
var _rest_chest := Vector3.ZERO
var _rest_shoulders: Array[Vector3] = []
var _rest_elbows: Array[Vector3] = []
var _rest_legs: Array[Vector3] = []
var _rest_knees: Array[Vector3] = []


func _ready() -> void:
	_rng.seed = rng_seed
	_phase = _rng.randf() * TAU
	_sway_x = _rng.randf_range(0.02, 0.045)
	_sway_z = _rng.randf_range(0.015, 0.035)
	_next_twitch = _rng.randf_range(2.0, 6.0)
	scale = Vector3.ONE * body_scale
	_build()
	_pose_limp()
	_store_rest()


func _process(delta: float) -> void:
	_t += delta
	# Subtle natural pendulum sway of the cable
	rotation.z = sin(_t * 0.62 + _phase) * _sway_x
	rotation.x = sin(_t * 0.47 + _phase * 0.7) * _sway_z

	if not alive:
		return

	# The dying ones slowly turn their faces toward you when you come close.
	var cam := get_viewport().get_camera_3d()
	var want_yaw := 0.0
	if cam != null and _neck != null:
		var d := _neck.to_local(cam.global_position)
		if Vector2(d.x, d.z).length() < 5.0:
			want_yaw = clampf(atan2(d.x, d.z), -1.0, 1.0)
	_yaw = lerpf(_yaw, want_yaw, clampf(delta * 1.2, 0.0, 1.0))

	# Shallow dying breath (continuous gentle chest movement)
	var breath := sin(_t * 1.8 + _phase) * 0.025
	_chest.scale = Vector3(1.0 + breath * 0.35, 1.0 + breath * 0.5, 1.0 + breath * 0.75)

	_next_twitch -= delta
	if _next_twitch <= 0.0 and _twitch_left <= 0.0:
		_twitch_amp = _rng.randf_range(0.18, 0.42)
		_twitch_left = _rng.randf_range(0.25, 0.75)
		_next_twitch = _rng.randf_range(3.0, 8.5)

	var twitch := 0.0
	if _twitch_left > 0.0:
		_twitch_left -= delta
		var decay := clampf(_twitch_left * 3.5, 0.0, 1.0)
		twitch = _twitch_amp * sin(_t * 22.0) * decay
		# Head pulls back slightly during a gasping spasm
		_head.rotation = _rest_head + Vector3(-0.14 * decay + twitch * 0.38, twitch * 0.22, twitch * 0.18)
		_chest.rotation = _rest_chest + Vector3(-0.06 * decay + twitch * 0.1, 0.0, twitch * 0.07)
	else:
		# Faint resting tremor / shiver
		var shiver := sin(_t * 20.0 + _phase) * 0.005
		_head.rotation = _rest_head + Vector3(breath * 0.08 + shiver, shiver * 0.5, breath * 0.05)
		_chest.rotation = _rest_chest + Vector3(breath * 0.05, 0.0, shiver * 0.4)

	_head.rotation.y += _yaw

	if _shoulders.size() >= 2:
		_shoulders[0].rotation = _rest_shoulders[0] + Vector3(0.0, 0.0, twitch * 0.55)
		_shoulders[1].rotation = _rest_shoulders[1] + Vector3(0.0, 0.0, -twitch * 0.5)
	if _elbows.size() >= 2:
		_elbows[0].rotation = _rest_elbows[0] + Vector3(twitch * 0.3, 0.0, twitch * 0.18)
		_elbows[1].rotation = _rest_elbows[1] + Vector3(twitch * 0.25, 0.0, -twitch * 0.18)
	if _legs.size() >= 2:
		_legs[0].rotation = _rest_legs[0] + Vector3(twitch * 0.32, 0.0, twitch * 0.14)
		_legs[1].rotation = _rest_legs[1] + Vector3(-twitch * 0.22, 0.0, -twitch * 0.1)
	if _knees.size() >= 2:
		_knees[0].rotation = _rest_knees[0] + Vector3(twitch * 0.45, 0.0, 0.0)
		_knees[1].rotation = _rest_knees[1] + Vector3(twitch * 0.35, 0.0, 0.0)


func _store_rest() -> void:
	_rest_head = _head.rotation
	_rest_chest = _chest.rotation
	_rest_shoulders.clear()
	for s in _shoulders:
		_rest_shoulders.append(s.rotation)
	_rest_elbows.clear()
	for e in _elbows:
		_rest_elbows.append(e.rotation)
	_rest_legs.clear()
	for l in _legs:
		_rest_legs.append(l.rotation)
	_rest_knees.clear()
	for k in _knees:
		_rest_knees.append(k.rotation)


func _pose_limp() -> void:
	var sag := _rng.randf_range(-0.16, 0.16)
	_head.rotation = Vector3(_rng.randf_range(0.38, 0.65), sag * 0.4, sag)
	_chest.rotation = Vector3(0.14, sag * 0.12, sag * 0.18)
	_hips.rotation = Vector3(0.08, 0.0, sag * 0.1)
	if _shoulders.size() >= 2:
		_shoulders[0].rotation = Vector3(0.18, 0.3, 1.0)
		_shoulders[1].rotation = Vector3(0.15, -0.25, -1.05)
	if _elbows.size() >= 2:
		_elbows[0].rotation = Vector3(0.32, 0.0, 0.22)
		_elbows[1].rotation = Vector3(0.26, 0.0, -0.2)
	if _legs.size() >= 2:
		_legs[0].rotation = Vector3(0.12, 0.06, 0.16)
		_legs[1].rotation = Vector3(0.16, -0.05, -0.12)
	if _knees.size() >= 2:
		_knees[0].rotation = Vector3(0.48, 0.0, 0.0)
		_knees[1].rotation = Vector3(0.38, 0.0, 0.0)


func _build() -> void:
	# Ashen desaturated skin for corpses; feverish pale bruised skin for dying
	var skin_color := Color(0.52, 0.45, 0.42) if not alive else Color(0.74, 0.58, 0.52)
	var mat_skin := _tri("res://assets/generated/monster_skin.png", 3.2,
		skin_color, 0.65,
		"res://assets/generated/monster_skin_nrm.png", 1.1,
		0.25 if alive else 0.0)

	var cloth_color := Color(0.24, 0.21, 0.20) if not alive else Color(0.34, 0.30, 0.28)
	var mat_cloth := _tri("res://assets/generated/dorm_bed_linen.png", 1.8,
		cloth_color, 0.92)

	var mat_hair := _solid(Color(0.08, 0.07, 0.06), 0.95)
	# matte, frayed rope: no metal anywhere on the body or its mounting
	var mat_cable := _solid(Color(0.17, 0.13, 0.09), 0.97)
	var mat_hook := _solid(Color(0.11, 0.085, 0.06), 0.97)
	var mat_blood := _solid(Color(0.20, 0.02, 0.02), 0.12, 0.1)

	var cable_len := _rng.randf_range(0.55, 0.95)

	# Rope knotted round a ceiling joist
	_add_taper(self, 0.09, 0.09, 0.02, Vector3(0, 0.01, 0), mat_hook)
	_add_sphere(self, 0.045, Vector3(0, -0.015, 0), mat_hook, Vector3(1.3, 0.6, 1.3))

	# Twisted rope
	_add_taper(self, 0.014, 0.012, cable_len, Vector3(0, -cable_len * 0.5, 0), mat_cable)

	# Neck joint attached to the cable
	_neck = _joint(self, "Neck", Vector3(0, -cable_len, 0))
	_add_taper(_neck, 0.04, 0.048, 0.12, Vector3(0, -0.05, 0), mat_skin)

	# Noose knot at the throat
	_add_taper(_neck, 0.022, 0.022, 0.04, Vector3(0, 0.01, 0), mat_hook)
	_add_taper(_neck, 0.012, 0.012, 0.15, Vector3(0, 0.02, 0), mat_cable)

	# Deep neck ligature bruising / gore
	_add_sphere(_neck, 0.056, Vector3(0, -0.02, 0), mat_blood, Vector3(1.2, 0.45, 0.8))

	# Head
	_head = _joint(_neck, "Head", Vector3(0, -0.13, 0))
	_add_sphere(_head, 0.108, Vector3(0, -0.02, 0.015), mat_skin, Vector3(0.92, 1.14, 1.02), true)
	# Facial profile: brow, nose, jaw
	_add_sphere(_head, 0.038, Vector3(0, -0.03, 0.105), mat_skin, Vector3(0.55, 0.7, 0.65)) # nose
	_add_sphere(_head, 0.055, Vector3(0, -0.11, 0.04), mat_skin, Vector3(0.85, 0.55, 0.7))  # chin / jaw
	# Disheveled hair hanging down
	_add_sphere(_head, 0.112, Vector3(0, 0.045, -0.015), mat_hair, Vector3(1.08, 0.75, 1.12))
	_add_taper(_head, 0.03, 0.015, 0.12, Vector3(0.04, 0.0, 0.08), mat_hair)
	_add_taper(_head, 0.028, 0.012, 0.11, Vector3(-0.04, -0.01, 0.075), mat_hair)

	# Sunken eye sockets
	_add_sphere(_head, 0.022, Vector3(-0.034, 0.012, 0.092), _solid(Color(0.04, 0.03, 0.03), 0.5))
	_add_sphere(_head, 0.022, Vector3(0.034, 0.012, 0.092), _solid(Color(0.04, 0.03, 0.03), 0.5))
	if alive:
		# Glassy faint glint in eyes of dying person
		_add_sphere(_head, 0.011, Vector3(-0.034, 0.012, 0.102), _solid(Color(0.6, 0.16, 0.12), 0.2))
		_add_sphere(_head, 0.011, Vector3(0.034, 0.012, 0.102), _solid(Color(0.6, 0.16, 0.12), 0.2))

	# Chest and torso
	_chest = _joint(_neck, "Chest", Vector3(0, -0.28, 0))
	_add_sphere(_chest, 0.165, Vector3(0, -0.02, 0.01), mat_cloth, Vector3(1.36, 1.56, 0.74), true)
	_add_sphere(_chest, 0.095, Vector3(0, 0.12, 0.0), mat_skin, Vector3(1.4, 0.7, 0.9))
	# Blood stains on tattered clothes
	_add_sphere(_chest, 0.065, Vector3(0.02, 0.04, 0.08), mat_blood, Vector3(0.9, 1.4, 0.3))

	# Hips
	_hips = _joint(_chest, "Hips", Vector3(0, -0.34, 0))
	_add_sphere(_hips, 0.145, Vector3(0, -0.04, 0), mat_cloth, Vector3(1.26, 0.96, 0.76))

	# Arms and legs
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		# Shoulder
		var sh := _joint(_chest, "Shoulder%d" % i, Vector3(0.185 * sgn, 0.08, 0))
		_shoulders.append(sh)
		_add_sphere(sh, 0.056, Vector3.ZERO, mat_skin)
		_add_taper(sh, 0.048, 0.036, 0.28, Vector3(0, -0.14, 0), mat_skin)

		# Elbow & Forearm
		var elbow := _joint(sh, "Elbow%d" % i, Vector3(0, -0.28, 0))
		_elbows.append(elbow)
		_add_sphere(elbow, 0.038, Vector3.ZERO, mat_skin)
		_add_taper(elbow, 0.034, 0.026, 0.26, Vector3(0, -0.13, 0), mat_skin)
		# Hand / limp fingers hanging downward
		_add_sphere(elbow, 0.034, Vector3(0, -0.27, 0.01), mat_skin, Vector3(0.85, 1.35, 0.55))
		for f in 4:
			_add_taper(elbow, 0.007, 0.004, 0.075 - float(f % 2) * 0.012, Vector3(-0.021 + float(f) * 0.014, -0.335, 0.012), mat_skin)

		# Leg / Thigh
		var leg := _joint(_hips, "Leg%d" % i, Vector3(0.075 * sgn, -0.06, 0))
		_legs.append(leg)
		_add_taper(leg, 0.072, 0.052, 0.38, Vector3(0, -0.19, 0), mat_cloth)

		# Knee & Shin
		var knee := _joint(leg, "Knee%d" % i, Vector3(0, -0.38, 0))
		_knees.append(knee)
		_add_sphere(knee, 0.048, Vector3.ZERO, mat_skin)
		_add_taper(knee, 0.046, 0.034, 0.36, Vector3(0, -0.18, 0), mat_skin)
		# Bare foot dangling limp
		_add_sphere(knee, 0.042, Vector3(0, -0.38, 0.04), mat_skin, Vector3(0.7, 0.55, 1.6))

	# Coagulated blood pool on the floor beneath the body
	var floor_dist := -3.44 / maxf(0.01, body_scale)
	var puddle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = _rng.randf_range(0.32, 0.52)
	cm.bottom_radius = cm.top_radius
	cm.height = 0.004
	cm.radial_segments = 14
	puddle.mesh = cm
	puddle.material_override = mat_blood
	puddle.position = Vector3(0, floor_dist, 0)
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puddle)


func _joint(parent: Node3D, jname: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = jname
	n.position = pos
	parent.add_child(n)
	return n


func _add_taper(parent: Node3D, top_r: float, bottom_r: float, length: float, pos: Vector3, mat: Material, shadow: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = length
	cm.radial_segments = 14
	cm.rings = 2
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, mesh_scale := Vector3.ONE, shadow: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 18
	sm.rings = 9
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = mesh_scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _tri(path: String, uv_scale: float, tint: Color, rough: float, normal_path := "", bump := 1.0, ss := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var tex := AssetUtil.load_texture(path)
	if tex != null:
		m.albedo_texture = tex
	if normal_path != "":
		var nrm := AssetUtil.load_texture(normal_path, false)
		if nrm != null:
			m.normal_enabled = true
			m.normal_texture = nrm
			m.normal_scale = bump
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.roughness = rough
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ss > 0.0:
		m.subsurf_scatter_enabled = true
		m.subsurf_scatter_strength = ss
		m.subsurf_scatter_skin_mode = true
	return m


func _solid(color: Color, rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m
