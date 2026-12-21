class_name UpdraftArea
extends Area3D
## Rising air column. Lifts gliding players (and later light physics objects).
## Fire on grass spawns temporary updrafts through the element system.

static var _active: Array[UpdraftArea] = []

@export var lift: float = 26.0        ## upward acceleration at the base (m/s²)
@export var height: float = 30.0      ## lift fades out toward the top
@export var radius: float = 3.0


func _enter_tree() -> void:
	_active.append(self)


func _exit_tree() -> void:
	_active.erase(self)


func lift_at(pos: Vector3) -> float:
	var local: Vector3 = pos - global_position
	if local.y < -1.0 or local.y > height:
		return 0.0
	var r: float = Vector2(local.x, local.z).length()
	if r > radius:
		return 0.0
	return lift * (1.0 - smoothstep(height * 0.6, height, local.y)) * (1.0 - smoothstep(radius * 0.7, radius, r))


static func total_lift_at(pos: Vector3) -> float:
	var total: float = 0.0
	for u: UpdraftArea in _active:
		total += u.lift_at(pos)
	return total
