extends State
## Idle / walk / run / sprint on the floor.

var player: Player


func enter(_previous: StringName, _msg: Dictionary) -> void:
	player = actor as Player
	player.last_floor_y = player.global_position.y


func physics_update(delta: float) -> void:
	var cfg: PlayerConfig = player.config
	var input: Vector3 = player.get_move_input()
	var tilt: float = input.length()

	player.is_sprinting = player.wants_sprint() and tilt > 0.1 and player.stamina.can_use()
	var target_speed: float
	if player.is_sprinting:
		player.stamina.drain(cfg.sprint_cost_per_sec * delta)
		target_speed = cfg.sprint_speed
	elif tilt >= cfg.run_threshold:
		target_speed = lerpf(cfg.walk_speed, cfg.run_speed, inverse_lerp(cfg.run_threshold, 1.0, tilt))
	else:
		target_speed = cfg.walk_speed * tilt / cfg.run_threshold

	var dir: Vector3 = input.normalized() if tilt > 0.0 else Vector3.ZERO
	player.steer_horizontal(dir * target_speed, cfg.ground_accel, cfg.ground_decel, delta)
	player.face_direction(dir, delta)

	if player.consume_jump_buffer():
		if player.is_sprinting:
			player.stamina.drain(cfg.jump_sprint_cost)
		player.do_jump()
		player.move()
		transition_to(&"Air", {"jumped": true})
		return

	player.velocity.y = -0.1  # keep contact so floor snapping/slope detection stay stable
	player.move()
	if not player.is_on_floor():
		player.coyote_timer = cfg.coyote_time
		player.velocity.y = 0.0
		transition_to(&"Air")
