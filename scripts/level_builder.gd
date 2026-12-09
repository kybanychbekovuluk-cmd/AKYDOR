class_name LevelBuilder
extends Node3D
## Builds the abandoned building out of boxes at runtime, then bakes a navmesh.

const WALL_H := 3.6
## Tall enough that the 2.7 m creature passes under the lintels.
const DOOR_H := 2.8
const WALL_T := 0.3

const BX0 := 1.0
const BX1 := 43.0
const BZ0 := 1.0
const BZ1 := 31.0

const PLAYER_SPAWN := Vector3(3.5, 0.05, 4.0)
const ENEMY_SPAWN := Vector3(40.0, 0.05, 28.0)
const EXIT_X := 22.0

## Where every chore lives in the unmirrored layout, and how it looks. Each floor
## spawns only the stations for the chores it asks for (GameState.active_tasks()).
const STATION_DEFS := {
	"bed": {
		"pos": Vector3(3.4, 0.0, 2.2), "size": Vector3(2.2, 0.5, 1.2),
		"color": Color(0.42, 0.4, 0.52), "glow": Color(0.5, 0.7, 1.0),
		"prompt": "Удерживай [E], чтобы собрать вещи с кровати", "hold": 3.0, "label": 1.6},
	"bed2": {
		"pos": Vector3(32.6, 0.0, 27.7), "size": Vector3(2.0, 0.5, 1.1),
		"color": Color(0.4, 0.42, 0.55), "glow": Color(0.5, 0.7, 1.0),
		"prompt": "Удерживай [E], чтобы собрать вещи с соседней кровати", "hold": 3.0, "label": 1.6},
	"dishes": {
		"pos": Vector3(28.2, 0.0, 9.6), "size": Vector3(1.1, 0.95, 1.2),
		"color": Color(0.62, 0.64, 0.66), "glow": Color(0.4, 0.8, 1.0),
		"prompt": "Удерживай [E], чтобы собрать посуду", "hold": 3.5, "label": 1.9},
	"trash": {
		"pos": Vector3(42.0, 0.0, 9.5), "size": Vector3(1.0, 1.0, 1.0),
		"color": Color(0.24, 0.28, 0.24), "glow": Color(0.45, 1.0, 0.5),
		"prompt": "Удерживай [E], чтобы собрать мусор", "hold": 2.5, "label": 1.9},
	"laundry": {
		"pos": Vector3(29.6, 0.0, 24.4), "size": Vector3(1.1, 1.1, 1.1),
		"color": Color(0.68, 0.7, 0.72), "glow": Color(0.9, 0.75, 0.4),
		"prompt": "Удерживай [E], чтобы вытащить бельё из машины", "hold": 4.0, "label": 2.0},
	"fold": {
		"pos": Vector3(36.0, 0.0, 20.4), "size": Vector3(1.6, 0.8, 1.0),
		"color": Color(0.55, 0.5, 0.6), "glow": Color(0.9, 0.75, 0.4),
		"prompt": "Удерживай [E], чтобы разобрать бельё", "hold": 3.5, "label": 1.8},
	"mop": {
		"pos": Vector3(4.4, 0.0, 24.4), "size": Vector3(1.0, 0.9, 1.0),
		"color": Color(0.5, 0.48, 0.3), "glow": Color(0.6, 1.0, 0.45),
		"prompt": "Удерживай [E], чтобы поднять хлам с пола", "hold": 4.0, "label": 1.9},
	"window": {
		"pos": Vector3(1.9, 0.0, 22.0), "size": Vector3(0.4, 1.6, 1.4),
		"color": Color(0.55, 0.62, 0.7), "glow": Color(0.65, 0.85, 1.0),
		"prompt": "Удерживай [E], чтобы заколотить окно", "hold": 3.0, "label": 2.0},
	"dust": {
		"pos": Vector3(15.6, 0.0, 11.6), "size": Vector3(0.9, 1.1, 0.6),
		"color": Color(0.5, 0.46, 0.4), "glow": Color(0.85, 0.8, 0.6),
		"prompt": "Удерживай [E], чтобы стереть пыль с полки", "hold": 2.5, "label": 1.9},
	"books": {
		"pos": Vector3(3.4, 0.0, 11.0), "size": Vector3(1.4, 0.7, 0.6),
		"color": Color(0.35, 0.3, 0.25), "glow": Color(0.8, 0.7, 0.45),
		"prompt": "Удерживай [E], чтобы разобрать книги", "hold": 3.0, "label": 1.7},
	"shower": {
		"pos": Vector3(40.0, 0.0, 1.9), "size": Vector3(0.6, 2.0, 0.6),
		"color": Color(0.6, 0.65, 0.68), "glow": Color(0.5, 0.9, 1.0),
		"prompt": "Удерживай [E], чтобы перекрыть воду", "hold": 4.5, "label": 2.3},
	"bulb": {
		"pos": Vector3(19.8, 0.0, 21.5), "size": Vector3(0.5, 1.0, 0.5),
		"color": Color(0.7, 0.68, 0.5), "glow": Color(1.0, 0.92, 0.5),
		"prompt": "Удерживай [E], чтобы сменить лампу", "hold": 3.0, "label": 1.8},
	"boxes": {
		"pos": Vector3(15.0, 0.0, 28.0), "size": Vector3(1.2, 1.1, 1.2),
		"color": Color(0.45, 0.36, 0.26), "glow": Color(0.9, 0.7, 0.4),
		"prompt": "Удерживай [E], чтобы разобрать коробки", "hold": 3.5, "label": 1.9},
}

## Preloaded rather than referenced by class_name so a fresh script does not
## have to wait for the editor's global class cache to catch up.
const PushDoorScript := preload("res://scripts/push_door.gd")
const HangingVictimScript := preload("res://scripts/hanging_victim.gd")

signal built

var nav_region: NavigationRegion3D
var stations: Dictionary = {}
var exit_door: Interactable
var patrol_points: PackedVector3Array = []
var safe_spawns: PackedVector3Array = []
var hide_spots: Array[Interactable] = []
## Real PushDoor leaves on this floor, so ambient events can slam one shut.
var room_doors: Array[Node3D] = []

## Which floor of the building this is (0-2). main sets it *before* adding the
## node to the tree. Floors flip handedness, move their doorways and their
## dividing walls, and get darker as you climb.
var floor_index: int = 0
var _mirror := false

# --- per-floor layout, set in _build() ---------------------------------
var _div_a := 7.5      # z of the north room dividers
var _div_b := 25.5     # z of the south room dividers
var _door_wa := 4.0    # west doorway in the horizontal corridor
var _door_wb := 6.0
var _door_ea := 33.0   # east doorway in the horizontal corridor
var _door_eb := 35.0
var _door_na := 3.5    # north doorway in the vertical corridor
var _door_nb := 5.5
var _door_sa := 27.0   # south doorway in the vertical corridor
var _door_sb := 29.0

var _mat_floor: StandardMaterial3D
var _mat_wall: StandardMaterial3D
var _mat_ceil: StandardMaterial3D
var _mat_door: StandardMaterial3D
var _mat_fixture: StandardMaterial3D
var _mat_blood: StandardMaterial3D
var _mat_poster: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_linen: StandardMaterial3D
var _mat_tile: StandardMaterial3D

var _lights: Array[OmniLight3D] = []
var _light_base: PackedFloat32Array = []
var _light_phase: PackedFloat32Array = []
var _light_flickers: Array[bool] = []
var _disturb: PackedFloat32Array = []
var _t := 0.0


