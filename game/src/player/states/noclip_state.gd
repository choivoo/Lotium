extends State
## Debug fly mode: no collision, moves along camera view. Toggled by DebugTools (F5).

const SPEED: float = 14.0
const FAST_SPEED: float = 40.0

var player: Player


func enter(_previous: StringName, _msg: Dictionary) -> void:
	player = actor as Player
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector3.ZERO


func exit(_next: StringName) -> void:
	player.collision_layer = 1 << 1
	player.collision_mask = 1


func physics_update(delta: float) -> void:
	var input: Vector3 = player.get_move_input()
	var vertical: float = 0.0
	if Input.is_action_pressed(&"jump"):
		vertical += 1.0
	if Input.is_key_pressed(KEY_CTRL):
		vertical -= 1.0
	var speed: float = FAST_SPEED if player.wants_sprint() else SPEED
	player.global_position += (input + Vector3.UP * vertical) * speed * delta
	player.face_direction(input, delta)
