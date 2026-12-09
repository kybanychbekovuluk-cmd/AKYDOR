class_name MonsterModel
extends Node3D
## A grotesque, terrifying 3D creature assembled from hand-crafted anatomy.
## Long gaunt limbs, razor-like needle maw, weeping eye sockets, and dorsal spines.

enum Mode { IDLE, WALK, CHASE }

const HIP_Y := 1.28
const THIGH_LEN := 0.64
const SHIN_LEN := 0.59
const UPPER_ARM := 0.58
const FOREARM := 0.60
const STRIDE := 2.1
const EYE_ENERGY := 0.0

var _root: Node3D
var _hips: Node3D
var _spine: Node3D
var _chest: Node3D
var _neck: Node3D
var _head: Node3D
var _jaw: Node3D
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _eye_light: OmniLight3D

var _mat_pale: StandardMaterial3D
var _mat_body: StandardMaterial3D
var _mat_socket: StandardMaterial3D
var _mat_sclera: StandardMaterial3D
var _mat_pupil: StandardMaterial3D
var _mat_teeth: StandardMaterial3D
var _mat_claw: StandardMaterial3D
var _mat_gore: StandardMaterial3D
var _mat_bone: StandardMaterial3D

var _walk := 0.0
var _t := 0.0
var _amp := 0.0
var _lean := 0.0
var _crouch := 0.0
var _look := 0.0
var _look_cur := 0.0


func _ready() -> void:
	_build()


# ---------------------------------------------------------------- materials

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
	return m


