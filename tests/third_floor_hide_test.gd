extends Node
## Regression checks for the third-floor route and hide-spot stability.

var _pass: int = 0
var _fail: int = 0

func _check(condition: bool, label: String) -> void:
	if condition:
		_pass += 1
		print("PASS | ", label)
	else:
		_fail += 1
		print("FAIL | ", label)

var _root_game: Node3D
var _level: LevelBuilder
var _player: Player

func _ready() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _run() -> void:
	GameState.reset_run()
	GameState.floor_index = 2
	_root_game = Node3D.new()
	add_child(_root_game)
	_level = LevelBuilder.new()
	_level.floor_index = 2
	_root_game.add_child(_level)
	_player = Player.new()
	_root_game.add_child(_player)
	await _frames(20)

	var map: RID = _level.nav_region.get_navigation_map()
	var start: Vector3 = _level.player_spawn()
	var exit_pos: Vector3 = _level.exit_door.global_position + Vector3(0, 0.05, -0.8)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, start, exit_pos, true)
	_check(path.size() > 2, "floor three spawn has a navmesh route to the exit (%d points)" % path.size())
	_check(_level.hide_spots.size() >= 4, "beds and wardrobes exist as interactables")

	_player.global_position = _level.hide_spots[0].global_position + Vector3(0, 0.0, 1.0)
	_player.active = true
	_player.toggle_hide_spot(_level.hide_spots[0])
	await _frames(10)
	var seated_y: float = _player.global_position.y
	_check(_player.hidden_in_furniture and seated_y > -0.1 and seated_y < 0.3,
		"player stays at floor height inside wardrobe (y=%.2f)" % seated_y)
	_player.leave_hide_spot()
	await _frames(3)
	_check(_player.global_position.y > -0.1 and _player.global_position.y < 0.3,
		"leaving wardrobe returns player to floor, not below it")
	_check(_player.global_position.distance_to(_level.player_spawn()) < 25.0,
		"leaving wardrobe keeps player inside the building bounds")
	print("=== %d passed, %d failed ===" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
