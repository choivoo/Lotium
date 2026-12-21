extends State
## Scripted ledge climb: rise, then step forward onto the ledge. Short and non-interruptible.

var player: Player
var _start: Vector3
var _target: Vector3
var _t: float = 0.0


func enter(_previous: StringName, msg: Dictionary) -> void:
	player = actor as Player
	_start = player.global_position
	_target = msg["target"]
	_t = 0.0
	player.velocity = Vector3.ZERO


func physics_update(delta: float) -> void:
	_t = minf(_t + delta / player.config.mantle_time, 1.0)
	# two-phase path: vertical first (ease-out), horizontal catches up in the second half
	var v: float = 1.0 - pow(1.0 - minf(_t * 1.6, 1.0), 3.0)
	var h: float = smoothstep(0.35, 1.0, _t)
	var pos := Vector3(lerpf(_start.x, _target.x, h), lerpf(_start.y, _target.y, v), lerpf(_start.z, _target.z, h))
	player.global_position = pos
	if _t >= 1.0:
		player.velocity = Vector3.ZERO
		transition_to(&"Ground")
