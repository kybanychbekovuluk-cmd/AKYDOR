class_name CorridorLight
extends Node3D
## One ceiling tube in the corridor: a fixture mesh plus a single OmniLight3D.
## Shadows are opt-in per light so a long corridor does not pay for dozens of
## shadow maps. All the knobs live in the Inspector.

enum Mode { STEADY, SLOW_FLICKER, FAST_FLICKER, DEAD }

@export_group("Light")
@export var mode: Mode = Mode.STEADY
@export var light_energy := 1.35
@export var light_range := 5.6
@export var light_color := Color(0.72, 0.8, 0.92)
@export var cast_shadow := false
@export var fixture_length := 1.25

@export_group("Flicker")
## How long the tube can stay dark during one glitch, in seconds.
@export var blackout_min := 0.28
@export var blackout_max := 0.9

var light: OmniLight3D
var dead := false

var _base_energy := 1.0
var _tube_mat: StandardMaterial3D
var _tube_energy := 2.2
var _next := 0.0
var _off_for := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_base_energy = light_energy
	_build()
	if mode == Mode.DEAD:
		kill()
	else:
		_next = _rng.randf_range(0.6, 5.0)


func _build() -> void:
	var housing := MeshInstance3D.new()
	housing.name = "Fixture"
	var box := BoxMesh.new()
	box.size = Vector3(0.26, 0.1, fixture_length)
	housing.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.17, 0.18)
	mat.roughness = 0.7
	mat.metallic = 0.4
	housing.material_override = mat
	add_child(housing)

	var tube := MeshInstance3D.new()
	tube.name = "Tube"
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(0.15, 0.03, fixture_length * 0.86)
	tube.mesh = tmesh
	_tube_mat = StandardMaterial3D.new()
	_tube_mat.albedo_color = light_color
	_tube_mat.emission_enabled = true
	_tube_mat.emission = light_color
	_tube_mat.emission_energy_multiplier = _tube_energy
	tube.material_override = _tube_mat
	tube.position.y = -0.06
	add_child(tube)

	light = OmniLight3D.new()
	light.name = "Omni"
	light.position.y = -0.28
	light.light_energy = _base_energy
	light.omni_range = light_range
	light.omni_attenuation = 1.3
	light.light_color = light_color
	light.shadow_enabled = cast_shadow
	light.shadow_bias = 0.06
	add_child(light)


func _process(delta: float) -> void:
	if light == null or dead or mode == Mode.STEADY:
		return
	if _off_for > 0.0:
		_off_for -= delta
		if _off_for <= 0.0:
			_restore()
		return
	_next -= delta
	if _next > 0.0:
		return
	_blackout()
	if mode == Mode.FAST_FLICKER:
		_next = _rng.randf_range(0.35, 2.2)
	else:
		_next = _rng.randf_range(1.8, 6.5)


func _blackout() -> void:
	if mode == Mode.FAST_FLICKER:
		_off_for = _rng.randf_range(0.04, 0.16)
	else:
		_off_for = _rng.randf_range(blackout_min, blackout_max)
	light.light_energy = 0.0
	if _tube_mat != null:
		_tube_mat.emission_energy_multiplier = 0.02


func _restore() -> void:
	light.light_energy = _base_energy
	if _tube_mat != null:
		_tube_mat.emission_energy_multiplier = _tube_energy


## One-way death. The tube dies and never comes back, which is the point.
func kill(fade: float = 0.18) -> void:
	if dead or light == null:
		return
	dead = true
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, fade)
	if _tube_mat != null:
		tw.parallel().tween_property(_tube_mat, "emission_energy_multiplier", 0.0, fade)
	if cast_shadow:
		light.shadow_enabled = false
