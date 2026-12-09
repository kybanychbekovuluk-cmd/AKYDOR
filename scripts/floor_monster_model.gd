class_name FloorMonsterModel
extends MonsterModel
## Overrides the primitive creature silhouette for floor-specific threats.

var variant: int = 0
var _variant_t: float = 0.0
var _wing_joints: Array[Node3D] = []
var _antennae: Array[Node3D] = []
var _halo: MeshInstance3D
var _halo_material: StandardMaterial3D

func _build() -> void:
	if variant == 0:
		super._build()
		return
	_build_variant_body()

func _build_variant_body() -> void:
	# Build a recognizable base creature with a floor-specific material and silhouette accents.
	super._build()
	if variant == 1:
		_add_floor_one_armor()
	elif variant == 2:
		_add_floor_two_spines()

func _add_floor_one_armor() -> void:
	# Слухач is a warped listening-machine: huge ear discs, ribbed auditory organs,
	# and a crown of twitching feelers replace the ordinary silhouette accents.
	for side in [-1.0, 1.0]:
		var ear_root: Node3D = _joint(_head, "EarRoot", Vector3(side * 0.18, 0.025, 0.02))
		_add_sphere(ear_root, 0.145, Vector3(side * 0.10, 0.01, 0.02), _mat_body, Vector3(1.0, 1.25, 0.34))
		_add_sphere(ear_root, 0.09, Vector3(side * 0.11, 0.01, -0.032), _mat_socket, Vector3(0.75, 1.0, 0.35))
		_add_sphere(ear_root, 0.05, Vector3(side * 0.11, 0.01, -0.06), _mat_teeth, Vector3(0.42, 0.8, 0.28))
		ear_root.rotation.z = side * -0.22
		_antennae.append(ear_root)
	for i in 5:
		var rib := _add_taper(_chest, 0.018, 0.012, 0.52, Vector3(-0.20 + float(i) * 0.10, -0.02, -0.20), _mat_teeth, Vector3(0.0, 0.0, 0.18 - float(i) * 0.09))
		rib.scale = Vector3(1.0, 1.0, 0.55)
	var brown := StandardMaterial3D.new()
	brown.albedo_color = Color(0.16, 0.11, 0.08)
	brown.roughness = 0.92
	for i in 5:
		var patch := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.30, 0.18, 0.035)
		patch.mesh = mesh
		patch.material_override = brown
		patch.position = Vector3(0.0, 0.28 - float(i) * 0.15, 0.205)
		_chest.add_child(patch)
	# Longer claws are the close-range signature of the first-floor stalker.
	for elbow in _elbows:
		var claw := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.005
		cone.bottom_radius = 0.045
		cone.height = 0.42
		claw.mesh = cone
		claw.material_override = brown
		claw.position = Vector3(0.0, -0.74, -0.06)
		claw.rotation.x = PI
		elbow.add_child(claw)

func animate(delta: float, move_speed: float, mode: int) -> void:
	super.animate(delta, move_speed, mode)
	_variant_t += delta
	if variant == 1:
		# Hearing-gait: the skull snaps toward echoes and the outer ears pulse.
		if _head != null:
			var snap: float = sin(_variant_t * 17.0) * 0.12 + sin(_variant_t * 3.0) * 0.06
			_head.rotation.z += snap
			_head.rotation.x += sin(_variant_t * 11.0) * 0.05
		for i in _antennae.size():
			_antennae[i].rotation.z = (-1.0 if i == 0 else 1.0) * (0.22 + sin(_variant_t * 8.0 + float(i)) * 0.25)
	elif variant == 2:
		# Morok glides with a slow sway; the crown and halo counter-rotate.
		if _hips != null:
			_hips.position.y += sin(_variant_t * 2.1) * 0.025
		if _spine != null:
			_spine.rotation.y += sin(_variant_t * 1.6) * 0.13
		for i in _wing_joints.size():
			_wing_joints[i].rotation.z = (-1.0 if i == 0 else 1.0) * (0.12 + sin(_variant_t * 2.8 + float(i)) * 0.12)
		if _halo != null:
			_halo.rotation.y += delta * 1.4
			_halo.position.y = 0.50 + sin(_variant_t * 3.0) * 0.035
		if _halo_material != null:
			_halo_material.emission_energy_multiplier = 2.0 + (sin(_variant_t * 8.0) + 1.0) * 1.2


func set_scream(t: float) -> void:
	match variant:
		1:
			_set_listener_scream(t)
		2:
			_set_morok_scream(t)
		_:
			super.set_scream(t)


func _set_listener_scream(t: float) -> void:
	var snap: float = clampf(t / 0.08, 0.0, 1.0)
	var recoil: float = clampf((t - 0.08) / 0.15, 0.0, 1.0)
	var hold: float = clampf((t - 0.23) / 0.77, 0.0, 1.0)
	_root.position.z = 0.18 * (1.0 - snap) - 0.18 * recoil
	_root.rotation.z = sin(t * 38.0) * hold * 0.17
	_root.rotation.y = sin(t * 31.0) * hold * 0.09
	_spine.rotation.x = 0.62 * snap - 0.10 * recoil
	_head.rotation.z = sin(t * 68.0) * 0.15 * hold
	_head.rotation.x = -0.45 * snap + sin(t * 47.0) * 0.08 * hold
	for i in 2:
		_shoulders[i].rotation.x = -1.8 * snap + 1.0 * recoil
		_elbows[i].rotation.x = 1.3 + 0.7 * recoil
	_jaw.rotation.x = -0.08 - 0.9 * recoil - sin(t * 40.0) * 0.07 * hold
	if _eye_light != null:
		_eye_light.light_energy = 0.3 + 1.2 * recoil