func _solid(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


# ---------------------------------------------------------------- mesh helpers

func _joint(parent: Node3D, jname: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = jname
	n.position = pos
	parent.add_child(n)
	return n


func _add_taper(parent: Node3D, top_r: float, bottom_r: float, length: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = length
	cm.radial_segments = 10
	cm.rings = 2
	cm.cap_top = true
	cm.cap_bottom = true
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, mesh_scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = mesh_scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- build

func _build() -> void:
	# Terrifying, necrotic sickly skin with rotting discoloration
	_mat_pale = _tri("res://assets/generated/crawler_hide.png", 2.6, Color(0.70, 0.67, 0.63), 0.62,
		"res://assets/generated/crawler_hide_nrm.png", 1.4, 0.25)
	_mat_body = _tri("res://assets/generated/crawler_hide.png", 2.6, Color(0.25, 0.23, 0.25), 0.82,
		"res://assets/generated/crawler_hide_nrm.png", 1.1)
	_mat_socket = _solid(Color(0.015, 0.012, 0.015), 0.7)
	_mat_pupil = _solid(Color(0.02, 0.0, 0.0), 0.35)
	_mat_teeth = _solid(Color(0.92, 0.88, 0.72), 0.28)
	_mat_claw = _solid(Color(0.06, 0.05, 0.05), 0.22)
	_mat_gore = _solid(Color(0.18, 0.015, 0.015), 0.12)
	_mat_bone = _solid(Color(0.85, 0.82, 0.72), 0.45)

	# Spectral, unearthly cataract eyes that glow with faint malevolent luminescence
	_mat_sclera = StandardMaterial3D.new()
	_mat_sclera.albedo_color = Color(0.92, 0.45, 0.38)
	_mat_sclera.roughness = 0.18
	_mat_sclera.emission_enabled = true
	_mat_sclera.emission = Color(0.95, 0.25, 0.18)
	_mat_sclera.emission_energy_multiplier = 0.85

	_root = _joint(self, "Root", Vector3.ZERO)

	# ---- pelvis: heavy and hunched
	_hips = _joint(_root, "Hips", Vector3(0, HIP_Y, 0))
	var hips_mesh := _add_sphere(_hips, 0.185, Vector3(0, -0.01, 0), _mat_body, Vector3(1.15, 0.82, 0.95))
	hips_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add_sphere(_hips, 0.145, Vector3(0, -0.05, 0.055), _mat_body, Vector3(1.18, 0.88, 1.0))

	# ---- legs: thick, sinewy, ending in hooked talons
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		var leg := _joint(_hips, "Leg%d" % i, Vector3(0.155 * sgn, -0.02, 0))
		_legs.append(leg)
		_add_taper(leg, 0.125, 0.09, THIGH_LEN, Vector3(0, -THIGH_LEN * 0.5, 0), _mat_body)

		var knee := _joint(leg, "Knee%d" % i, Vector3(0, -THIGH_LEN, 0))
		_knees.append(knee)
		_add_sphere(knee, 0.090, Vector3(0, 0.005, -0.012), _mat_body, Vector3(1.0, 1.0, 1.15))
		# Jagged bone spur protruding from the kneecap
		_add_taper(knee, 0.006, 0.025, 0.16, Vector3(0, 0.02, -0.08), _mat_bone, Vector3(-0.4, 0, 0))

		_add_taper(knee, 0.086, 0.052, SHIN_LEN, Vector3(0, -SHIN_LEN * 0.5, 0), _mat_body)
		_add_sphere(knee, 0.076, Vector3(0, -SHIN_LEN * 0.40, 0.050), _mat_body, Vector3(0.84, 1.5, 0.9))

		# Ankle and splayed sickle-toed feet
		_add_sphere(knee, 0.055, Vector3(0, -SHIN_LEN + 0.02, 0), _mat_pale)
		_add_sphere(knee, 0.068, Vector3(0, -SHIN_LEN - 0.012, -0.085), _mat_pale, Vector3(1.15, 0.62, 2.25))
		for t in 4:
			var tx := -0.042 + t * 0.028
			_add_sphere(knee, 0.026, Vector3(tx, -SHIN_LEN - 0.038, -0.225), _mat_pale, Vector3(1.0, 0.75, 1.5))
			# Hooked black talons on each toe
			_add_taper(knee, 0.003, 0.014, 0.12, Vector3(tx, -SHIN_LEN - 0.052, -0.29), _mat_claw, Vector3(-0.6, 0, 0))

	# ---- torso: emaciated ribcage with sharp dorsal spines
	_spine = _joint(_hips, "Spine", Vector3(0, 0.22, 0))
	_add_sphere(_spine, 0.19, Vector3(0, 0.06, 0), _mat_body, Vector3(1.04, 1.42, 0.85))

	_chest = _joint(_spine, "Chest", Vector3(0, 0.32, 0))
	var chest_mesh := _add_sphere(_chest, 0.24, Vector3(0, 0.02, 0), _mat_body, Vector3(1.12, 1.22, 0.84))
	chest_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add_sphere(_chest, 0.225, Vector3(0, 0.24, 0), _mat_body, Vector3(1.52, 0.60, 0.86))

	# Jagged, protruding dorsal vertebra spines down the back
	for s in 7:
		var spine_y := 0.28 - s * 0.075
		var spine_len := 0.18 + float((4 - abs(s - 3))) * 0.04
		_add_taper(_chest, 0.005, 0.028, spine_len, Vector3(0, spine_y, 0.24), _mat_bone, Vector3(0.55, 0, 0))

	# Fractured bony ribs piercing outwards through necrotic skin
	for r in 5:
		var ry := 0.16 - r * 0.065
		_add_sphere(_chest, 0.11, Vector3(0, ry, -0.175), _mat_bone, Vector3(1.12, 0.18, 0.65))
		for side in [-1.0, 1.0]:
			_add_taper(_chest, 0.004, 0.016, 0.12, Vector3(side * 0.18, ry, -0.14), _mat_bone, Vector3(0, side * 0.4, side * 0.7))

	# Slashed sternum drenched in dark gore
	_add_sphere(_chest, 0.075, Vector3(0, 0.08, -0.19), _mat_gore, Vector3(0.35, 1.7, 0.4))

	# ---- arms: elongated, horrific arms reaching to the knees with serrated claws
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		var sh := _joint(_chest, "Shoulder%d" % i, Vector3(0.30 * sgn, 0.255, 0))
		_shoulders.append(sh)
		_add_sphere(sh, 0.115, Vector3(0, 0.02, 0), _mat_body, Vector3(1.18, 1.0, 1.0))
		_add_taper(sh, 0.10, 0.074, UPPER_ARM, Vector3(0, -UPPER_ARM * 0.5, 0), _mat_body)

		var elbow := _joint(sh, "Elbow%d" % i, Vector3(0, -UPPER_ARM, 0))
		_elbows.append(elbow)
		_add_sphere(elbow, 0.074, Vector3.ZERO, _mat_body)
		# Vicious bone elbow spur
		_add_taper(elbow, 0.004, 0.026, 0.18, Vector3(0, 0.04, 0.09), _mat_bone, Vector3(0.7, 0, 0))

		_add_taper(elbow, 0.071, 0.054, FOREARM, Vector3(0, -FOREARM * 0.5, 0), _mat_body)

		var hand := _joint(elbow, "Hand%d" % i, Vector3(0, -FOREARM, 0))
		_add_sphere(hand, 0.082, Vector3(0, -0.072, -0.012), _mat_pale, Vector3(1.2, 1.15, 0.62))

		# Elongated razor-sharp curved talons drenched in blood
		for f in 4:
			var fx := -0.055 + f * 0.036
			_add_taper(hand, 0.023, 0.016, 0.16, Vector3(fx, -0.19, -0.016), _mat_pale, Vector3(-0.16, 0, 0))
			_add_sphere(hand, 0.018, Vector3(fx, -0.275, -0.035), _mat_pale)
			# Long wicked sickle talon
			_add_taper(hand, 0.003, 0.016, 0.18, Vector3(fx, -0.37, -0.065), _mat_claw, Vector3(-0.52, 0, 0))
			_add_sphere(hand, 0.008, Vector3(fx, -0.45, -0.095), _mat_gore)
		_add_taper(hand, 0.027, 0.018, 0.14, Vector3(0.088, -0.11, 0.006), _mat_pale, Vector3(0, 0, 0.7))

	# ---- neck: stretched and corded
	_neck = _joint(_chest, "Neck", Vector3(0, 0.38, 0))
	_add_taper(_neck, 0.125, 0.115, 0.24, Vector3(0, 0.10, -0.006), _mat_body)
	_add_taper(_neck, 0.006, 0.024, 0.16, Vector3(0, 0.12, 0.11), _mat_bone, Vector3(0.5, 0, 0))

	# ---- head: grotesque flayed skull with predatory facial deformity
	_head = _joint(_neck, "Head", Vector3(0, 0.28, 0))
	var head_mesh := _add_sphere(_head, 0.17, Vector3(0, 0.06, 0.02), _mat_pale, Vector3(1.0, 1.25, 1.08))
	head_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_add_sphere(_head, 0.148, Vector3(0, -0.07, -0.015), _mat_pale, Vector3(0.98, 1.0, 1.0))

	# Heavy distorted brow ridge
	_add_sphere(_head, 0.088, Vector3(0, 0.14, -0.12), _mat_pale, Vector3(1.9, 0.65, 0.75))

	# Cavernous weeping eye sockets with glowing milky-cataract pupils
	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var ex := 0.084 * side
		_add_sphere(_head, 0.075, Vector3(ex, 0.035, -0.102), _mat_socket, Vector3(1.04, 1.15, 0.95))
		_add_sphere(_head, 0.064, Vector3(ex, 0.035, -0.112), _mat_sclera)
		_add_sphere(_head, 0.019, Vector3(ex, 0.035, -0.168), _mat_pupil)
		# Weeping dark tear streaks running down cheeks
		_add_taper(_head, 0.008, 0.004, 0.14, Vector3(ex, -0.04, -0.115), _mat_gore, Vector3(0.2, 0, side * 0.1))

	# Split, malformed nasal cavity
	_add_sphere(_head, 0.016, Vector3(-0.022, -0.055, -0.155), _mat_socket)
	_add_sphere(_head, 0.016, Vector3(0.022, -0.055, -0.155), _mat_socket)

	# ---- the maw: needle-like fangs and protruding canine tusks
	_add_sphere(_head, 0.12, Vector3(0, -0.095, -0.13), _mat_socket, Vector3(1.05, 0.5, 0.95))

	# Multiple interlocking needle fangs across upper jaw
	for t in 14:
		var ux := -0.085 + t * 0.013
		var tooth_len := 0.07 + float(t % 3) * 0.02
		_add_taper(_head, 0.014, 0.003, tooth_len, Vector3(ux, -0.075, -0.155), _mat_teeth, Vector3(PI, 0, (t - 7) * 0.03))

	# Protruding upper canine tusks
	for side in [-1.0, 1.0]:
		_add_taper(_head, 0.004, 0.022, 0.14, Vector3(side * 0.09, -0.09, -0.165), _mat_teeth, Vector3(PI + 0.3, 0, side * -0.2))

	# Lower Jaw
	_jaw = _joint(_head, "Jaw", Vector3(0, -0.13, 0.03))
	_add_sphere(_jaw, 0.135, Vector3(0, -0.018, -0.10), _mat_pale, Vector3(1.05, 0.62, 1.08))
	_add_sphere(_jaw, 0.11, Vector3(0, 0.035, -0.118), _mat_socket, Vector3(1.0, 0.55, 1.0))

	# Lower needle teeth
	for t in 14:
		var lx := -0.085 + t * 0.013
		var tooth_len := 0.07 + float((t + 1) % 3) * 0.02
		_add_taper(_jaw, 0.003, 0.014, tooth_len, Vector3(lx, 0.022, -0.168), _mat_teeth, Vector3(0, 0, (t - 7) * 0.03))

	# Protruding lower curved tusks
	for side in [-1.0, 1.0]:
		_add_taper(_jaw, 0.004, 0.022, 0.15, Vector3(side * 0.085, 0.04, -0.175), _mat_teeth, Vector3(-0.35, 0, side * 0.18))

	# Shredded flesh/tendon cords at the jaw hinges
	for side in [-1.0, 1.0]:
		_add_taper(_head, 0.009, 0.009, 0.12, Vector3(side * 0.11, -0.10, -0.06), _mat_gore, Vector3(0.2, 0, 0))

	# Internal eye glow light
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Color(1.0, 0.3, 0.2)
	_eye_light.light_energy = EYE_ENERGY
	_eye_light.omni_range = 2.4
	_eye_light.omni_attenuation = 2.4
	_eye_light.shadow_enabled = false
	_eye_light.position = Vector3(0, 0.04, -0.42)
	_head.add_child(_eye_light)


# ---------------------------------------------------------------- animation

func set_head_look(radians: float) -> void:
	_look = clampf(radians, -1.15, 1.15)


func animate(delta: float, move_speed: float, mode: int) -> void:
	if _root == null:
		return
	_t += delta

	var target_amp := 0.0
	var target_lean := 0.14
	var target_crouch := 0.07
	match mode:
		Mode.WALK:
			target_amp = 0.9
			target_lean = 0.22
			target_crouch = 0.03
		Mode.CHASE:
			target_amp = 1.25
			target_lean = 0.40
			target_crouch = 0.0

	var k := clampf(delta * 4.5, 0.0, 1.0)
	_amp = lerpf(_amp, target_amp, k)
	_lean = lerpf(_lean, target_lean, k)
	_crouch = lerpf(_crouch, target_crouch, k)
	_look_cur = lerpf(_look_cur, _look, clampf(delta * 5.0, 0.0, 1.0))

	if move_speed > 0.05:
		_walk += (move_speed * delta / STRIDE) * TAU
	else:
		_walk += delta * 0.9 # idle shuffle

	var s := sin(_walk)
	var c := cos(_walk)

	# ---- legs: the left one drags, so the gait always limps
	var amp_l := _amp * 0.7
	var amp_r := _amp
	_legs[0].rotation.x = s * 0.62 * amp_l
	_legs[1].rotation.x = -s * 0.62 * amp_r
	_legs[0].rotation.z = 0.06
	_legs[1].rotation.z = -0.06
	_knees[0].rotation.x = -maxf(0.0, -c) * 1.05 * amp_l - 0.06
	_knees[1].rotation.x = -maxf(0.0, c) * 1.2 * amp_r - 0.06

	# ---- arms swing opposite the legs; raised to claw forward when chasing
	var arm_base := 0.08
	var elbow_base := 0.3
	if mode == Mode.CHASE:
		arm_base = 0.95
		elbow_base = 1.0
	_shoulders[0].rotation.x = -s * 0.55 * _amp - arm_base
	_shoulders[1].rotation.x = s * 0.55 * _amp - arm_base
	_shoulders[0].rotation.z = -0.18
	_shoulders[1].rotation.z = 0.18
	_elbows[0].rotation.x = -maxf(0.0, s) * 0.45 * _amp - elbow_base
	_elbows[1].rotation.x = -maxf(0.0, -s) * 0.45 * _amp - elbow_base

	# ---- torso bounce and lean
	_root.position.y = -absf(s) * 0.065 * _amp - _crouch
	_spine.rotation.x = _lean + sin(_walk * 2.0) * 0.035 * _amp
	_spine.rotation.z = sin(_walk) * 0.045 * _amp
	_chest.rotation.y = -s * 0.07 * _amp

	# ---- head tracks the look angle, with a slight predatory bob
	_neck.rotation.x = -_lean * 0.65 + cos(_walk * 2.0) * 0.04 * _amp
	_head.rotation.y = _look_cur
	_head.rotation.x = sin(_t * 1.7) * 0.035

	# jaw hangs open slightly when stalking, snaps tighter during a limp step
	_jaw.rotation.x = -0.08 - maxf(0.0, s) * 0.12 * _amp


func set_scream(progress: float) -> void:
	if _root == null:
		return
	var p := clampf(progress, 0.0, 1.0)

	var ease_lunge := sin(p * PI * 0.5)
	_root.position.z = -ease_lunge * 0.55
	_root.position.y = -0.08 * ease_lunge
	_spine.rotation.x = 0.42 * ease_lunge
	_chest.rotation.x = 0.18 * ease_lunge

	# Maw tears open wide in a monstrous screech
	_jaw.rotation.x = -0.15 - 1.25 * ease_lunge

	# Head snaps forward and violently shivers
	_neck.rotation.x = -0.22 * ease_lunge
	_head.rotation.x = 0.18 * ease_lunge + sin(_t * 45.0) * 0.04
	_head.rotation.z = sin(_t * 38.0) * 0.06

	# Both arms raise and claw outward
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		_shoulders[i].rotation.x = -1.55 * ease_lunge
		_shoulders[i].rotation.z = 0.45 * sgn * ease_lunge
		_elbows[i].rotation.x = -0.85 * ease_lunge

	if _eye_light != null:
		_eye_light.light_energy = EYE_ENERGY + 1.8 * ease_lunge


## World position of the skull. Used to aim the scripted grab camera.
func head_position() -> Vector3:
	if _head == null:
		return global_position
	return _head.global_position


func reset_pose() -> void:
	_walk = 0.0
	_t = 0.0
	_amp = 0.0
	_lean = 0.0
	_crouch = 0.0
	_look = 0.0
	_look_cur = 0.0
	if _root != null:
		_root.position = Vector3.ZERO
	if _jaw != null:
		_jaw.rotation.x = -0.08
	if _eye_light != null:
		_eye_light.light_energy = EYE_ENERGY
