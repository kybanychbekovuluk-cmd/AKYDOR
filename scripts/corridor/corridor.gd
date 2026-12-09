 extends Node3D
## Entry point for res://scenes/corridor.tscn.
##
## Wires the three subsystems together and drops the existing player controller
## at the mouth of the corridor. This scene does not touch the main game: it is
## a standalone playable corridor.

@export_group("Player")
@export var player_spawn := Vector3(0.0, 0.05, -2.0)
@export var player_yaw := 0.0
@export var capture_mouse := true

@onready var geometry: Node3D = $Geometry
@onready var player: Player = $Player
@onready var audio: Node3D = $Audio
@onready var events: Node3D = $Events


func _ready() -> void:
	player.global_position = player_spawn
	player.rotation.y = player_yaw
	player.reset_look()
	player.active = true
	player.flashlight_on = true

	events.setup(player, geometry, audio)
	audio.setup(geometry, player)

	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Escape always gives the cursor back. A captured mouse with no way out traps
## the player inside the game window.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