func _set_morok_scream(t: float) -> void:
	var rise: float = clampf(t / 0.20, 0.0, 1.0)
	var lunge: float = clampf((t - 0.20) / 0.12, 0.0, 1.0)
	var hold: float = clampf((t - 0.32) / 0.68, 0.0, 1.0)
	_root.position.y = 0.22 * rise - 0.08 * lunge
	_root.position.z = -0.55 * lunge
	_root.rotation.x = -0.12 * rise + 0.20 * lunge
	_root.rotation.z = sin(t * 32.0) * hold * 0.08
	_spine.rotation.x = -0.75 * rise - 0.42 * lunge
	_spine.rotation.z = sin(t * 21.0) * hold * 0.11
	_head.rotation.x = 0.42 * rise - 0.65 * lunge
	_head.rotation.y = sin(t * 27.0) * hold * 0.16
	_jaw.rotation.x = -0.15 - 1.30 * rise - 0.25 * lunge
	for i in 2:
		var sign: float = -1.0 if i == 0 else 1.0
		_shoulders[i].rotation.x = 1.9 * rise + 0.5 * lunge
		_shoulders[i].rotation.z = sign * (0.6 + 0.6 * lunge)
		_elbows[i].rotation.x = 1.2 + 0.7 * lunge
	for horn_root in _wing_joints:
		horn_root.rotation.z *= 1.0 + 0.05 * rise
	if _halo_material != null:
		_halo_material.emission_energy_multiplier = 7.0 + 4.0 * hold
	if _eye_light != null:
		_eye_light.light_energy = 2.0 + 3.0 * hold


func reset_pose() -> void:
	super.reset_pose()
	for joint in _antennae:
		joint.rotation = Vector3.ZERO
	for joint in _wing_joints:
		joint.rotation = Vector3.ZERO
	if _halo != null:
		_halo.rotation = Vector3(0.28, 0.0, 0.0)
		_halo.position.y = 0.50
	if _halo_material != null:
		_halo_material.emission_energy_multiplier = 3.0


func _add_floor_two_spines() -> void:
	# Морок has a crown of black branching horns and a hovering red halo.
	var horn_mat := StandardMaterial3D.new()
	horn_mat.albedo_color = Color(0.055, 0.025, 0.03)
	horn_mat.metallic = 0.18
	horn_mat.roughness = 0.42
	for side in [-1.0, 1.0]:
		var horn_root: Node3D = _joint(_head, "AntlerRoot", Vector3(side * 0.10, 0.13, 0.03))
		_add_taper(horn_root, 0.015, 0.052, 0.72, Vector3(side * 0.12, 0.29, 0.0), horn_mat, Vector3(0.0, 0.0, side * -0.25))
		_add_taper(horn_root, 0.009, 0.033, 0.42, Vector3(side * 0.27, 0.50, 0.0), horn_mat, Vector3(0.0, 0.0, side * -0.78))
		_add_taper(horn_root, 0.006, 0.022, 0.36, Vector3(side * 0.39, 0.68, 0.0), horn_mat, Vector3(0.0, 0.0, side * -0.32))
		_wing_joints.append(horn_root)
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.20
	halo_mesh.outer_radius = 0.27
	_halo = MeshInstance3D.new()
	_halo.name = "RedHalo"
	_halo.mesh = halo_mesh
	_halo.position = Vector3(0.0, 0.50, 0.0)
	_halo.rotation.x = 0.28
	_halo_material = StandardMaterial3D.new()
	_halo_material.albedo_color = Color(0.42, 0.015, 0.025)
	_halo_material.emission_enabled = true
	_halo_material.emission = Color(0.8, 0.015, 0.02)
	_halo_material.emission_energy_multiplier = 3.0
	_halo.material_override = _halo_material
	_head.add_child(_halo)
	# Override the default skin palette with a sickly translucent green for Morok.
	_mat_body.albedo_color = Color(0.20, 0.25, 0.18)
	_mat_body.emission_enabled = true
	_mat_body.emission = Color(0.06, 0.12, 0.035)
	_mat_body.emission_energy_multiplier = 0.8
	_mat_pale.albedo_color = Color(0.48, 0.52, 0.40)
	_mat_sclera.albedo_color = Color(0.92, 0.36, 0.08)
	_mat_sclera.emission = Color(0.95, 0.12, 0.015)
	_mat_sclera.emission_energy_multiplier = 1.5
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.68, 0.63, 0.54)
	bone.roughness = 0.85
	for i in 7:
		var spike := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.11
		cone.height = 0.48
		cone.radial_segments = 9
		spike.mesh = cone
		spike.material_override = bone
		spike.position = Vector3(0.0, 0.34 - float(i) * 0.11, 0.28)
		spike.rotation.x = -0.35
		_chest.add_child(spike)
	if _eye_light != null:
		_eye_light.light_color = Color(1.0, 0.015, 0.025)
		_eye_light.light_energy = 0.35
		_eye_light.omni_range = 5.0
