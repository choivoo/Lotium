extends State
## Free climbing on any steep surface. Movement is in the wall plane, re-aligned to the surface
## normal every frame so curved rock works. Stamina drains only while moving.
## Jump = climb jump (burst in input direction), Sprint = let go, top edge = mantle.

var player: Player
var _normal: Vector3 = Vector3.BACK
var _jump_timer: float = 0.0
var _jump_dir: Vector3 = Vector3.ZERO


func enter(_previous: StringName, msg: Dictionary) -> void:
	player = actor as Player
	_normal = msg.get("normal", -player.facing())
	_jump_timer = 0.0
	player.velocity = Vector3.ZERO
	player.is_sprinting = false
	player.visual.rotation.y = atan2(-_normal.x, -_normal.z)


func physics_update(delta: float) -> void:
	var cfg: PlayerConfig = player.config
	var raw: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward") \
		if player.input_enabled else Vector2.ZERO  # y>0 = up the wall
	var into_wall: Vector3 = -_normal
	var right: Vector3 = into_wall.cross(Vector3.UP).normalized()
	var up: Vector3 = _normal.cross(right).normalized()

	if player.input_enabled and Input.is_action_just_pressed(&"sprint"):
		_let_go(1.5)
		return

	if _jump_timer > 0.0:
		_jump_timer -= delta
	elif player.consume_jump_buffer():
		if player.stamina.drain(cfg.climb_jump_cost):
			var d: Vector2 = raw if raw.length() > 0.2 else Vector2(0.0, 1.0)  # wall-up (Vector2.UP is screen-up = -y)
			_jump_dir = (right * d.x + up * d.y).normalized()
			_jump_timer = cfg.climb_jump_time
		else:
			_let_go(0.5)
			return

	var move: Vector3
	if _jump_timer > 0.0:
		move = _jump_dir * (cfg.climb_jump_distance / cfg.climb_jump_time)
	else:
		move = (right * raw.x + up * raw.y) * cfg.climb_speed
		if raw.length() > 0.1 and not player.stamina.drain(cfg.climb_cost_per_sec * delta):
			_let_go(0.8)
			return

	# hold onto the surface: small push into the wall keeps contact, slide handles geometry
	player.velocity = move + into_wall * 1.5
	player.move()

	var chest: Dictionary = player.probe_wall(into_wall)
	if chest.is_empty():
		var going_up: bool = move.dot(Vector3.UP) > 0.1
		if going_up and _try_mantle(into_wall):
			return
		_let_go(0.0)
		return
	_normal = _normal.slerp(chest["normal"] as Vector3, 1.0 - exp(-20.0 * delta)).normalized()
	player.visual.rotation.y = lerp_angle(player.visual.rotation.y, atan2(-_normal.x, -_normal.z), 1.0 - exp(-15.0 * delta))

	# reached the top while still holding the wall at chest: head is clear -> mantle
	if move.dot(Vector3.UP) > 0.1 and player.probe_wall(into_wall, Player.HEAD_HEIGHT).is_empty():
		if _try_mantle(into_wall):
			return

	# climbing down onto ground
	if player.is_on_floor() and raw.y < -0.1:
		transition_to(&"Ground")


func _try_mantle(into_wall: Vector3) -> bool:
	var flat: Vector3 = Vector3(into_wall.x, 0.0, into_wall.z).normalized()
	var above: Vector3 = player.global_position + Vector3.UP * (Player.HEAD_HEIGHT + 0.6) + flat * 0.7
	var hit: Dictionary = player.ray(above, above + Vector3.DOWN * 1.6)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return false
	# make sure the standing spot is free
	transition_to(&"Mantle", {"target": hit["position"] as Vector3 + Vector3.UP * 0.02})
	return true


func _let_go(push_back: float) -> void:
	player.velocity = _normal * push_back
	transition_to(&"Air")
