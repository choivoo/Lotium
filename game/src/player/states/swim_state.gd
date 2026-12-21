extends State
## Surface swimming. Floats with a damped spring at the surface, slow steerable movement,
## stamina-costed dash stroke (Sprint). Running out of stamina = drown -> safe respawn.

var player: Player
var _dash_cooldown: float = 0.0


func enter(_previous: StringName, _msg: Dictionary) -> void:
	player = actor as Player
	player.is_sprinting = false
	player.velocity.y = maxf(player.velocity.y, -3.0)  # splash absorbs the fall
	_dash_cooldown = 0.0


func physics_update(delta: float) -> void:
	var cfg: PlayerConfig = player.config
	var depth: float = player.water_depth()
	if depth < 0.0:
		transition_to(&"Air")
		return

	var input: Vector3 = player.get_move_input()
	var moving: bool = input.length() > 0.1
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)

	if moving and not player.stamina.drain(cfg.swim_cost_per_sec * delta):
		_drown()
		return
	if player.input_enabled and Input.is_action_just_pressed(&"sprint") and _dash_cooldown <= 0.0:
		if not player.stamina.drain(cfg.swim_dash_cost):
			_drown()
			return
		var dir: Vector3 = input.normalized() if moving else player.facing()
		player.velocity.x = dir.x * cfg.swim_dash_speed
		player.velocity.z = dir.z * cfg.swim_dash_speed
		_dash_cooldown = 0.45
	if player.stamina.exhausted and not player.stamina.infinite:
		_drown()
		return

	player.steer_horizontal(input.normalized() * cfg.swim_speed * input.length(),
		cfg.swim_accel, cfg.swim_decel, delta)
	player.face_direction(input, delta)

	# damped spring toward floating depth
	var err: float = depth - cfg.swim_float_depth  # >0: too deep
	player.velocity.y += (err * 28.0 - player.velocity.y * 6.0) * delta
	player.move()

	if player.try_grab_wall(input if player.is_on_wall() else Vector3.ZERO):
		return
	if player.is_on_floor() and depth < cfg.swim_exit_depth:
		transition_to(&"Ground")


func _drown() -> void:
	player.respawn_to_safe(DamageInfo.create(4, DamageInfo.Kind.DROWN))
