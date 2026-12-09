class_name Interactable
extends StaticBody3D
## A chore station (or the exit door) the player can hold [E] on.

signal activated(id: String)

var task_id: String = ""
var display_name: String = ""
var prompt: String = "Hold [E]"
var locked_message: String = "It won't budge."
var hold_time: float = 3.0
var kind: String = "task" # "task" | "exit" | "hide"
var locked: bool = false
var done: bool = false
var glow_color: Color = Color(0.45, 0.72, 1.0)
var hide_position: Vector3 = Vector3.ZERO
var exit_offset: Vector3 = Vector3(0.0, 0.0, 0.85)
var hide_type: String = "wardrobe"

var label: Label3D

var _glow: OmniLight3D
var _meshes: Array[MeshInstance3D] = []
var _t: float = 0.0


func add_visual(mi: MeshInstance3D) -> void:
	_meshes.append(mi)


func add_glow(pos: Vector3, energy: float = 0.9, glow_range: float = 5.0) -> void:
	_glow = OmniLight3D.new()
	_glow.position = pos
	_glow.light_color = glow_color
	_glow.light_energy = energy
	_glow.omni_range = glow_range
	_glow.omni_attenuation = 1.1
	add_child(_glow)


func add_label(text: String, pos: Vector3, color: Color) -> void:
	label = Label3D.new()
	label.text = text
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.outline_modulate = Color(0, 0, 0, 0.85)
	label.outline_size = 8
	label.font_size = 48
	label.pixel_size = 0.0035
	label.no_depth_test = true
	add_child(label)


func can_activate() -> bool:
	if kind == "hide":
		return not locked and not done
	if done or locked:
		return false
	# The exit stays chained until every chore is finished.
	if kind == "exit" and not GameState.all_tasks_done():
		return false
	return true


func is_available() -> bool:
	return kind == "hide" or not done


func set_hide_occupied(value: bool) -> void:
	locked = value
	if label != null:
		label.text = "ЗАНЯТО" if value else "СПРЯТАТЬСЯ [E]"
	if _glow != null:
		_glow.light_energy = 0.0


func activate() -> void:
	if kind == "hide":
		var player_node: Node = get_tree().get_first_node_in_group("player")
		if player_node is Player:
			(player_node as Player).toggle_hide_spot(self)
		return
	if done:
		return
	done = true
	if _glow != null:
		_glow.light_energy = 0.0
	for mi in _meshes:
		var mat := mi.material_override
		if mat is StandardMaterial3D:
			var copy := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			copy.albedo_color = Color(0.32, 0.52, 0.3)
			copy.emission_enabled = true
			copy.emission = Color(0.12, 0.4, 0.14)
			copy.emission_energy_multiplier = 0.7
			mi.material_override = copy
	if label != null:
		label.text = "[ГОТОВО] " + display_name
		label.modulate = Color(0.45, 1.0, 0.5)
	activated.emit(task_id)


func _process(delta: float) -> void:
	if _glow == null or done or kind == "hide":
		return
	_t += delta
	if kind == "exit":
		_update_exit_visual()
	_glow.light_energy = 0.6 + 0.35 * sin(_t * 2.1)


## Red while the exit is still chained shut, green once you may leave.
func _update_exit_visual() -> void:
	var unlocked := GameState.all_tasks_done()
	var col := Color(0.25, 1.0, 0.35) if unlocked else Color(1.0, 0.3, 0.2)
	if _glow.light_color != col:
		_glow.light_color = col
		_glow.light_energy = 1.4 if unlocked else 0.9
	if label != null:
		var text := "ВЫХОД" if unlocked else "ВЫХОД (заперто)"
		if label.text != text:
			label.text = text
		label.modulate = Color(0.55, 1.0, 0.6) if unlocked else Color(1.0, 0.45, 0.4)
