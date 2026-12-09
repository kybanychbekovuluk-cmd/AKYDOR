class_name LongNeckModel
extends FloorMonsterModel
## The creature's body: a baked GLB driven by one vertex shader.
##
## Its signature is the neck. It is a thin vertebrae tube that the shader
## stretches and bends: short and bowed when it idles, long and swaying when it
## patrols, and flung out toward you when it hunts. The skull rides on the end
## of it, so the head arrives well before the body does.
##
## If the GLB or the shader is missing (not imported yet, deleted, ...) this
## falls back to the old procedural body, so the game still runs.

const SHADER_PATH := "res://shaders/horror_flesh.gdshader"

## One entry per GLB. Numbers come from the bake (model space, metres, y up,
## the creature faces -Z). "scale" is the in-world size multiplier;
## "stretch_k" keeps the extended neck under the 2.8 m door lintels.
const RIGS: Array[Dictionary] = [
	{
		"path": "res://assets/models/horror_a.glb",
		"head": Vector3(0.029, 1.849, -0.236),
		"leg_x": -0.012, "hip_y": 0.98, "hip_z": 0.057, "torso_z": 0.002,
		"scale": 1.08, "stretch_k": 1.0,
	},
	{
		"path": "res://assets/models/horror_b.glb",
		"head": Vector3(0.010, 1.561, -0.175),
		"leg_x": -0.005, "hip_y": 0.86, "hip_z": -0.146, "torso_z": -0.139,
		"scale": 1.25, "stretch_k": 0.8,
	},
]

## Which body and palette each floor's creature wears.
## rig: index into RIGS. Colours are linear RGB multipliers on the baked colours.
const LOOKS: Array[Dictionary] = [
	{ # floor 1: the clawing six-armed one, ashen, eyes cold white-blue
		"rig": 0, "skin": Vector3(0.80, 0.76, 0.74), "cloth": Vector3(0.75, 0.75, 0.80),
		"eye": Vector3(0.70, 0.88, 1.00), "bio": Vector3(0.45, 0.85, 0.20),
		"rim": Vector3(0.08, 0.12, 0.20), "eye_energy": 3.2,
	},
	{ # floor 2: the hunched listener, bruised blue-grey, eyes sickly green
		"rig": 1, "skin": Vector3(0.70, 0.78, 0.72), "cloth": Vector3(0.55, 0.62, 0.70),
		"eye": Vector3(0.55, 1.00, 0.45), "bio": Vector3(0.80, 0.95, 0.25),
		"rim": Vector3(0.06, 0.16, 0.10), "eye_energy": 3.6,
	},
	{ # floor 3: the six-armed one again, flayed and red-lit, eyes burning
		"rig": 0, "skin": Vector3(1.00, 0.62, 0.58), "cloth": Vector3(0.55, 0.40, 0.42),
		"eye": Vector3(1.00, 0.10, 0.06), "bio": Vector3(1.00, 0.25, 0.10),
		"rim": Vector3(0.28, 0.05, 0.04), "eye_energy": 5.0,
	},
]

## True once the GLB body is in place. FloorMonster reads this to leave the
## model's scale alone (the size lives inside the rig).
var custom_body := false

var _pivot: Node3D            # hips: the whole body leans about this
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _rig: Dictionary = {}
var _look_def: Dictionary = {}
var _body_scale := 1.0

# animation state
var _stretch := 0.2
var _bend := 0.05
var _drop := 0.0
var _tilt := 0.05
var _sway := 0.03
var _arm := 0.5
var _snap := 0.0
var _snap_in := 3.0
var _blink := 0.0
var _blink_in := 4.0
var _eye_base := 3.0
var _head_off := Vector3.ZERO  # where the head centre sits right now, model space


func _build() -> void:
	if not _build_glb():
		custom_body = false
		super._build()


