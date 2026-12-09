extends Node
## Hanging bodies replace the old corridor wall pipes, stay visual-only, and
## some of them still twitch.
## Run:  godot --headless --path . res://tests/hanging_victims_test.tscn

const HangingVictimScript := preload("res://scripts/hanging_victim.gd")

var _pass := 0
var _fail := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  | ", label)
	else:
		_fail += 1
		print("  FAIL  | ", label)


func _collect_bodies(node: Node, out: Array) -> void:
	if node.get_script() == HangingVictimScript:
		out.append(node)
	for child in node.get_children():
		_collect_bodies(child, out)


func _has_collider(node: Node) -> bool:
	if node is CollisionObject3D:
		return true
	for child in node.get_children():
		if _has_collider(child):
			return true
	return false


func _ready() -> void:
	print("=== hanging victims test ===")
	var level := LevelBuilder.new()
	level.floor_index = 0
	add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame

	var bodies: Array = []
	_collect_bodies(level, bodies)
	_check(bodies.size() >= 8, "corridor walls have hanging people (%d)" % bodies.size())

	var living := 0
	var dead := 0
	var blocked := 0
	for body in bodies:
		if body.alive:
			living += 1
		else:
			dead += 1
		if _has_collider(body):
			blocked += 1
		_check(body.position.y > 2.8, "%s hangs from the ceiling (y=%.2f)" % [body.name, body.position.y])
	_check(living >= 2, "some of them are still moving (%d)" % living)
	_check(dead >= 2, "some of them are already dead (%d)" % dead)
	_check(blocked == 0, "none of them block the player")

	var leftover_pipe := false
	for mi in level.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh is BoxMesh:
			var size: Vector3 = (mesh as BoxMesh).size
			var pos: Vector3 = (mi as MeshInstance3D).global_position
			# old wall/ceiling pipe runs were long thin boxes along the halls
			if pos.y > 2.6 and minf(size.x, minf(size.y, size.z)) < 0.16 and maxf(size.x, size.z) > 25.0:
				leftover_pipe = true
	_check(not leftover_pipe, "the unused metal runs on the walls are gone")

	print("=== %d passed, %d failed ===" % [_pass, _fail])
	print("RESULT: ", "OK" if _fail == 0 else "FAILURES")
	await get_tree().process_frame
	get_tree().quit(0 if _fail == 0 else 1)
