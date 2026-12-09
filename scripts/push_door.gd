class_name PushDoor
extends Node3D
## One leaf of an old institutional door. Lean on it and it swings away from
## you. Ambient events can pull a leaf shut again, but anyone in the opening
## can always push it back — the creature is never boxed in behind one.
##
## The leaf carries its own collider, so a shut door still stops the player.
## Once the leaf has swung clear of the opening the collider switches off: that
## is what used to wedge a body between the moving leaf and the jamb.
## Doors are built after the navmesh is baked, so a closed door never removes a
## room from the creature's pathing.
##
## LOCAL SPACE, before `base_yaw` is applied:
##   this node sits at the centre of the doorway, on the floor
##   the hinge sits at one end of the opening, offset along the opening axis
##   the panel reaches from the hinge along local +Z
##   the door's normal is local +X, so a body on +X swings it toward -X
##
## `along_x` says which way the wall runs: TRUE for a wall along X (the leaf
## spans X), FALSE for a wall along Z. `hinge_side` picks which end of the
## opening the hinge is on.

@export_group("Leaf")
## Width of this leaf, measured from the hinge out to its free edge.
@export var leaf_width := 1.0
@export var leaf_height := 2.7
@export var leaf_thickness := 0.075
@export var door_material: Material
## Optional frame/jamb dressing around the opening. Null skips it.
@export var frame_material: Material
@export var jamb := 0.2

@export_group("Placement")
## TRUE when the wall this door sits in runs along X, FALSE when it runs along Z.
@export var along_x := true
## +1 puts the hinge at the far end of the opening, -1 at the near end.
@export var hinge_side := 1.0
## Swing the leaf toward this world direction on the first push, instead of
## away from whoever pushed it. Zero means "always away from the pusher".
@export var swing_axis := Vector3.ZERO

@export_group("Motion")
@export var open_degrees := 92.0
## Degrees per second while somebody is pushing through.
@export var open_speed := 320.0
## Once the leaf has swung this far it counts as clear of the doorway: from
## here on its collider stays off and the leaf keeps this exact position.
@export var release_degrees := 26.0

@export_group("Sensor")
## How far the push sensor reaches on each side of the closed leaf, in metres.
@export var sense_reach := 1.0
## Layers that open the door: 4 is the player, 8 is the creature.
@export var sense_mask := 4 | 8

var _hinge: Node3D
var _sensor: Area3D
var _leaf_body: AnimatableBody3D
var _base_yaw := 0.0
var _angle := 0.0
## +1 sweeps the free edge toward this node's local +X, -1 toward local -X.
var _dir := 1.0
## True from the first push on: the leaf is on its way out.
var _opening := false
## Latched open until something (a body, or an ambient slam) moves it again.
var _opened := false
var _closing := false
var _close_speed := 70.0
var _bodies := 0


func _ready() -> void:
	_build()


# ---------------------------------------------------------------- build

func _build() -> void:
	# Where the hinge sits on the opening, and which way the panel reaches.
	var hinge_offset := Vector3.ZERO
	if along_x:
		hinge_offset = Vector3(hinge_side * leaf_width * 0.5, 0.0, 0.0)
		# local +Z must point from the hinge toward the other end of the opening
		_base_yaw = -hinge_side * PI * 0.5
	else:
		hinge_offset = Vector3(0.0, 0.0, hinge_side * leaf_width * 0.5)
		_base_yaw = 0.0 if hinge_side < 0.0 else PI

	_hinge = Node3D.new()
	_hinge.name = "Hinge"
	_hinge.position = hinge_offset
	_hinge.rotation.y = _base_yaw
	add_child(_hinge)

	var panel_mat := door_material
	if panel_mat == null:
		panel_mat = _fallback_material()

	# The slab itself.
	var panel := MeshInstance3D.new()
	panel.name = "Panel"
	var slab := BoxMesh.new()
	slab.size = Vector3(leaf_thickness, leaf_height, leaf_width)
	panel.mesh = slab
	panel.material_override = panel_mat
	panel.position = Vector3(0.0, leaf_height * 0.5, leaf_width * 0.5)
	_hinge.add_child(panel)

	# A shallow inset on each face so it reads as a hung door, not a plank.
	var inset_mat := _inset_material()
	for face in [-1.0, 1.0]:
		var inset := MeshInstance3D.new()
		inset.name = "Inset"
		var ib := BoxMesh.new()
		ib.size = Vector3(leaf_thickness * 0.45, leaf_height - 0.55, leaf_width - 0.3)
		inset.mesh = ib
		inset.material_override = inset_mat
		inset.position = Vector3(
			float(face) * leaf_thickness * 0.42,
			leaf_height * 0.5,
			leaf_width * 0.5)
		_hinge.add_child(inset)

	# Handle near the free edge, on the side the player pulls from.
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	var hb := BoxMesh.new()
	hb.size = Vector3(0.16, 0.05, 0.06)
	handle.mesh = hb
	handle.material_override = _handle_material()
	handle.position = Vector3(0.0, 1.05, leaf_width - 0.14)
	_hinge.add_child(handle)

	# Solid leaf: this is what stops you while the door is shut.
	var body := AnimatableBody3D.new()
	body.name = "Leaf"
	body.collision_layer = 1
	body.collision_mask = 0
	body.sync_to_physics = false
	_leaf_body = body
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(leaf_thickness * 1.8, leaf_height, leaf_width)
	cs.shape = shape
	cs.position = Vector3(0.0, leaf_height * 0.5, leaf_width * 0.5)
	body.add_child(cs)
	_hinge.add_child(body)

	_build_frame()

	# Push sensor stays level with the doorway instead of turning with the leaf.
	_sensor = Area3D.new()
	_sensor.name = "PushSensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = sense_mask
	_sensor.monitoring = true
	_sensor.rotation.y = _base_yaw
	_sensor.position = Vector3(0.0, leaf_height * 0.5, 0.0)
	var acs := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(sense_reach * 2.0, leaf_height, leaf_width + 0.08)
	acs.shape = abox
	_sensor.add_child(acs)
	add_child(_sensor)

	_sensor.body_entered.connect(_on_body_entered)
	_sensor.body_exited.connect(_on_body_exited)