func _build_glb() -> bool:
	var look_i := clampi(variant, 0, LOOKS.size() - 1)
	_look_def = LOOKS[look_i]
	_rig = RIGS[int(_look_def["rig"])]

	if not ResourceLoader.exists(SHADER_PATH) or not ResourceLoader.exists(String(_rig["path"])):
		return false
	var shader: Shader = load(SHADER_PATH) as Shader
	var scene: PackedScene = load(String(_rig["path"])) as PackedScene
	if shader == null or scene == null:
		return false

	var inst: Node = scene.instantiate()
	var found: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null
	if not found.is_empty():
		mesh = (found[0] as MeshInstance3D).mesh
	inst.free()
	if mesh == null:
		return false

	_body_scale = float(_rig["scale"])
	var hip_y: float = float(_rig["hip_y"])

	_root = _joint(self, "Root", Vector3.ZERO)
	_hips = _joint(_root, "Hips", Vector3(0.0, hip_y * _body_scale, 0.0))
	_pivot = _hips

	_mat = ShaderMaterial.new()
	_mat.shader = shader
	var head: Vector3 = _rig["head"]
	_mat.set_shader_parameter("rig_head", Vector4(head.x, head.y, head.z, 0.0))
	_mat.set_shader_parameter("rig_body", Vector4(float(_rig["leg_x"]), hip_y, float(_rig["hip_z"]), float(_rig["torso_z"])))
	_mat.set_shader_parameter("skin_tint", _look_def["skin"])
	_mat.set_shader_parameter("cloth_tint", _look_def["cloth"])
	_mat.set_shader_parameter("eye_color", _look_def["eye"])
	_mat.set_shader_parameter("bio_color", _look_def["bio"])
	_mat.set_shader_parameter("rim_color", _look_def["rim"])
	_eye_base = float(_look_def["eye_energy"])
	_mat.set_shader_parameter("eye_energy", _eye_base)

	_mesh = MeshInstance3D.new()
	_mesh.name = "Body"
	_mesh.mesh = mesh
	_mesh.material_override = _mat
	_mesh.scale = Vector3.ONE * _body_scale
	_mesh.position = Vector3(0.0, -hip_y * _body_scale, 0.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# the shader moves vertices well outside the rest-pose bounds (neck, arms),
	# so never let the renderer cull the body by its rest AABB
	_mesh.custom_aabb = AABB(Vector3(-2.0, -0.5, -3.0), Vector3(4.0, 5.5, 5.0))
	_hips.add_child(_mesh)

	# a faint light that travels with the eyes and throws their colour on the walls
	_eye_light = OmniLight3D.new()
	_eye_light.name = "EyeGlow"
	_eye_light.light_color = Color(_look_def["eye"].x, _look_def["eye"].y, _look_def["eye"].z)
	_eye_light.light_energy = 0.35
	_eye_light.omni_range = 3.2
	_eye_light.omni_attenuation = 2.0
	_eye_light.shadow_enabled = false
	_mesh.add_child(_eye_light)

	custom_body = true
	_head_off = head
	_apply_neck(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	return true


# ---------------------------------------------------------------- shader feed

func _apply_neck(stretch_v: float, bend_v: float, drop_v: float, tilt_v: float, sway_v: float, look_v: float, leg_v: float) -> void:
	if _mat == null:
		return
	var k: float = float(_rig["stretch_k"])
	var head: Vector3 = _rig["head"]
	var s := stretch_v * k
	_mat.set_shader_parameter("stretch", s)
	_mat.set_shader_parameter("bend", bend_v)
	_mat.set_shader_parameter("drop_y", drop_v)
	_mat.set_shader_parameter("tilt", tilt_v)
	_mat.set_shader_parameter("sway", sway_v)
	_mat.set_shader_parameter("look_x", look_v)
	_mat.set_shader_parameter("leg_amp", leg_v)
	_mat.set_shader_parameter("walk_phase", _walk)
	_mat.set_shader_parameter("arm_amp", _arm)
	_head_off = Vector3(head.x - look_v, head.y + s - drop_v, head.z - bend_v)
	if _eye_light != null:
		_eye_light.position = _head_off + Vector3(0.0, 0.0, -0.2)


# ---------------------------------------------------------------- animation

func animate(delta: float, move_speed: float, mode: int) -> void:
	if not custom_body:
		super.animate(delta, move_speed, mode)
		return
	_t += delta

	var target_amp := 0.0
	var t_stretch := 0.20
	var t_bend := 0.05
	var t_drop := 0.0
	var t_tilt := 0.05
	var t_lean := 0.06
	var t_arm := 0.5
	match mode:
		Mode.WALK:
			target_amp = 0.9
			t_stretch = 0.45
			t_bend = 0.20
			t_tilt = 0.12
			t_lean = 0.12
			t_arm = 0.9
		Mode.CHASE:
			target_amp = 1.25
			t_stretch = 0.62
			t_bend = 0.60
			t_drop = 0.25
			t_tilt = 0.55
			t_lean = 0.30
			t_arm = 1.3

	var k := clampf(delta * 3.0, 0.0, 1.0)
	_amp = lerpf(_amp, target_amp, k)
	_lean = lerpf(_lean, t_lean, k)
	_stretch = lerpf(_stretch, t_stretch, k)
	_bend = lerpf(_bend, t_bend, k)
	_drop = lerpf(_drop, t_drop, k)
	_tilt = lerpf(_tilt, t_tilt, k)
	_arm = lerpf(_arm, t_arm, k)
	_look_cur = lerpf(_look_cur, _look, clampf(delta * 5.0, 0.0, 1.0))

	if move_speed > 0.05:
		_walk += (move_speed * delta / STRIDE) * TAU
	else:
		_walk += delta * 0.9

	# every few seconds the neck snaps, like something adjusting a bad joint
	_snap_in -= delta
	if _snap_in <= 0.0:
		_snap = 1.0
		_snap_in = randf_range(2.5, 7.0)
	_snap = maxf(0.0, _snap - delta * 3.2)

	# slow undulation: the neck is never still
	var undulate := sin(_t * 1.1) * 0.5 + sin(_t * 2.7 + 1.3) * 0.5
	var stretch_now := _stretch + undulate * 0.08 * (0.5 + _amp * 0.4) + _snap * 0.10
	var jitter := sin(_t * 41.0) * 0.012 * clampf(_amp - 0.9, 0.0, 1.0)
	var sway_now := 0.03 + 0.03 * _amp + _snap * 0.10 * sin(_t * 47.0) + jitter
	var look_x := clampf(_look_cur, -1.15, 1.15) * 0.35
	var tilt_now := _tilt + _snap * 0.18 * sin(_t * 33.0)

	# body: bob, lean forward about the hips, limp-sway
	_root.position = Vector3(0.0, -absf(sin(_walk)) * 0.05 * _amp * _body_scale - 0.03 * (1.0 - _amp), 0.0)
	_hips.rotation = Vector3(-_lean + sin(_walk * 2.0) * 0.025 * _amp, 0.0, sin(_walk) * 0.05 * _amp)

	_apply_neck(stretch_now, _bend, _drop, tilt_now, sway_now, look_x, _amp * 0.32)
	_update_eyes(delta, 1.0)


func set_scream(t: float) -> void:
	if not custom_body:
		super.set_scream(t)
		return
	var p := clampf(t, 0.0, 1.0)
	var e := sin(p * PI * 0.5)
	var hold := clampf((p - 0.25) / 0.75, 0.0, 1.0)
	var tm := Time.get_ticks_msec() * 0.001

	# it lunges, the neck whips out toward your face and the head drops level with it
	_root.position = Vector3(0.0, -0.08 * e, -0.35 * e)
	_hips.rotation = Vector3(-0.35 * e, sin(tm * 29.0) * 0.05 * hold, sin(tm * 37.0) * 0.08 * hold)
	_arm = lerpf(_arm, 2.0, 0.2)

	var shake := sin(tm * 47.0) * 0.04 * hold
	_apply_neck(lerpf(0.30, 0.50, e), 0.45 * e, 0.30 * e, 0.95 * e, shake, 0.0, 0.0)
	_update_eyes(0.016, 1.0 + 2.2 * e)
	if _eye_light != null:
		_eye_light.light_energy = 0.35 + 2.4 * e


func reset_pose() -> void:
	if not custom_body:
		super.reset_pose()
		return
	_walk = 0.0
	_t = 0.0
	_amp = 0.0
	_lean = 0.0
	_look = 0.0
	_look_cur = 0.0
	_stretch = 0.2
	_bend = 0.05
	_drop = 0.0
	_tilt = 0.05
	_arm = 0.5
	_snap = 0.0
	if _root != null:
		_root.position = Vector3.ZERO
	if _hips != null:
		_hips.rotation = Vector3.ZERO
	_apply_neck(0.2, 0.05, 0.0, 0.05, 0.03, 0.0, 0.0)
	_update_eyes(0.0, 1.0)
	if _eye_light != null:
		_eye_light.light_energy = 0.35


## World position of the skull, aimed at by the grab camera.
func head_position() -> Vector3:
	if not custom_body or _mesh == null:
		return super.head_position()
	return _mesh.to_global(_head_off)


## Eyes flicker and occasionally go dark for a heartbeat: it blinks, or something does.
func _update_eyes(delta: float, boost: float) -> void:
	if _mat == null:
		return
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.14
		_blink_in = randf_range(2.0, 6.5)
	_blink = maxf(0.0, _blink - delta)
	var flicker := 0.80 + 0.20 * sin(_t * 9.0)
	var open_k := 0.08 if _blink > 0.0 else 1.0
	_mat.set_shader_parameter("eye_energy", _eye_base * flicker * open_k * boost)
	_mat.set_shader_parameter("bio_energy", 1.2 * boost)
