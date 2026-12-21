extends State
## Scarf glide: steady forward drift, steerable, slow descent, boosted by updrafts.

var player: Player
var _dir: Vector3


func enter(_previous: StringName, _msg: Dictionary) -> void:
	player = actor as Player
	var h := Vector3(player.velocity.x, 0.0, player.velocity.z)
	_dir = h.normalized() if h.length() > 0.5 else player.facing()
	player.is_sprinting = false


func physics_update(delta: float) -> void:
	var cfg: PlayerConfig = player.config
	if player.consume_jump_buffer() or not player.stamina.drain(cfg.glide_cost_per_sec * delta):
		transition_to(&"Air")
		return

	var input: Vector3 = player.get_move_input()
	if input.length() > 0.1:
		var angle: float = _dir.signed_angle_to(input.normalized(), Vector3.UP)
		var max_turn: float = deg_to_rad(cfg.glide_turn_rate_deg) * delta
		_dir = _dir.rotated(Vector3.UP, clampf(angle, -max_turn, max_turn))
	# pushing "back" relative to heading brakes, forward keeps cruise speed
	var throttle: float = clampf(0.75 + 0.25 * input.normalized().dot(_dir) * input.length(), 0.35, 1.0)
	var target_h: Vector3 = _dir * cfg.glide_speed * throttle
	var h := Vector3(player.velocity.x, 0.0, player.velocity.z).move_toward(target_h, cfg.glide_accel * delta)
	player.velocity.x = h.x
	player.velocity.z = h.z

	var lift: float = UpdraftArea.total_lift_at(player.global_position)
	if lift > 0.0:
		player.velocity.y = minf(player.velocity.y + lift * delta, 9.0)
	else:
		player.velocity.y = move_toward(player.velocity.y, -cfg.glide_fall_speed, 18.0 * delta)
	player.face_direction(_dir, delta)
	player.move()

	if player.should_swim():
		transition_to(&"Swim")
	elif player.is_on_floor():
		transition_to(&"Ground")
	elif player.try_grab_wall(_dir if player.is_on_wall() else Vector3.ZERO):
		return