func _ready() -> void:
	_build()
	built.emit()


func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		if not is_instance_valid(_lights[i]):
			continue
		var base: float = _light_base[i]
		if _light_flickers[i]:
			var ph: float = _light_phase[i]
			var f := 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 8.5 + ph))
			if fmod(_t * 1.7 + ph, 3.0) < 0.14:
				f *= 0.12
			_lights[i].light_energy = base * f
		else:
			_lights[i].light_energy = base * (0.94 + 0.06 * sin(_t * 1.3 + _light_phase[i]))
		# a disturbance (the ambient events) makes the tube gutter on top of
		# whatever it was already doing
		if i < _disturb.size() and _disturb[i] > 0.0:
			_disturb[i] = maxf(0.0, _disturb[i] - delta)
			var k := 0.5 + 0.5 * sin(_t * 38.0 + _light_phase[i] * 3.0)
			if k < 0.42:
				k = 0.06
			_lights[i].light_energy *= k


# ---------------------------------------------------------------- build

func _build() -> void:
	# Each floor is a different night: 0 is the plan you know, 1 is its mirror
	# image, 2 has had its dividing walls and doorways moved.
	match floor_index:
		1:
			_mirror = true
			_div_a = 8.5
			_div_b = 25.5
			_door_wa = 5.0
			_door_wb = 7.0
			_door_ea = 32.0
			_door_eb = 34.0
		2:
			_mirror = false
			_div_a = 6.5
			_div_b = 26.5
			_door_wa = 11.0
			_door_wb = 13.0
			_door_ea = 28.0
			_door_eb = 30.0
			# The third-floor start room opens directly into the spine corridor;
			# the previous doorway was several metres north of the player and
			# sealed them inside the room.
			_door_na = 3.5
			_door_nb = 5.5
			# The far rooms (Склад, дальняя спальня) start past _div_b, so this
			# doorway must stay inside them. At 22-24 it opened into the common
			# room instead and left both far rooms sealed with their tasks in them.
			_door_sa = 27.5
			_door_sb = 29.5

	_make_materials()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	_build_shell()
	_build_walls()
	_build_lights()
	_build_props()
	_build_details()
	_build_stations()
	_build_hide_spots()
	_build_stairwell()
	_build_exit()
	_build_points()
	_bake_navmesh()
	# Doors go in after the bake on purpose: the navmesh must treat every
	# doorway as open, or a shut door would wall a room off from the creature.
	_build_room_doors()


