extends Node3D
## TEMPORARY dev scene: photographs the monster to check scale/alpha/grounding.


func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.02, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.62, 0.68)
	e.ambient_light_energy = 1.4
	we.environment = e
	add_child(we)

	# floor to check the feet line up with the ground
	var floor_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(20, 0.2, 20)
	floor_mi.mesh = bm
	floor_mi.position = Vector3(0, -0.1, 0)
	floor_mi.material_override = _mat(Color(0.45, 0.45, 0.45))
	add_child(floor_mi)

	var names: Array[String] = ["Idle", "Walker", "Screamer"]
	var xs: Array[float] = [-2.5, 0.0, 2.7]
	for i in 3:
		var m := Monster.new()
		m.name = names[i]
		add_child(m)
		m.global_position = Vector3(xs[i], 0, 0)
		m.rotation.y = PI # the rig faces -Z, so turn it to look at the camera
		m.set_physics_process(false)
		m.set_process(false)

	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.current = true
	add_child(cam)
	cam.look_at_from_position(Vector3(0.1, 1.8, 5.4), Vector3(0.1, 1.3, 0), Vector3.UP)

	var l := SpotLight3D.new()
	l.light_energy = 9.0
	l.spot_range = 30.0
	l.spot_angle = 62.0
	add_child(l)
	l.look_at_from_position(Vector3(0.1, 2.3, 5.0), Vector3(0.1, 1.3, 0), Vector3.UP)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


## Drives the three rigs by hand: idle, mid-stride, and the scream pose.
func _process(delta: float) -> void:
	var idle := get_node_or_null("Idle") as Monster
	if idle != null:
		idle.model.animate(delta, 0.0, MonsterModel.Mode.IDLE)
	var walker := get_node_or_null("Walker") as Monster
	if walker != null:
		walker.model.animate(delta, 2.1, MonsterModel.Mode.WALK)
	var screamer := get_node_or_null("Screamer") as Monster
	if screamer != null:
		screamer.model.set_scream(0.62)