class_name CorridorGeometry
extends Node3D
## Builds one long corridor of an abandoned institution out of primitives at
## runtime. Forward is -Z, the floor is y = 0, and every number that matters is
## an @export so it can be tuned from the Inspector.
##
## Node layout produced here:
##   Shell/        floor, ceiling, walls, painted band
##   Collision/    box colliders for the player
##   Doors/        framed doorways with a hinged panel each
##   Lights/       CorridorLight fixtures
##   Wear/         stains, cracks, peeling paint, vents, pipes, puddles
##   Props/        chair, cart, gurney, crates
##   Litter/       MultiMesh papers and rubble (one draw call each)

@export_group("Size")
@export var corridor_length := 62.0
@export var corridor_width := 3.4
@export var corridor_height := 3.0
@export var wall_thickness := 0.3

@export_group("Look")
@export var rng_seed := 20261021
@export var light_spacing := 7.5

@export_group("The empty stretch")
## No doors and no props here on purpose: the corridor should feel too long.
@export var empty_start_z := -24.0
@export var empty_end_z := -40.0

@export_group("Textures")
@export var floor_texture := "res://assets/generated/floor_concrete.png"
@export var wall_texture := "res://assets/generated/wall_plaster.png"
@export var ceiling_texture := "res://assets/generated/ceiling_panel.png"
@export var door_texture := "res://assets/generated/door_wood.png"
@export var wood_texture := "res://assets/generated/dorm_wood_grain.png"

const DOOR_WIDTH := 1.0
const DOOR_HEIGHT := 2.25
const HangingVictimScript := preload("res://scripts/hanging_victim.gd")

var lights: Array[CorridorLight] = []
var door_pivots: Array[Node3D] = []
var vent_points: Array[Vector3] = []
var ceiling_points: Array[Vector3] = []
var silhouette_anchor := Vector3.ZERO
var shift_prop: Node3D = null

var _rng := RandomNumberGenerator.new()
var _half_w := 1.7
var _collision: StaticBody3D
var _mat_floor: StandardMaterial3D
var _mat_wall: StandardMaterial3D
var _mat_band: StandardMaterial3D
var _mat_ceil: StandardMaterial3D
var _mat_door: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_paper: StandardMaterial3D


func _ready() -> void:
	build()


func build() -> void:
	_rng.seed = rng_seed
	_half_w = corridor_width * 0.5
	_make_materials()
	_build_shell()
	_build_doors()
	_build_lights()
	_build_wear()
	_build_props()
	_build_litter()
	silhouette_anchor = Vector3(0.0, 0.0, -corridor_length + 4.5)


# ---------------------------------------------------------------- materials