func _make_materials() -> void:
	_mat_floor = _triplanar(AssetUtil.load_texture("res://assets/generated/floor_concrete.png"), 0.5, Color(0.58, 0.57, 0.55), 0.78, AssetUtil.load_texture("res://assets/generated/floor_concrete_nrm.png"), 1.2)
	_mat_wall = _triplanar(AssetUtil.load_texture("res://assets/generated/wall_plaster.png"), 0.42, Color(0.68, 0.66, 0.62), 0.88, AssetUtil.load_texture("res://assets/generated/wall_plaster_nrm.png"), 1.0)
	_mat_ceil = _triplanar(AssetUtil.load_texture("res://assets/generated/ceiling_panel.png"), 0.5, Color(0.48, 0.47, 0.45), 0.92, AssetUtil.load_texture("res://assets/generated/ceiling_panel_nrm.png"), 0.8)

	_mat_door = StandardMaterial3D.new()
	_mat_door.albedo_texture = AssetUtil.load_texture("res://assets/generated/door_wood.png", false)
	var door_nrm := AssetUtil.load_texture("res://assets/generated/door_wood_nrm.png", false)
	if door_nrm != null:
		_mat_door.normal_enabled = true
		_mat_door.normal_texture = door_nrm
		_mat_door.normal_scale = 1.0
	_mat_door.albedo_color = Color(1, 1, 1)
	_mat_door.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat_door.alpha_scissor_threshold = 0.4
	_mat_door.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_door.roughness = 0.9
	_mat_door.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_fixture = StandardMaterial3D.new()
	_mat_fixture.albedo_color = Color(0.9, 0.92, 0.9)
	_mat_fixture.emission_enabled = true
	_mat_fixture.emission = Color(0.75, 0.82, 0.9)
	_mat_fixture.emission_energy_multiplier = 1.4
	_mat_fixture.roughness = 0.3

	_mat_blood = _decal_mat("res://assets/generated/blood_decal.png")
	_mat_blood.roughness = 0.15
	_mat_poster = _decal_mat("res://assets/generated/poster_sheet.png")

	_mat_wood = _triplanar(AssetUtil.load_texture("res://assets/generated/dorm_wood_grain.png"), 0.7, Color(0.62, 0.52, 0.42), 0.82, AssetUtil.load_texture("res://assets/generated/dorm_wood_grain_nrm.png"), 0.9)
	_mat_linen = _triplanar(AssetUtil.load_texture("res://assets/generated/dorm_bed_linen.png"), 1.3, Color(0.78, 0.74, 0.68), 0.9)
	_mat_tile = _triplanar(AssetUtil.load_texture("res://assets/generated/bathroom_tile.png"), 1.0, Color(0.72, 0.74, 0.72), 0.35, AssetUtil.load_texture("res://assets/generated/bathroom_tile_nrm.png"), 1.4)
	_mat_metal = StandardMaterial3D.new()
	_mat_metal.albedo_color = Color(0.38, 0.37, 0.36)
	_mat_metal.roughness = 0.38
	_mat_metal.metallic = 0.86
	_mat_metal.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_metal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _decal_mat(path: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = AssetUtil.load_texture(path, false)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	return m


## Flat quad pressed against a surface: blood, posters, fake doors.
func _decal(path: String, pos: Vector3, quad_size: Vector2, rot_deg: Vector3) -> MeshInstance3D:
	var mat: StandardMaterial3D = _mat_door
	if path.contains("poster"):
		mat = _mat_poster
	elif path.contains("blood"):
		mat = _mat_blood
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = quad_size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = Vector3(_m(pos.x), pos.y, pos.z)
	mi.rotation_degrees = _mrot(rot_deg)
	nav_region.add_child(mi)
	return mi


## Non-essential dressing: hanging bodies, blood, posters, scattered junk.
func _build_details() -> void:
	_build_hanging_victims()

	# No painted-on doors any more: the walls carry what happened here instead.
	# Furrows clawed through the plaster, a body dragged along the floor, and the
	# handprints of somebody small who was walked down this corridor.
	var scratch_mat := _solid(Color(0.31, 0.07, 0.05))
	var drag_mat := _solid(Color(0.10, 0.025, 0.02))
	for run in SCRATCH_RUNS:
		var centre: Vector3 = run[0]
		var yaw: float = run[1]
		var tangent := _wall_tangent(yaw)
		for i in 4:
			var length := 1.15 - float(i) * 0.16
			var mi := _box(Vector3(0.025, 0.045, length), centre, scratch_mat, false)
			mi.position += tangent * (-0.24 + float(i) * 0.17) + Vector3(0.0, 0.1 - float(i) * 0.05, 0.0)
			mi.rotation_degrees = _mrot(Vector3(0.0, yaw, 8.0 + float(i) * 5.0))

	# Something was pulled out of the north-west room and down into the corridor.
	_box(Vector3(0.55, 0.012, 4.6), Vector3(4.6, 0.012, 9.6), drag_mat, false)
	_decal("res://assets/generated/blood_decal.png", Vector3(3.4, 0.03, 8.9), Vector2(2.6, 2.6), Vector3(-90, 0, 0))

	# Small handprints, at the height of a child, in a line along the west wall.
	for i in 7:
		_decal("res://assets/generated/blood_decal.png",
			Vector3(19.22, 1.02 + float(i % 2) * 0.06, 6.4 + float(i) * 0.55),
			Vector2(0.19, 0.24), Vector3(0, 90, 0))

	# A gurney shoved aside and abandoned mid-corridor, wheels still turned in.
	var gurney_mat := _solid(Color(0.34, 0.36, 0.38))
	var gurney_frame := _solid(Color(0.22, 0.23, 0.25))
	_box(Vector3(1.35, 0.09, 2.05), Vector3(21.4, 0.92, 24.4), gurney_mat, true)
	_box(Vector3(0.10, 0.86, 1.90), Vector3(20.8, 0.45, 24.4), gurney_frame, false)
	_box(Vector3(0.10, 0.86, 1.90), Vector3(22.0, 0.45, 24.4), gurney_frame, false)
	for wheel in [Vector3(20.8, 0.10, 23.6), Vector3(22.0, 0.10, 23.6), Vector3(20.8, 0.10, 25.2), Vector3(22.0, 0.10, 25.2)]:
		var w := _box(Vector3(0.16, 0.20, 0.16), wheel, _mat_metal, false)
		w.rotation_degrees = _mrot(Vector3(0.0, 18.0, 0.0))
	# the strap left hanging off the side
	_box(Vector3(0.06, 0.55, 0.10), Vector3(21.9, 0.62, 23.5), _solid(Color(0.16, 0.14, 0.13)), false)

	# A bare mattress on the floor of the common room, dark where a body lay.
	_box(Vector3(1.05, 0.16, 2.0), Vector3(7.6, 0.08, 20.4), _mat_linen, true)
	_decal("res://assets/generated/blood_decal.png", Vector3(7.6, 0.17, 20.5), Vector2(1.9, 1.2), Vector3(-90, 0, 0))

	# blood on the floor...
	var floor_blood: Array = [
		[Vector3(21.5, 0.02, 8.5), 2.4],
		[Vector3(21.5, 0.02, 26.5), 2.8],
		[Vector3(8.0, 0.02, 16.5), 2.2],
		[Vector3(35.0, 0.02, 16.5), 2.0],
		[Vector3(12.0, 0.02, 5.5), 1.7],
		[Vector3(38.0, 0.02, 22.5), 2.3],
		[Vector3(5.0, 0.02, 16.5), 1.9],
	]
	for b in floor_blood:
		var s: float = b[1]
		_decal("res://assets/generated/blood_decal.png", b[0], Vector2(s, s), Vector3(-90, 0, 0))

	# ...and up the walls
	var wall_blood: Array = [
		[Vector3(19.22, 1.55, 12.0), Vector3(0, 90, 0)],
		[Vector3(23.78, 1.35, 24.0), Vector3(0, -90, 0)],
		[Vector3(10.0, 1.5, 14.22), Vector3(0, 0, 0)],
	]
	for b in wall_blood:
		_decal("res://assets/generated/blood_decal.png", b[0], Vector2(1.6, 1.6), b[1])

	# the dormitory rules, with things added in pencil
	var posters: Array = [
		[Vector3(19.22, 1.75, 7.0), Vector3(0, 90, 0)],
		[Vector3(23.78, 1.75, 20.0), Vector3(0, -90, 0)],
		[Vector3(9.0, 1.75, 14.22), Vector3(0, 0, 0)],
		[Vector3(36.0, 1.75, 18.78), Vector3(0, 180, 0)],
		[Vector3(18.78, 1.75, 26.0), Vector3(0, -90, 0)],
	]
	for p in posters:
		_decal("res://assets/generated/poster_sheet.png", p[0], Vector2(0.62, 0.93), p[1])

	# scattered junk: crates knocked over, boxes nobody cleared away
	var junk_mat := _solid(Color(0.22, 0.2, 0.18))
	var junk: Array = [
		[Vector3(26.5, 0.25, 12.5), Vector3(0.9, 0.5, 0.9), Vector3(0.2, 0.4, 0.1)],
		[Vector3(30.0, 0.22, 10.0), Vector3(0.7, 0.44, 0.7), Vector3(0.0, 1.1, 0.3)],
		[Vector3(41.0, 0.25, 20.5), Vector3(0.9, 0.5, 0.9), Vector3(0.3, 0.2, 0.0)],
		[Vector3(6.0, 0.22, 20.5), Vector3(0.8, 0.44, 0.8), Vector3(0.0, 0.7, 0.2)],
		[Vector3(3.0, 0.25, 9.5), Vector3(0.9, 0.5, 0.9), Vector3(0.1, 0.0, 0.4)],
		[Vector3(16.0, 0.2, 27.5), Vector3(0.7, 0.4, 0.7), Vector3(0.0, 0.9, 0.0)],
		[Vector3(39.0, 0.22, 27.0), Vector3(0.8, 0.44, 0.8), Vector3(0.2, 0.5, 0.1)],
		[Vector3(20.0, 0.18, 13.0), Vector3(0.6, 0.36, 0.6), Vector3(0.0, 0.3, 0.2)],
	]
	for j in junk:
		var mi := _box(j[1], j[0], junk_mat, true)
		var tilt: Vector3 = j[2]
		mi.rotation = _mrot(tilt)


func _triplanar(tex: Texture2D, uv_scale: float, tint: Color, rough: float = 0.9, normal_tex: Texture2D = null, normal_scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if tex != null:
		m.albedo_texture = tex
	if normal_tex != null:
		m.normal_enabled = true
		m.normal_texture = normal_tex
		m.normal_scale = normal_scale
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.roughness = rough
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## People hung from cables along the corridor walls. Visual only.
func _build_hanging_victims() -> void:
	# (x, z, wall_yaw_deg, alive). Hung tight to the plaster so they never
	# occupy the walkable centre of a hall.
	var plan: Array = [
		[19.48, 8.2, 90.0, false],
		[19.48, 21.4, 90.0, true],
		[19.48, 26.2, 90.0, false],
		[23.52, 6.4, -90.0, false],
		[23.52, 11.6, -90.0, true],
		[23.52, 24.6, -90.0, false],
		[8.4, 14.48, 0.0, true],
		[31.6, 14.48, 0.0, false],
		[11.2, 18.52, 180.0, false],
		[36.4, 18.52, 180.0, true],
	]
	for i in plan.size():
		var row: Array = plan[i]
		var body = HangingVictimScript.new()
		body.name = "HangingVictim_%d" % i
		body.alive = bool(row[3])
		body.rng_seed = 4100 + i * 17 + floor_index * 31
		body.body_scale = 0.92 + float((i * 3) % 5) * 0.03
		var yaw: float = row[2]
		var inset := Vector3(0.12, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(yaw))
		body.position = Vector3(_m(float(row[0]) + inset.x), WALL_H - 0.08, float(row[1]) + inset.z)
		body.rotation_degrees = _mrot(Vector3(0.0, yaw, 0.0))
		nav_region.add_child(body)


func _solid(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.92
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


## Mirroring across the building's centre line, applied at every geometry choke
## point (boxes, quads, decals, lights, stations, patrol points). A mirrored
## floor is therefore a true mirror image: nothing drifts out of step.
func _m(x: float) -> float:
	if _mirror:
		return (BX0 + BX1) - x
	return x


func _mrot(rot_deg: Vector3) -> Vector3:
	if _mirror:
		return Vector3(rot_deg.x, -rot_deg.y, -rot_deg.z)
	return rot_deg


## Direction a wall runs, from the yaw that makes a quad face out of it.
func _wall_tangent(yaw_deg: float) -> Vector3:
	var t := Vector3(cos(deg_to_rad(yaw_deg)), 0.0, -sin(deg_to_rad(yaw_deg)))
	if _mirror:
		t.x = -t.x
	return t


func _box(size: Vector3, pos: Vector3, mat: Material, collide: bool = true, parent: Node3D = null) -> MeshInstance3D:
	var host: Node3D = parent if parent != null else nav_region
	var place := Vector3(pos.x if parent != null else _m(pos.x), pos.y, pos.z)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = place
	host.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		body.position = place
		host.add_child(body)
	return mi


func _quad(size: Vector2, pos: Vector3, mat: Material, y_rot: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var host: Node3D = parent if parent != null else nav_region
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	if parent != null:
		# local coordinates: the parent already carries the mirror transform
		mi.position = pos
		mi.rotation.y = y_rot
	else:
		mi.position = Vector3(_m(pos.x), pos.y, pos.z)
		mi.rotation.y = -y_rot if _mirror else y_rot
	host.add_child(mi)
	return mi


func _build_shell() -> void:
	var w := BX1 - BX0
	var d := BZ1 - BZ0
	var cx := (BX0 + BX1) * 0.5
	var cz := (BZ0 + BZ1) * 0.5
	_box(Vector3(w, 0.4, d), Vector3(cx, -0.2, cz), _mat_floor)
	_box(Vector3(w, 0.4, d), Vector3(cx, WALL_H + 0.2, cz), _mat_ceil)


# --- walls along X (constant z) -------------------------------------

func _wall_x(z: float, xa: float, xb: float, gaps: Array = []) -> void:
	var cursor := xa
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var gs: float = g[0]
		var ge: float = g[1]
		if gs > cursor + 0.01:
			_box(Vector3(gs - cursor, WALL_H, WALL_T), Vector3((cursor + gs) * 0.5, WALL_H * 0.5, z), _mat_wall)
		_box(Vector3(ge - gs, WALL_H - DOOR_H, WALL_T), Vector3((gs + ge) * 0.5, (WALL_H + DOOR_H) * 0.5, z), _mat_wall)
		cursor = maxf(cursor, ge)
	if cursor < xb - 0.01:
		_box(Vector3(xb - cursor, WALL_H, WALL_T), Vector3((cursor + xb) * 0.5, WALL_H * 0.5, z), _mat_wall)


func _wall_z(x: float, za: float, zb: float, gaps: Array = []) -> void:
	var cursor := za
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var gs: float = g[0]
		var ge: float = g[1]
		if gs > cursor + 0.01:
			_box(Vector3(WALL_T, WALL_H, gs - cursor), Vector3(x, WALL_H * 0.5, (cursor + gs) * 0.5), _mat_wall)
		_box(Vector3(WALL_T, WALL_H - DOOR_H, ge - gs), Vector3(x, (WALL_H + DOOR_H) * 0.5, (gs + ge) * 0.5), _mat_wall)
		cursor = maxf(cursor, ge)
	if cursor < zb - 0.01:
		_box(Vector3(WALL_T, WALL_H, zb - cursor), Vector3(x, WALL_H * 0.5, (cursor + zb) * 0.5), _mat_wall)


func _build_walls() -> void:
	# outer shell (exit gap in the south wall)
	_wall_x(BZ0, BX0, BX1)
	_wall_x(BZ1, BX0, BX1, [[EXIT_X - 1.1, EXIT_X + 1.1]])
	_wall_z(BX0, BZ0, BZ1)
	_wall_z(BX1, BZ0, BZ1)

	# room dividers inside each quadrant
	if floor_index == 2:
		# Open the wall directly in front of the third-floor spawn room.
		# Previously its only route was a side doorway north of a sealed divider.
		_wall_x(_div_a, BX0, 19.0, [[2.5, 4.5]])
	else:
		_wall_x(_div_a, BX0, 19.0)
	_wall_x(_div_a, 24.0, BX1)
	_wall_x(_div_b, BX0, 19.0)
	_wall_x(_div_b, 24.0, BX1)

	# vertical corridor side walls (x = 19 and x = 24)
	_wall_z(19.0, BZ0, 14.0, [[_door_na, _door_nb]])
	_wall_z(19.0, 19.0, BZ1, [[_door_sa, _door_sb]])
	_wall_z(24.0, BZ0, 14.0, [[_door_na, _door_nb]])
	_wall_z(24.0, 19.0, BZ1, [[_door_sa, _door_sb]])

	# horizontal corridor side walls (z = 14 and z = 19)
	_wall_x(14.0, BX0, 19.0, [[_door_wa, _door_wb]])
	_wall_x(14.0, 24.0, BX1, [[_door_ea, _door_eb]])
	_wall_x(19.0, BX0, 19.0, [[_door_wa, _door_wb]])
	_wall_x(19.0, 24.0, BX1, [[_door_ea, _door_eb]])


# ---------------------------------------------------------------- doors
## Every doorway gets a real door leaf. The gap in the wall is 0.2 m wider than
## DOOR_WIDTH on each side, so a 1.9 m leaf covers it with a small frame overlap.
const DOOR_LEAF := 1.9
const DOOR_JAMB := 0.2

## Wall faces that have been clawed open, as (centre point, yaw of the wall).
## Every spot sits clear of a real doorway on all three nights.
const SCRATCH_RUNS := [
	[Vector3(19.21, 1.20, 10.2), 90.0],
	[Vector3(23.79, 1.05, 11.4), -90.0],
	[Vector3(13.5, 1.15, 14.21), 0.0],
	[Vector3(26.5, 1.25, 18.79), 180.0],
	[Vector3(19.21, 0.95, 22.0), 90.0],
	[Vector3(23.79, 1.10, 25.5), -90.0],
]


## Both openings that a wall pushes a door into: (x, z, which wall runs along).
func _door_openings() -> Array:
	var half := DOOR_LEAF * 0.5
	var out: Array = []
	# gaps cut into the walls at z = 14 and z = 19, spanning X
	for z in [14.0, 19.0]:
		out.append({"pos": Vector3(_m((_door_wa + _door_wb) * 0.5), 0.0, z), "along_x": true, "hinge_left": true, "half": half})
		out.append({"pos": Vector3(_m((_door_ea + _door_eb) * 0.5), 0.0, z), "along_x": true, "hinge_left": false, "half": half})
	# gaps cut into the walls at x = 19 and x = 24, spanning Z
	for x in [19.0, 24.0]:
		out.append({"pos": Vector3(_m(x), 0.0, (_door_na + _door_nb) * 0.5), "along_x": false, "hinge_left": true, "half": half})
		out.append({"pos": Vector3(_m(x), 0.0, (_door_sa + _door_sb) * 0.5), "along_x": false, "hinge_left": false, "half": half})
	return out


func _build_room_doors() -> void:
	var root := Node3D.new()
	root.name = "Doors"
	add_child(root)
	room_doors.clear()
	var openings := _door_openings()
	for i in openings.size():
		var o: Dictionary = openings[i]
		var d: Node3D = PushDoorScript.new()
		d.name = "Door_%d" % i
		d.position = o["pos"]
		d.along_x = bool(o["along_x"])
		d.leaf_width = DOOR_LEAF
		# The gap is DOOR_H tall; the leaf stops a little short of the lintel.
		d.leaf_height = DOOR_H - 0.55
		d.jamb = DOOR_JAMB
		# Mirrored floors are a true mirror image, so the hinge swaps sides too.
		var hinge_left: bool = bool(o["hinge_left"])
		d.hinge_side = 1.0 if hinge_left != _mirror else -1.0
		# No fixed swing direction: every leaf opens away from whoever pushes it.
		d.door_material = _mat_door
		d.frame_material = _mat_wood
		root.add_child(d)
		room_doors.append(d)


# ---------------------------------------------------------------- lights

func _add_light(pos: Vector3, energy: float, flicker: bool, color: Color, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = Vector3(_m(pos.x), pos.y, pos.z)
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	# Only key corridor lights cast shadows to keep 60+ FPS without shadow draw-call thrashing
	l.shadow_enabled = (pos.x == 22.0 and pos.z == 16.5) or (pos.x == 14.0 and pos.z == 16.5) or (pos.x == 21.5 and pos.z == 11.0)
	l.shadow_bias = 0.04
	l.shadow_normal_bias = 1.0
	l.shadow_blur = 1.0
	l.light_volumetric_fog_energy = 1.0
	l.light_specular = 0.8
	nav_region.add_child(l)
	_lights.append(l)
	_light_base.append(energy)
	_light_phase.append(randf() * TAU)
	_light_flickers.append(flicker)
	_disturb.append(0.0)
	# fixture plate on the ceiling
	_box(Vector3(0.8, 0.08, 0.3), pos + Vector3(0, WALL_H - pos.y - 0.05, 0), _mat_fixture, false)


func _build_lights() -> void:
	# Floor 0 is lit the way it always was. 1 has gone sickly green. 2 is running
	# on emergency red with most of the tubes dead.
	var cold := Color(0.76, 0.82, 0.9)
	var warm := Color(0.9, 0.78, 0.6)
	var dimmer := 1.0
	var flaky := 0.0
	match floor_index:
		1:
			cold = Color(0.5, 0.86, 0.52)
			warm = Color(0.62, 0.86, 0.44)
			dimmer = 0.9
			flaky = 0.35
		2:
			cold = Color(0.98, 0.32, 0.22)
			warm = Color(0.95, 0.4, 0.16)
			dimmer = 0.6
			flaky = 0.7
	# horizontal corridor
	for x in [6.0, 14.0, 30.0, 38.0]:
		_add_light(Vector3(x, WALL_H - 0.55, 16.5), 0.85 * dimmer, x == 14.0 or randf() < flaky, cold, 9.0)
	_add_light(Vector3(22.0, WALL_H - 0.55, 16.5), 1.0 * dimmer, false, cold, 11.0)
	# vertical corridor
	for z in [5.0, 11.0, 24.0, 29.0]:
		_add_light(Vector3(21.5, WALL_H - 0.55, z), 0.8 * dimmer, z == 11.0 or randf() < flaky, cold, 9.0)
	# rooms
	var room_lights := [
		[10.0, 4.0, false], [10.0, 11.0, true], [34.0, 4.0, false], [34.0, 11.0, false],
		[10.0, 22.0, false], [10.0, 28.0, true], [34.0, 22.0, false], [34.0, 28.0, true],
		[15.0, 3.8, false], [37.0, 3.8, true], [15.0, 28.0, true], [37.0, 28.0, true],
	]
	for rl in room_lights:
		_add_light(Vector3(rl[0], WALL_H - 0.6, rl[1]), 0.6 * dimmer, bool(rl[2]) or randf() < flaky, warm, 8.0)


# ---------------------------------------------------------------- props

func _build_props() -> void:
	var wood := _solid(Color(0.20, 0.16, 0.13))
	var metal := _solid(Color(0.26, 0.23, 0.22))
	var cloth := _solid(Color(0.24, 0.21, 0.20))
	var dark := _solid(Color(0.10, 0.09, 0.09))
	var white := _solid(Color(0.48, 0.46, 0.40)) # grim stained asylum white

	# --- Room A: your own room (x1..19, z1..7.5)
	_box(Vector3(1.7, 0.78, 0.8), Vector3(6.5, 0.39, 1.7), wood) # desk
	_box(Vector3(1.6, 0.06, 0.7), Vector3(6.5, 0.81, 1.7), dark) # desk top
	_box(Vector3(0.14, 0.04, 0.55), Vector3(5.77, 0.76, 1.7), metal) # drawer pull
	# Wardrobe is built as the detailed, interactable hiding prop below.
	_box(Vector3(0.6, 1.4, 0.5), Vector3(9.5, 0.7, 1.6), dark) # chair
	# --- Room B: study room
	_box(Vector3(2.6, 0.78, 1.1), Vector3(7.0, 0.39, 10.8), wood)
	_box(Vector3(2.4, 0.06, 1.0), Vector3(7.0, 0.81, 10.8), dark)
	_box(Vector3(0.55, 2.2, 2.4), Vector3(1.7, 1.1, 11.0), wood) # bookshelf
	_box(Vector3(0.6, 1.4, 0.5), Vector3(5.0, 0.7, 10.8), dark)
	_box(Vector3(0.6, 1.4, 0.5), Vector3(9.0, 0.7, 10.8), dark)
	_box(Vector3(0.6, 1.4, 0.5), Vector3(7.0, 0.7, 9.5), dark)
	# --- Room C: bathroom (x24..43, z1..7.5)
	_box(Vector3(6.0, 0.9, 0.6), Vector3(27.5, 0.45, 1.55), white) # sink counter
	_box(Vector3(18.8, 2.8, 0.08), Vector3(33.5, 1.4, 1.24), _mat_tile, false) # tiled wet-room wall
	for i in 3:
		_box(Vector3(0.5, 0.12, 0.4), Vector3(25.5 + i * 2.0, 0.92, 1.55), metal)
	for i in 3:
		_box(Vector3(1.6, 2.0, 0.15), Vector3(30.0 + i * 3.2, 1.0, 5.5), white) # stall dividers
	_box(Vector3(3.0, 2.0, 0.15), Vector3(42.2, 1.0, 4.0), white)
	# --- Room D: kitchen (x24..43, z7.5..14)
	_box(Vector3(16.0, 0.9, 0.75), Vector3(34.5, 0.45, 8.6), metal) # counter run
	_box(Vector3(0.9, 1.9, 0.85), Vector3(25.0, 0.95, 13.0), white) # fridge
	_box(Vector3(1.2, 0.9, 0.8), Vector3(41.0, 0.45, 13.0), metal)
	# --- Room E: common room (x1..19, z19..25.5)
	_box(Vector3(2.6, 0.7, 1.0), Vector3(7.0, 0.35, 24.3), cloth) # sofa
	_box(Vector3(2.6, 0.6, 0.25), Vector3(7.0, 0.85, 24.75), cloth)
	_box(Vector3(1.8, 0.5, 0.6), Vector3(7.0, 0.25, 22.6), dark) # coffee table
	_box(Vector3(2.0, 1.1, 0.5), Vector3(12.0, 0.55, 19.6), dark) # tv stand
	# --- Room F: storage
	for i in 4:
		_box(Vector3(1.2, 1.2, 1.2), Vector3(3.0 + i * 2.4, 0.6, 27.0), wood)
	_box(Vector3(0.5, 2.3, 4.0), Vector3(1.7, 1.15, 28.0), metal) # rack
	# --- Room G: laundry (x24..43, z19..25.5)
	_box(Vector3(3.0, 0.85, 1.0), Vector3(36.0, 0.43, 22.0), wood) # folding table
	_box(Vector3(0.8, 1.85, 0.85), Vector3(27.0, 0.93, 24.5), white)
	# --- Room H: dorm room 2
	# Detailed beds are built in _build_hide_spots().
	_box(Vector3(1.6, 0.78, 0.8), Vector3(41.5, 0.39, 27.0), wood)


# ---------------------------------------------------------------- stations

func _build_station_visual(id: String, station: Interactable, size: Vector3, color: Color) -> void:
	var wood := _solid(Color(0.20, 0.16, 0.13))
	var ceramic := _solid(Color(0.52, 0.50, 0.46))
	var metal := _solid(Color(0.26, 0.23, 0.22))
	metal.metallic = 0.82
	metal.roughness = 0.55
	var cloth := _solid(Color(0.35, 0.31, 0.28))
	var blood := _solid(Color(0.20, 0.02, 0.02))
	blood.roughness = 0.15
	match id:
		"bed", "bed2":
			var bed := _make_furniture_visual("Кровать", Vector3(maxf(1.8, size.x), 0.68, maxf(1.0, size.z)))
			station.add_child(bed)
			station.add_visual(bed.get_child(1) as MeshInstance3D)
		"dishes":
			# Corroded contaminated sink basin with blood and grime
			_box(Vector3(size.x, 0.09, size.z), Vector3.ZERO, metal, false, station)
			_box(Vector3(size.x - 0.1, 0.04, size.z - 0.1), Vector3(0, 0.03, 0), blood, false, station)
			for i in 3:
				var plate := _mesh_sphere(0.16, Vector3(-0.3 + i * 0.3, 0.16, -0.18), ceramic)
				plate.scale = Vector3(1.0, 0.18, 1.0)
				station.add_child(plate)
				station.add_visual(plate)
		"trash":
			# Hazardous waste container spilling stained medical waste
			_box(Vector3(size.x, size.y * 0.7, size.z), Vector3(0, size.y * 0.35, 0), _solid(Color(0.18, 0.16, 0.15)), false, station)
			_box(Vector3(size.x + 0.08, 0.08, size.z + 0.08), Vector3(0, size.y * 0.72, 0), metal, false, station)
			_box(Vector3(size.x * 0.6, 0.10, size.z * 0.6), Vector3(0, size.y * 0.75, 0), blood, false, station)
		"laundry":
			# Rusty blood-streaked industrial washer
			_box(size, Vector3(0, size.y * 0.5, 0), _solid(Color(0.38, 0.36, 0.34)), false, station)
			var washer_door := _mesh_cylinder(0.30, 0.04, Vector3(0, size.y * 0.55, -size.z * 0.53), metal)
			washer_door.rotation.x = PI * 0.5
			station.add_child(washer_door)
			_box(Vector3(0.2, 0.15, 0.08), Vector3(0.08, size.y * 0.45, -size.z * 0.54), blood, false, station)
		"mop":
			# Bloodstained bucket and soiled broken mop
			_box(Vector3(size.x, 0.55, size.z), Vector3(0, 0.275, 0), metal, false, station)
			_box(Vector3(size.x * 0.8, 0.04, size.z * 0.8), Vector3(0, 0.52, 0), blood, false, station)
			_box(Vector3(0.06, 1.0, 0.06), Vector3(0.2, 0.55, 0.15), wood, false, station)
			_box(Vector3(0.14, 0.22, 0.14), Vector3(0.2, 0.2, 0.15), cloth, false, station)
		"window":
			# Rusted barred window with scratches
			_box(Vector3(size.x, size.y, 0.10), Vector3(0, size.y * 0.5, 0), _solid(Color(0.15, 0.22, 0.26)), false, station)
			_box(Vector3(0.08, size.y, 0.12), Vector3(0, size.y * 0.5, 0), metal, false, station)
			_box(Vector3(size.x, 0.06, 0.12), Vector3(0, size.y * 0.3, 0), metal, false, station)
			_box(Vector3(size.x, 0.06, 0.12), Vector3(0, size.y * 0.7, 0), metal, false, station)
		"dust", "books", "fold", "boxes":
			_box(Vector3(size.x, 0.12, size.z), Vector3(0, 0.06, 0), wood, false, station)
			_box(Vector3(size.x * 0.56, 0.12, size.z * 0.6), Vector3(0, 0.18, 0), blood if id == "fold" else wood, false, station)
		"shower":
			# Rusted pipe dripping gore
			_box(Vector3(size.x, 0.08, size.z), Vector3(0, 0.04, 0), ceramic, false, station)
			_box(Vector3(0.07, size.y, 0.07), Vector3(0, size.y * 0.5, 0), metal, false, station)
			_box(Vector3(0.18, 0.05, 0.18), Vector3(0, size.y * 0.95, 0.1), metal, false, station)
		"bulb":
			var bulb := _mesh_sphere(0.18, Vector3(0, size.y, 0), _mat_fixture)
			station.add_child(bulb)
			station.add_visual(bulb)
		_:
			var generic := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = size
			generic.mesh = box
			generic.material_override = _solid(color)
			generic.position.y = size.y * 0.5
			station.add_child(generic)
			station.add_visual(generic)
		"bulb":
			var bulb := _mesh_sphere(0.18, Vector3(0, size.y, 0), _mat_fixture)
			station.add_child(bulb)
			station.add_visual(bulb)
		_:
			var generic := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = size
			generic.mesh = box
			generic.material_override = _solid(color)
			generic.position.y = size.y * 0.5
			station.add_child(generic)
			station.add_visual(generic)


func _mesh_sphere(radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	mesh_instance.mesh = sphere
	mesh_instance.material_override = material
	mesh_instance.position = pos
	return mesh_instance


func _mesh_cylinder(radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	mesh_instance.mesh = cylinder
	mesh_instance.material_override = material
	mesh_instance.position = pos
	return mesh_instance


func _make_station(id: String, pos: Vector3, size: Vector3, color: Color, prompt: String, hold: float, glow: Color, label_offset: float) -> Interactable:
	var st := Interactable.new()
	st.name = "Station_" + id
	st.task_id = id
	st.display_name = _task_name(id)
	st.prompt = prompt
	st.hold_time = hold
	st.glow_color = glow
	st.collision_layer = 2
	st.collision_mask = 0

	# The visible prop is short, but the interaction collider is a tall column so
	# the player's eye-level ray hits it without having to stare at the floor.
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var reach := maxf(size.y, 1.9)
	bs.size = Vector3(size.x + 0.15, reach, size.z + 0.15)
	cs.shape = bs
	cs.position = Vector3(0, reach * 0.5, 0)
	st.add_child(cs)

	_build_station_visual(id, st, size, color)

	st.add_glow(Vector3(0, size.y + 0.3, 0), 0.85, 4.5)
	st.add_label("[ ] " + _task_name(id), Vector3(0, label_offset, 0), glow)

	st.position = Vector3(_m(pos.x), pos.y, pos.z)
	nav_region.add_child(st)
	stations[id] = st
	return st


func _task_name(id: String) -> String:
	for t in GameState.TASKS:
		if t["id"] == id:
			return t["name"]
	return id


func _build_hide_spots() -> void:
	# Wardrobes and beds stand in the corners of the rooms: back against the wall,
	# front facing open floor, and enough clear space in front that the player can
	# step out without being wedged into the furniture or the wall.
	#
	# pos  = the corner in the unmirrored layout (mirrored by _m())
	# yaw  = which wall the back is against (0 = front toward -Z)
	# exit = where the player is set down on leaving, aimed into the room
	_make_hide_spot("Шкаф", Vector3(17.9, 0.0, 2.0), Vector3(1.3, 2.1, 0.7), PI * 0.5, Vector3(-1.25, 0.0, 0.0))
	_make_hide_spot("Кровать", Vector3(1.9, 0.0, 5.2), Vector3(2.1, 0.68, 1.25), -PI * 0.5, Vector3(1.35, 0.0, 0.0))
	_make_hide_spot("Шкаф", Vector3(2.5, 0.0, 12.7), Vector3(1.3, 2.1, 0.7), -PI * 0.5, Vector3(1.25, 0.0, 0.0))
	_make_hide_spot("Шкаф", Vector3(42.2, 0.0, 12.0), Vector3(1.3, 2.1, 0.7), PI * 0.5, Vector3(-1.25, 0.0, 0.0))
	_make_hide_spot("Шкаф", Vector3(2.4, 0.0, 30.1), Vector3(1.3, 2.1, 0.7), -PI * 0.5, Vector3(1.25, 0.0, 0.0))
	_make_hide_spot("Шкаф", Vector3(42.2, 0.0, 20.2), Vector3(1.3, 2.1, 0.7), PI * 0.5, Vector3(-1.25, 0.0, 0.0))
	_make_hide_spot("Кровать", Vector3(41.0, 0.0, 29.9), Vector3(2.0, 0.72, 1.15), 0.0, Vector3(0.0, 0.0, -1.35))


func _make_hide_spot(title: String, pos: Vector3, size: Vector3, yaw: float, exit_offset_value: Vector3) -> void:
	var spot := Interactable.new()
	spot.name = "HideSpot_" + title
	spot.kind = "hide"
	spot.hide_type = "bed" if title == "Кровать" else "wardrobe"
	spot.display_name = title
	spot.prompt = "Спрятаться в %s [E]" % title.to_lower()
	spot.hold_time = 0.1
	spot.locked_message = "Укрытие занято."
	# The player crouches inside the furniture, so nothing is added on top.
	spot.hide_position = Vector3.ZERO
	# player.gd adds this to the spot's global_position, so it is a world-space
	# vector: it flips with the floor mirror together with the furniture.
	spot.exit_offset = Vector3(-exit_offset_value.x if _mirror else exit_offset_value.x, exit_offset_value.y, exit_offset_value.z)
	spot.collision_layer = 2
	spot.collision_mask = 0

	# The collider follows the rotated footprint, so a turned wardrobe does not
	# leave an invisible block sticking out into the room.
	var quarter_turn := absf(sin(yaw)) > 0.7
	var foot_x: float = size.z if quarter_turn else size.x
	var foot_z: float = size.x if quarter_turn else size.z
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(foot_x + 0.2, 1.9, foot_z + 0.2)
	collider.shape = shape
	collider.position = Vector3(0, 0.95, 0)
	spot.add_child(collider)
	spot.set_hide_occupied(false)
	spot.position = Vector3(_m(pos.x), pos.y, pos.z)
	var visual := _make_furniture_visual(title, size)
	visual.rotation.y = -yaw if _mirror else yaw
	spot.add_child(visual)
	spot.add_glow(Vector3(0, size.y + 0.25, 0), 0.0, 0.1)
	spot.add_label("СПРЯТАТЬСЯ [E]", Vector3(0, size.y + 0.55, 0), Color(0.82, 0.75, 0.55))
	nav_region.add_child(spot)
	hide_spots.append(spot)


func _make_furniture_visual(title: String, size: Vector3) -> Node3D:
	var group := Node3D.new()
	group.name = "Furniture"
	var wood: Material = _solid(Color(0.20, 0.16, 0.13))
	var edge := _solid(Color(0.14, 0.11, 0.09))
	var blood: Material = _solid(Color(0.20, 0.02, 0.02))
	var stained_linen := _solid(Color(0.40, 0.36, 0.30))
	var rust_metal := _solid(Color(0.22, 0.20, 0.19))
	rust_metal.metallic = 0.8
	rust_metal.roughness = 0.6

	if title == "Шкаф":
		var body := _box(size, Vector3.ZERO, wood, false, group)
		body.position = Vector3.ZERO
		_box(Vector3(size.x * 0.46, size.y - 0.12, 0.045), Vector3(-size.x * 0.24, 0.02, -size.z * 0.52), edge, false, group)
		_box(Vector3(size.x * 0.46, size.y - 0.12, 0.045), Vector3(size.x * 0.24, 0.02, -size.z * 0.52), edge, false, group)
		_box(Vector3(0.025, size.y - 0.18, 0.05), Vector3(0, 0.0, -size.z * 0.54), wood, false, group)
		# Claw gouges across the wardrobe doors
		_box(Vector3(0.02, 0.35, 0.01), Vector3(-size.x * 0.20, 0.1, -size.z * 0.55), blood, false, group)
		_box(Vector3(0.02, 0.28, 0.01), Vector3(-size.x * 0.15, 0.08, -size.z * 0.55), blood, false, group)
		_box(Vector3(0.02, 0.32, 0.01), Vector3(-size.x * 0.10, 0.05, -size.z * 0.55), blood, false, group)
		for yy in [0.0, 0.35]:
			_box(Vector3(0.035, 0.035, 0.04), Vector3(-0.08, yy, -size.z * 0.59), rust_metal, false, group)
			_box(Vector3(0.035, 0.035, 0.04), Vector3(0.08, yy, -size.z * 0.59), rust_metal, false, group)
	else:
		# Bed: Rusted iron frame, blood-soaked stained mattress, leather restraint straps
		_box(Vector3(size.x, 0.18, size.z), Vector3(0, 0.18, 0), rust_metal, false, group)
		_box(Vector3(size.x - 0.12, 0.20, size.z - 0.12), Vector3(0, 0.37, 0), stained_linen, false, group)
		_box(Vector3(size.x * 0.5, 0.01, size.z * 0.5), Vector3(0, 0.48, 0), blood, false, group)
		_box(Vector3(size.x - 0.16, 0.12, size.z * 0.65), Vector3(0, 0.53, size.z * 0.12), stained_linen, false, group)
		_box(Vector3(size.x, 0.7, 0.12), Vector3(0, 0.38, size.z * 0.5), rust_metal, false, group)
		_box(Vector3(size.x, 0.55, 0.08), Vector3(0, 0.42, -size.z * 0.5), rust_metal, false, group)
		_box(Vector3(size.x * 0.48, 0.12, size.z * 0.42), Vector3(-size.x * 0.24, 0.56, -size.z * 0.12), stained_linen, false, group)
		_box(Vector3(size.x * 0.48, 0.12, size.z * 0.42), Vector3(size.x * 0.24, 0.56, -size.z * 0.12), stained_linen, false, group)
		for x_pos in [-size.x * 0.4, size.x * 0.4]:
			for z_pos in [-size.z * 0.38, size.z * 0.38]:
				_box(Vector3(0.09, 0.28, 0.09), Vector3(x_pos, -0.02, z_pos), rust_metal, false, group)
	return group


func _build_stations() -> void:
	# Only the chores this floor actually asks for. Positions are mirrored along
	# with the walls, so a station never lands on the wrong side of a doorway.
	for id in GameState.active_tasks():
		var tid := str(id)
		if not STATION_DEFS.has(tid):
			continue
		var d: Dictionary = STATION_DEFS[tid]
		var pos: Vector3 = d["pos"]
		var size: Vector3 = d["size"]
		var col: Color = d["color"]
		var glow: Color = d["glow"]
		_make_station(tid, pos, size, col, str(d["prompt"]), float(d["hold"]), glow, float(d["label"]))


func _build_stairwell() -> void:
	# A distinct stair landing is visible behind the exit threshold on floors 1–2.
	# The exit interaction is the transition point, the stairs sell the geography.
	var stair_mat := _solid(Color(0.28, 0.29, 0.30))
	var rail_mat := _mat_metal
	var stair_origin_x: float = _m(EXIT_X)
	var stair_origin_z: float = 32.5
	for step in 7:
		var step_height: float = 0.16 * float(step + 1)
		var step_z: float = stair_origin_z + float(step) * 0.52
		_box(Vector3(2.4, 0.16, 0.56), Vector3(stair_origin_x, step_height * 0.5, step_z), stair_mat, true)
	# hand rails rise alongside the stairs
	for side in [-1.0, 1.0]:
		var rail_x: float = stair_origin_x + side * 1.12
		for post in 4:
			var post_z: float = stair_origin_z + 0.35 + float(post) * 0.9
			var post_y: float = 0.55 + float(post) * 0.15
			_box(Vector3(0.055, 0.95, 0.055), Vector3(rail_x, post_y, post_z), rail_mat, true)
		_box(Vector3(0.06, 0.07, 3.1), Vector3(rail_x, 1.0, stair_origin_z + 1.45), rail_mat, true)


func _build_exit() -> void:
	var d := Interactable.new()
	d.name = "ExitDoor"
	d.kind = "exit"
	d.task_id = "exit"
	d.display_name = "Выход из здания"
	d.prompt = "Удерживай [E], чтобы выбежать на улицу"
	d.locked_message = "Выход заперт на цепь. Сначала сделай всю работу по дому."
	d.hold_time = 1.6
	d.glow_color = Color(0.3, 1.0, 0.4)
	d.collision_layer = 2
	d.collision_mask = 0

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, DOOR_H, 0.3)
	cs.shape = bs
	cs.position = Vector3(0, DOOR_H * 0.5, 0)
	d.add_child(cs)

	_quad(Vector2(2.2, 2.3), Vector3(0, 1.15, 0.06), _mat_door, PI, d)
	d.add_glow(Vector3(0, 2.6, -0.4), 0.9, 6.0)
	d.add_label("ВЫХОД", Vector3(0, 3.0, -0.4), Color(0.55, 1.0, 0.6))

	d.position = Vector3(_m(EXIT_X), 0.0, BZ1)
	nav_region.add_child(d)
	exit_door = d


# ---------------------------------------------------------------- data

func _build_points() -> void:
	var pts := PackedVector3Array([
		Vector3(21.5, 0.05, 4.0), Vector3(21.5, 0.05, 16.5), Vector3(21.5, 0.05, 29.0),
		Vector3(5.5, 0.05, 16.5), Vector3(38.5, 0.05, 16.5),
		Vector3(10.0, 0.05, 4.0), Vector3(10.0, 0.05, 11.0),
		Vector3(36.0, 0.05, 4.0), Vector3(36.0, 0.05, 11.0),
		Vector3(10.0, 0.05, 22.0), Vector3(10.0, 0.05, 28.0),
		Vector3(36.0, 0.05, 22.0), Vector3(36.0, 0.05, 28.0),
	])
	var sps := PackedVector3Array([
		Vector3(21.5, 0.05, 4.0), Vector3(5.5, 0.05, 16.5), Vector3(38.5, 0.05, 16.5),
		Vector3(21.5, 0.05, 29.0), Vector3(10.0, 0.05, 22.0), Vector3(36.0, 0.05, 4.0),
	])
	patrol_points = _mirror_points(pts)
	safe_spawns = _mirror_points(sps)


func _mirror_points(src: PackedVector3Array) -> PackedVector3Array:
	if not _mirror:
		return src
	var out := PackedVector3Array()
	for p in src:
		out.append(Vector3(_m(p.x), p.y, p.z))
	return out


## Where the player and the creature start this floor. Both are mirrored with the
## rest of the geometry, so the creature never begins inside a wall.
func player_spawn() -> Vector3:
	return Vector3(_m(PLAYER_SPAWN.x), PLAYER_SPAWN.y, PLAYER_SPAWN.z)


func enemy_spawn() -> Vector3:
	return Vector3(_m(ENEMY_SPAWN.x), ENEMY_SPAWN.y, ENEMY_SPAWN.z)


## Face the player down their own room rather than into the wall beside it.
## Godot's forward is (sin y, 0, -cos y), so -90 deg looks down +X. On a mirrored
## floor the room has moved to the other side, so the yaw flips with it.
func player_yaw() -> float:
	return PI * 0.5 if _mirror else -PI * 0.5


# ---------------------------------------------------------------- anomalies
## Doorway openings this floor actually has, in world space and already
## mirrored, so ambient events can use the real architecture instead of a
## guessed list. "axis" is the direction the wall runs along.
func doorway_spots() -> Array:
	var out: Array = []
	var west_w := _door_wb - _door_wa
	var east_w := _door_eb - _door_ea
	var north_w := _door_nb - _door_na
	var south_w := _door_sb - _door_sa
	# openings cut into the walls at z = 14 and z = 19, spanning X
	for z in [14.0, 19.0]:
		out.append({"pos": Vector3(_m((_door_wa + _door_wb) * 0.5), 0.0, z), "axis": "x", "width": west_w})
		out.append({"pos": Vector3(_m((_door_ea + _door_eb) * 0.5), 0.0, z), "axis": "x", "width": east_w})
	# openings cut into the walls at x = 19 and x = 24, spanning Z
	for x in [19.0, 24.0]:
		out.append({"pos": Vector3(_m(x), 0.0, (_door_na + _door_nb) * 0.5), "axis": "z", "width": north_w})
		out.append({"pos": Vector3(_m(x), 0.0, (_door_sa + _door_sb) * 0.5), "axis": "z", "width": south_w})
	return out


func door_material() -> Material:
	return _mat_door


## Makes every tube within `radius` of `center` gutter for `seconds`. Returns
## false when there was nothing to gutter, so the caller can pick something else.
func disturb_lights(center: Vector3, radius: float, seconds: float) -> bool:
	var hit := 0
	for i in _lights.size():
		if not is_instance_valid(_lights[i]):
			continue
		if _lights[i].global_position.distance_to(center) > radius:
			continue
		_disturb[i] = seconds
		hit += 1
	return hit > 0


func _bake_navmesh() -> void:
	var nm := NavigationMesh.new()
	# 0.6 of clearance for a 0.4-radius body: paths never hug a wall closely
	# enough for the capsule to catch on the corner.
	nm.agent_radius = 0.6
	nm.agent_height = 2.6
	nm.agent_max_climb = 0.2
	# 0.2 divides the 0.6 agent radius exactly, so the clearance is not rounded up
	nm.cell_size = 0.2
	nm.cell_height = 0.2
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	# walls and prop furniture (1) plus chore stations (2), so the creature's
	# paths route around the stations instead of trying to walk through them
	nm.geometry_collision_mask = 1 | 2
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)