## Thin casing around the opening so the leaf does not float in a bare hole.
func _build_frame() -> void:
	if frame_material == null:
		return
	var frame := Node3D.new()
	frame.name = "Frame"
	frame.rotation.y = _base_yaw
	add_child(frame)

	var outer := leaf_width + jamb * 2.0
	# side posts
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.name = "Jamb"
		var pb := BoxMesh.new()
		pb.size = Vector3(jamb, leaf_height + jamb, jamb)
		post.mesh = pb
		post.material_override = frame_material
		post.position = Vector3(0.0, (leaf_height + jamb) * 0.5, float(side) * (leaf_width * 0.5 + jamb * 0.5))
		frame.add_child(post)
	# lintel across the top
	var lintel := MeshInstance3D.new()
	lintel.name = "Lintel"
	var lb := BoxMesh.new()
	lb.size = Vector3(jamb, jamb, outer)
	lintel.mesh = lb
	lintel.material_override = frame_material
	lintel.position = Vector3(0.0, leaf_height + jamb * 0.5, 0.0)
	frame.add_child(lintel)


func _fallback_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.33, 0.3, 0.26)
	m.roughness = 0.9
	return m


func _inset_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.24, 0.21, 0.18)
	m.roughness = 0.95
	return m


func _handle_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.35, 0.37)
	m.metallic = 0.7
	m.roughness = 0.45
	return m


# ---------------------------------------------------------------- motion

func _process(delta: float) -> void:
	if _hinge == null:
		return
	if _closing:
		_angle = move_toward(_angle, 0.0, deg_to_rad(_close_speed) * delta)
		_hinge.rotation.y = _base_yaw + _angle
		_update_leaf_collider()
		if is_equal_approx(_angle, 0.0):
			_closing = false
			_opened = false
			_opening = false
		return
	if not _opening:
		return
	var goal := _dir * deg_to_rad(open_degrees)
	_angle = move_toward(_angle, goal, deg_to_rad(open_speed) * delta)
	_hinge.rotation.y = _base_yaw + _angle
	_update_leaf_collider()
	if is_equal_approx(_angle, goal):
		_opening = false
		_opened = true


## A leaf that has swung clear of the opening stops being solid. Without this a
## body can be caught between the moving leaf and the jamb, which is how the
## creature used to get stuck in a doorway and stop chasing.
func _update_leaf_collider() -> void:
	if _leaf_body == null:
		return
	var want := 0 if absf(_angle) >= deg_to_rad(release_degrees) else 1
	if _leaf_body.collision_layer != want:
		_leaf_body.collision_layer = want


func occupant_count() -> int:
	return _bodies


func leaf_angle() -> float:
	return _angle


func is_moving() -> bool:
	return _opening or _closing


## True once the leaf has swung far enough that it reads as open.
func is_swung_open() -> bool:
	return absf(_angle) >= deg_to_rad(12.0) or _opened


## Pulls the leaf shut on its own. Empty doorways only: a body in the opening
## always wins. A closed door can still slam if `from_ajar_deg` stages a crack
## first — that is the "it was never that open" beat.
func slam_shut(seconds: float = 1.7, from_ajar_deg: float = 0.0) -> bool:
	if _hinge == null or _bodies > 0:
		return false
	if _closing:
		return false
	if absf(_angle) < deg_to_rad(8.0):
		if from_ajar_deg < 8.0:
			return false
		_dir = 1.0 if _dir >= 0.0 else -1.0
		_angle = _dir * deg_to_rad(from_ajar_deg)
		_hinge.rotation.y = _base_yaw + _angle
		_update_leaf_collider()
	_opening = false
	_opened = false
	_closing = true
	var span := absf(rad_to_deg(_angle))
	_close_speed = maxf(28.0, span / maxf(0.35, seconds))
	return true


func _on_body_entered(body: Node3D) -> void:
	_bodies += 1
	# Somebody in the opening always gets the leaf out of the way.
	if _closing:
		_closing = false
		_opening = true
		return
	# A door that is already on its way out never changes its mind.
	if _opening or _opened:
		return
	# A push door always swings away from whoever leans on it.
	var side := 1.0 if to_local(body.global_position).x >= 0.0 else -1.0
	if swing_axis.length() > 0.01:
		# The leaf's free edge travels along local +X for a positive angle,
		# so aim that axis at the requested world direction.
		var want := global_transform.basis.inverse() * swing_axis
		_dir = 1.0 if want.x >= 0.0 else -1.0
	else:
		_dir = -1.0 if side >= 0.0 else 1.0
	_opening = true


func _on_body_exited(_body: Node3D) -> void:
	_bodies = maxi(0, _bodies - 1)