func _textured(path: String, uv_scale: float, tint: Color, rough: float, normal_path: String = "", normal_scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if FileAccess.file_exists(path):
		var tex := AssetUtil.load_texture(path)
		if tex != null:
			m.albedo_texture = tex
	if normal_path != "" and FileAccess.file_exists(normal_path):
		var nrm := AssetUtil.load_texture(normal_path, false)
		if nrm != null:
			m.normal_enabled = true
			m.normal_texture = nrm
			m.normal_scale = normal_scale
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _solid(color: Color, rough: float = 0.92, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m


func _make_materials() -> void:
	_mat_floor = _textured(floor_texture, 0.45, Color(0.42, 0.41, 0.4), 0.78, "res://assets/generated/floor_concrete_nrm.png", 1.2)
	_mat_wall = _textured(wall_texture, 0.35, Color(0.52, 0.5, 0.46), 0.88, "res://assets/generated/wall_plaster_nrm.png", 1.0)
	_mat_band = _textured(wall_texture, 0.4, Color(0.28, 0.26, 0.24), 0.95, "res://assets/generated/wall_plaster_nrm.png", 0.6)
	_mat_ceil = _textured(ceiling_texture, 0.4, Color(0.34, 0.33, 0.32), 0.92, "res://assets/generated/ceiling_panel_nrm.png", 0.8)
	_mat_door = _textured(door_texture, 0.6, Color(0.34, 0.31, 0.27), 0.85, "res://assets/generated/door_wood_nrm.png", 1.0)
	_mat_wood = _textured(wood_texture, 1.1, Color(0.42, 0.34, 0.26), 0.85, "res://assets/generated/dorm_wood_grain_nrm.png", 0.9)
	_mat_metal = _solid(Color(0.28, 0.27, 0.26), 0.38, 0.82)
	_mat_metal.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_dark = _solid(Color(0.035, 0.035, 0.045), 1.0, 0.0)
	_mat_water = _solid(Color(0.02, 0.025, 0.03), 0.04, 0.1)
	_mat_water.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_paper = _solid(Color(0.55, 0.52, 0.46), 0.95, 0.0)


# ---------------------------------------------------------------- helpers

func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


func _cylinder(radius: float, height: float, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_collision(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	_collision.add_child(cs)


func _add_group(name_value: String) -> Node3D:
	var n := Node3D.new()
	n.name = name_value
	add_child(n)
	return n


## Random z that never lands inside the deliberately empty stretch.
func _random_z(margin: float = 2.0) -> float:
	for _i in 8:
		var z := _rng.randf_range(-corridor_length + margin, -margin)
		if z > empty_start_z or z < empty_end_z:
			return z
	return -3.0


# ---------------------------------------------------------------- shell

func _build_shell() -> void:
	var shell := _add_group("Shell")
	var cz := -corridor_length * 0.5
	var outer_w := corridor_width + wall_thickness * 2.0

	var floor_mi := _box(Vector3(outer_w, 0.2, corridor_length), Vector3(0, -0.1, cz), _mat_floor, shell)
	floor_mi.name = "Floor"
	var ceil_mi := _box(Vector3(outer_w, 0.2, corridor_length), Vector3(0, corridor_height + 0.1, cz), _mat_ceil, shell)
	ceil_mi.name = "Ceiling"
	var left := _box(Vector3(wall_thickness, corridor_height, corridor_length), Vector3(-_half_w - wall_thickness * 0.5, corridor_height * 0.5, cz), _mat_wall, shell)
	left.name = "WallLeft"
	var right := _box(Vector3(wall_thickness, corridor_height, corridor_length), Vector3(_half_w + wall_thickness * 0.5, corridor_height * 0.5, cz), _mat_wall, shell)
	right.name = "WallRight"
	var end_wall := _box(Vector3(outer_w, corridor_height, wall_thickness), Vector3(0, corridor_height * 0.5, -corridor_length - wall_thickness * 0.5), _mat_wall, shell)
	end_wall.name = "WallEnd"
	var back_wall := _box(Vector3(outer_w, corridor_height, wall_thickness), Vector3(0, corridor_height * 0.5, wall_thickness * 0.5), _mat_wall, shell)
	back_wall.name = "WallBack"

	# the painted lower band every old institution has
	for side in [-1.0, 1.0]:
		_box(Vector3(0.02, 1.05, corridor_length), Vector3(float(side) * (_half_w - 0.011), 0.52, cz), _mat_band, shell)

	_collision = StaticBody3D.new()
	_collision.name = "Collision"
	add_child(_collision)
	_add_collision(Vector3(outer_w, 0.2, corridor_length), Vector3(0, -0.1, cz))
	_add_collision(Vector3(outer_w, 0.2, corridor_length), Vector3(0, corridor_height + 0.1, cz))
	_add_collision(Vector3(wall_thickness, corridor_height, corridor_length), Vector3(-_half_w - wall_thickness * 0.5, corridor_height * 0.5, cz))
	_add_collision(Vector3(wall_thickness, corridor_height, corridor_length), Vector3(_half_w + wall_thickness * 0.5, corridor_height * 0.5, cz))
	_add_collision(Vector3(outer_w, corridor_height, wall_thickness), Vector3(0, corridor_height * 0.5, -corridor_length - wall_thickness * 0.5))
	_add_collision(Vector3(outer_w, corridor_height, wall_thickness), Vector3(0, corridor_height * 0.5, wall_thickness * 0.5))


# ---------------------------------------------------------------- doors

func _build_doors() -> void:
	var root := _add_group("Doors")
	# z, which wall (-1 left, +1 right). Nothing between -24 and -40.
	var plan: Array = [
		[-6.0, -1.0], [-13.0, 1.0], [-20.0, -1.0],
		[-46.0, 1.0], [-53.0, -1.0], [-58.0, 1.0],
	]
	for i in plan.size():
		_make_door(root, float(plan[i][0]), float(plan[i][1]), i)
	# one door is already standing ajar, so the corridor never reads as sealed
	if not door_pivots.is_empty():
		var first: Node3D = door_pivots[0]
		first.rotation.y = -0.3


func _make_door(parent: Node3D, z: float, side: float, index: int) -> void:
	var wall_x := side * _half_w

	var recess := _box(Vector3(0.04, DOOR_HEIGHT + 0.1, DOOR_WIDTH + 0.1),
		Vector3(wall_x - side * 0.02, (DOOR_HEIGHT + 0.1) * 0.5, z), _mat_dark, parent)
	recess.name = "Recess_%d" % index

	for dz in [-DOOR_WIDTH * 0.5 - 0.07, DOOR_WIDTH * 0.5 + 0.07]:
		_box(Vector3(0.1, DOOR_HEIGHT + 0.16, 0.14),
			Vector3(wall_x - side * 0.05, (DOOR_HEIGHT + 0.16) * 0.5, z + float(dz)), _mat_wood, parent)
	_box(Vector3(0.1, 0.14, DOOR_WIDTH + 0.28),
		Vector3(wall_x - side * 0.05, DOOR_HEIGHT + 0.07, z), _mat_wood, parent)

	var pivot := Node3D.new()
	pivot.name = "DoorPivot_%d" % index
	pivot.position = Vector3(wall_x - side * 0.09, 0.0, z - DOOR_WIDTH * 0.5)
	parent.add_child(pivot)

	var panel := _box(Vector3(0.06, DOOR_HEIGHT - 0.06, DOOR_WIDTH - 0.08),
		Vector3(0, (DOOR_HEIGHT - 0.06) * 0.5, DOOR_WIDTH * 0.5), _mat_door, pivot)
	panel.name = "Panel"
	var handle := _box(Vector3(0.05, 0.09, 0.2),
		Vector3(-side * 0.05, 1.02, DOOR_WIDTH * 0.85), _mat_metal, pivot)
	handle.name = "Handle"

	door_pivots.append(pivot)


# ---------------------------------------------------------------- lights

func _build_lights() -> void:
	var root := _add_group("Lights")
	var count := int((corridor_length - 5.0) / light_spacing)
	for i in count + 1:
		var z := -3.5 - float(i) * light_spacing
		if z < -corridor_length + 2.0:
			break
		var l := CorridorLight.new()
		l.name = "CeilingLight_%d" % i
		l.position = Vector3(0.0, corridor_height - 0.06, z)
		if i >= count - 1:
			l.mode = CorridorLight.Mode.DEAD
		elif i % 5 == 2:
			l.mode = CorridorLight.Mode.SLOW_FLICKER
		elif i % 7 == 4:
			l.mode = CorridorLight.Mode.FAST_FLICKER
		l.cast_shadow = (i == 0 or i == 2 or i == 5)
		if z < -40.0:
			l.light_energy = 0.7
			l.light_range = 4.2
		root.add_child(l)
		lights.append(l)
		ceiling_points.append(Vector3(0.0, corridor_height - 0.35, z))


# ---------------------------------------------------------------- wear

func _build_wear() -> void:
	var root := _add_group("Wear")

	# water stains and peeling paint, flat on the walls
	for _i in 16:
		var side := 1.0 if _rng.randf() > 0.5 else -1.0
		var z := _random_z(3.0)
		var h := _rng.randf_range(0.35, 1.5)
		var w := _rng.randf_range(0.5, 1.8)
		var y := _rng.randf_range(0.4, corridor_height - 0.6)
		var tint := Color(0.22, 0.2, 0.16) if _rng.randf() > 0.45 else Color(0.76, 0.76, 0.72)
		var mat := _solid(tint, 1.0, 0.0)
		_box(Vector3(0.012, h, w), Vector3(side * (_half_w - 0.016), y, z), mat, root)

	# a few long cracks
	for _i in 7:
		var side := 1.0 if _rng.randf() > 0.5 else -1.0
		var z := _random_z(3.0)
		var h := _rng.randf_range(1.0, 2.4)
		_box(Vector3(0.01, h, 0.03), Vector3(side * (_half_w - 0.018), _rng.randf_range(0.6, 2.2), z), _mat_dark, root)

	# people hung from cables instead of the old wall vents
	var hang_plan: Array = [
		[-9.0, -1.0, false], [-17.0, 1.0, true], [-31.0, -1.0, false],
		[-39.0, 1.0, true], [-48.0, -1.0, false], [-55.0, 1.0, false],
	]
	for i in hang_plan.size():
		var z: float = hang_plan[i][0]
		var side: float = hang_plan[i][1]
		var face := Vector3(side * (_half_w - 0.22), corridor_height - 0.06, z)
		var body = HangingVictimScript.new()
		body.name = "HangingVictim_%d" % i
		body.alive = bool(hang_plan[i][2])
		body.rng_seed = rng_seed + i * 13
		body.body_scale = 0.94 + float(i % 3) * 0.04
		body.position = face
		body.rotation.y = PI * 0.5 if side < 0.0 else -PI * 0.5
		root.add_child(body)
		vent_points.append(face + Vector3(side * -0.1, -0.4, 0.0))


	# two ceiling panels have come down; wires hang out of the holes
	for z in [-17.5, -37.0]:
		_box(Vector3(1.0, 0.08, 1.6), Vector3(_rng.randf_range(-0.4, 0.4), corridor_height - 0.02, float(z)), _mat_dark, root)
		for w in 3:
			var wire := _cylinder(0.012, _rng.randf_range(0.4, 0.9), Vector3(float(w) * 0.12 - 0.12, corridor_height - 0.42, float(z) + w * 0.14), _mat_dark, root)
			wire.rotation.x = _rng.randf_range(-0.4, 0.4)
			wire.rotation.z = _rng.randf_range(-0.3, 0.3)

	# puddles: dark and glossy, they catch the tube light
	for _i in 7:
		var z := _random_z(4.0)
		var puddle := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(_rng.randf_range(0.6, 2.0), _rng.randf_range(0.5, 1.4))
		puddle.mesh = pm
		puddle.material_override = _mat_water
		puddle.position = Vector3(_rng.randf_range(-_half_w + 0.5, _half_w - 0.5), 0.012, z)
		puddle.rotation.y = _rng.randf() * TAU
		puddle.name = "Puddle"
		root.add_child(puddle)


# ---------------------------------------------------------------- props

func _build_props() -> void:
	var root := _add_group("Props")

	# a chair that the events layer can knock over later
	shift_prop = _make_chair(root, Vector3(-1.05, 0.0, -21.2), 0.7)
	shift_prop.name = "ChairShiftable"
	_make_chair(root, Vector3(1.1, 0.0, -16.6), -1.2)
	_make_chair(root, Vector3(-1.15, 0.0, -10.2), 2.4)

	_make_cart(root, Vector3(1.05, 0.0, -44.8))
	_make_gurney(root, Vector3(-0.95, 0.0, -30.5), true)
	_make_gurney(root, Vector3(0.95, 0.0, -50.0), false)
	_make_crates(root, Vector3(-1.05, 0.0, -56.5))


func _make_chair(parent: Node3D, pos: Vector3, rot_y: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.rotation.y = rot_y
	parent.add_child(pivot)
	_box(Vector3(0.44, 0.05, 0.44), Vector3(0, 0.45, 0), _mat_wood, pivot)
	_box(Vector3(0.44, 0.5, 0.05), Vector3(0, 0.7, -0.2), _mat_wood, pivot)
	for sx in [-0.18, 0.18]:
		for sz in [-0.18, 0.18]:
			if sz < 0.0 and sx > 0.0:
				continue  # one leg is snapped off
			_box(Vector3(0.04, 0.45, 0.04), Vector3(sx, 0.22, sz), _mat_metal, pivot)
	return pivot


func _make_cart(parent: Node3D, pos: Vector3) -> void:
	var body := Node3D.new()
	body.position = pos
	body.rotation.y = 0.35
	parent.add_child(body)
	_box(Vector3(0.62, 0.05, 1.05), Vector3(0, 0.85, 0), _mat_metal, body)
	_box(Vector3(0.6, 0.05, 1.0), Vector3(0, 0.45, 0), _mat_metal, body)
	for yy in [0.45, 0.85]:
		_box(Vector3(0.62, 0.4, 0.03), Vector3(0, yy + 0.2, -0.5), _mat_metal, body)
	_box(Vector3(0.03, 0.9, 0.03), Vector3(-0.3, 0.45, 0.5), _mat_metal, body)
	_box(Vector3(0.03, 0.9, 0.03), Vector3(0.3, 0.45, 0.5), _mat_metal, body)
	for sx in [-0.26, 0.26]:
		for sz in [-0.44, 0.44]:
			var wheel := _cylinder(0.07, 0.05, Vector3(sx, 0.07, sz), _mat_dark, body)
			wheel.rotation.z = PI * 0.5
	_add_collision(Vector3(0.7, 1.0, 1.15), pos + Vector3(0, 0.5, 0))


func _make_gurney(parent: Node3D, pos: Vector3, tilted: bool) -> void:
	var body := Node3D.new()
	body.position = pos
	body.rotation.y = 1.9
	parent.add_child(body)
	_box(Vector3(0.75, 0.09, 1.95), Vector3(0, 0.68, 0), _mat_metal, body)
	_box(Vector3(0.68, 0.1, 1.7), Vector3(0, 0.76, 0), _solid(Color(0.4, 0.42, 0.42), 1.0), body)
	for sx in [-0.32, 0.32]:
		for sz in [-0.85, 0.85]:
			_box(Vector3(0.04, 0.42, 0.04), Vector3(sx, 0.44, sz), _mat_metal, body)
	for sz in [-0.85, 0.85]:
		_box(Vector3(0.7, 0.06, 0.06), Vector3(0, 0.62, sz), _mat_metal, body)
		for sx in [-0.32, 0.32]:
			var wheel := _cylinder(0.055, 0.04, Vector3(sx, 0.055, sz), _mat_dark, body)
			wheel.rotation.z = PI * 0.5
	if tilted:
		body.rotation.z = 0.06
	_add_collision(Vector3(0.85, 0.9, 2.0), pos + Vector3(0, 0.45, 0))


func _make_crates(parent: Node3D, pos: Vector3) -> void:
	var body := Node3D.new()
	body.position = pos
	body.rotation.y = -0.5
	parent.add_child(body)
	_box(Vector3(0.95, 0.85, 0.95), Vector3(0, 0.43, 0), _mat_wood, body)
	_box(Vector3(0.8, 0.6, 0.8), Vector3(0.12, 1.15, -0.06), _mat_wood, body).rotation.y = 0.4
	_box(Vector3(0.7, 0.05, 0.7), Vector3(-0.05, 0.88, 0.02), _mat_wood, body)
	_add_collision(Vector3(1.1, 1.5, 1.1), pos + Vector3(0, 0.75, 0))


# ---------------------------------------------------------------- litter

func _build_litter() -> void:
	var root := _add_group("Litter")

	var paper_mesh := BoxMesh.new()
	paper_mesh.size = Vector3(0.21, 0.004, 0.29)
	paper_mesh.material = _mat_paper
	var papers := _scatter(paper_mesh, 48, 0.005, 0.22)
	papers.name = "Papers"
	root.add_child(papers)

	var rubble_mesh := BoxMesh.new()
	rubble_mesh.size = Vector3(0.14, 0.1, 0.12)
	rubble_mesh.material = _solid(Color(0.34, 0.33, 0.31), 1.0)
	var rubble := _scatter(rubble_mesh, 70, 0.05, 0.1)
	rubble.name = "Rubble"
	root.add_child(rubble)


func _scatter(mesh: Mesh, count: int, y: float, y_jitter: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var x := _rng.randf_range(-_half_w + 0.35, _half_w - 0.35)
		var z := _random_z(2.0)
		var basis := Basis(Vector3.RIGHT, _rng.randf_range(0.0, 0.14))
		basis = basis.rotated(Vector3.UP, _rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, y + _rng.randf_range(0.0, y_jitter), z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi
