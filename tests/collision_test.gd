extends Node
## Verifies that solid things are actually solid: every object below head height
## has a collider the player collides with, the player cannot walk through walls
## or furniture, and neither can the creature.
## Run:  godot --headless --path . res://tests/collision_test.tscn

const HEAD_HEIGHT := 2.4

var _pass := 0
var _fail := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  | ", label)
	else:
		_fail += 1
		print("  FAIL  | ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ---------------------------------------------------------------- solidity

## Global positions of every StaticBody3D, keyed so a mesh can look itself up.
func _collect_solids(node: Node, out: Dictionary) -> void:
	for child in node.get_children():
		if child is StaticBody3D:
			var p: Vector3 = (child as Node3D).global_position
			out["%.2f|%.2f|%.2f" % [p.x, p.y, p.z]] = true
		_collect_solids(child, out)


## A mesh counts as "must be solid" when it is a box whose top sits below head
## height. Ceiling pipes and light fixtures are above that and are decoration.
func _audit_meshes(node: Node, solids: Dictionary, missing: Array) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh is BoxMesh:
				var size: Vector3 = (mi.mesh as BoxMesh).size
				var gpos: Vector3 = mi.global_position
				var top := gpos.y + size.y * 0.5
				if top < HEAD_HEIGHT and not _inside_solid(mi):
					var key := "%.2f|%.2f|%.2f" % [gpos.x, gpos.y, gpos.z]
					if not solids.has(key):
						missing.append("%s %s" % [key, size])
		_audit_meshes(child, solids, missing)


## Union of every collision layer used by solid geometry in the level.
func _solid_layers(node: Node, acc: int) -> int:
	for child in node.get_children():
		if child is StaticBody3D:
			acc |= (child as StaticBody3D).collision_layer
		acc = _solid_layers(child, acc)
	return acc


## Stations carry their own collider on the body itself, so their visual child
## boxes are already covered.
func _inside_solid(node: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if p is StaticBody3D:
			return true
		p = p.get_parent()
	return false


# ---------------------------------------------------------------- walking

func _walk_into(main: Node, from: Vector3, yaw: float, secs: float) -> Vector3:
	main.player.active = true
	main.player.global_position = from
	main.player.velocity = Vector3.ZERO
	main.player.rotation.y = yaw
	await _frames(3)
	Input.action_press("move_forward")
	await _frames(int(secs * 60.0))
	Input.action_release("move_forward")
	await _frames(3)
	return main.player.global_position


func _nav_offset(main: Node, p: Vector3) -> float:
	var map: RID = main.level.nav_region.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return 99.0
	var snapped := NavigationServer3D.map_get_closest_point(map, p)
	return Vector2(snapped.x - p.x, snapped.z - p.z).length()


# ---------------------------------------------------------------- run

func _ready() -> void:
	print("=== collision test ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	main.ui.play_requested.emit()
	await _frames(90)
	main.monster.set_active(false)

	# ---- is every object actually solid? --------------------------------
	var solids := {}
	_collect_solids(main.level, solids)
	print("  %d static bodies in the level" % solids.size())
	_check(solids.size() > 30, "the level has collision bodies (%d)" % solids.size())

	var missing: Array = []
	_audit_meshes(main.level, solids, missing)
	_check(missing.is_empty(),
		"every object below head height is solid (%d missing: %s)" % [missing.size(), missing.slice(0, 4)])

	var pmask: int = main.player.collision_mask
	var mmask: int = main.monster.collision_mask
	_check(pmask & 1 != 0, "player collides with level geometry (mask %d)" % pmask)
	_check(mmask & 1 != 0, "creature collides with level geometry (mask %d)" % mmask)

	var all_layers := _solid_layers(main.level, 0)
	_check(mmask & all_layers == all_layers,
		"creature collides with every solid layer (mask %d vs solids %d)" % [mmask, all_layers])

	# ---- the player must not walk through things ------------------------
	# Room A spans x 1..19: face the west wall from four metres away.
	var west := await _walk_into(main, Vector3(5.0, 0.1, 4.0), PI * 0.5, 2.5)
	_check(west.x > 1.0, "walking into the west wall stops outside it (x=%.2f)" % west.x)

	# the wardrobe stands at x 12.85..14.15, z 1.25..1.95
	var wardrobe := await _walk_into(main, Vector3(13.5, 0.1, 4.6), 0.0, 2.5)
	_check(wardrobe.z > 1.9, "walking into the wardrobe stops outside it (z=%.2f)" % wardrobe.z)

	# ---- the creature stays on the walkable mesh ------------------------
	main.player.global_position = Vector3(5.0, 0.1, 4.0)
	main.monster.global_position = Vector3(30.0, 0.1, 4.0)
	main.monster.set_active(true)
	main.monster.state = Monster.St.CHASE
	var worst := 0.0
	var reached := false
	var path_finished := false
	# the creature is deliberately slow now, so give it room to cross the building
	for i in 1200:
		await get_tree().physics_frame
		worst = maxf(worst, _nav_offset(main, main.monster.global_position))
		if main.monster.global_position.distance_to(main.player.global_position) < 1.5:
			reached = true
			break
		if main.monster.agent.is_navigation_finished():
			path_finished = true
			break
	_check(worst < 1.0, "the creature never leaves the walkable mesh while hunting (worst %.2f m)" % worst)
	_check(reached or path_finished, "the creature reaches the player's room across the building (distance %.2f m)" % main.monster.global_position.distance_to(main.player.global_position))

	# ---- a grab in a corner must not stage it inside the wall -----------
	main.monster.set_active(false)
	# nose against the west wall, staring straight into it
	main.player.global_position = Vector3(1.6, 0.1, 4.0)
	main.player.rotation.y = PI * 0.5
	await _frames(4)
	var spot: Vector3 = main.monster.stage_spot_for(main.player, 1.75)
	_check(spot.x > 1.2, "a corner grab stages it outside the wall (x=%.2f)" % spot.x)
	_check(_nav_offset(main, spot) < 0.9, "the grab staging spot is on walkable ground")
	_check(spot.distance_to(main.player.global_position) > 1.0, "the grab staging spot is not inside you")

	print("=== %d passed, %d failed ===" % [_pass, _fail])
	print("RESULT: ", "OK" if _fail == 0 else "FAILURES")
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)