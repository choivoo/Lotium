extends State
## Jumping and falling. Handles coyote jump, variable jump height and landing.

var player: Player
var _jump_held_phase: bool = false
var _peak_y: float = 0.0


func enter(_previous: StringName, msg: Dictionary) -> void:
	player = actor as Player
	_jump_held_phase = bool(msg.get("jumped", false))
	_peak_y = player.global_position.y


func physics_update(delta: float) -> void:
	var cfg: PlayerConfig = player.config

	# coyote jump: walked off a ledge but pressed jump within the grace window
	if player.coyote_timer > 0.0 and player.consume_jump_buffer():
		player.do_jump()
		_jump_held_phase = true

	# variable jump height: releasing early cuts upward speed once
	if _jump_held_phase and player.velocity.y > 0.0 and not Input.is_action_pressed(&"jump"):
		player.velocity.y *= cfg.jump_cut_multiplier
		_jump_held_phase = false
	if player.velocity.y <= 0.0:
		_jump_held_phase = false

	# open glider: jump pressed while falling with enough clearance
	# (buffer is only consumed when gliding is possible, so near-ground presses stay buffered for landing)
	if cfg.glide_unlocked and player.velocity.y < 0.0 and player.jump_buffer_timer > 0.0 \
			and player.stamina.can_use() and player.distance_to_ground() > cfg.glide_min_height:
		player.consume_jump_buffer()
		transition_to(&"Glide")
		return

	if player.should_swim():
		transition_to(&"Swim")
		return

	player.apply_gravity(delta)

	var input: Vector3 = player.get_move_input()
	var cur_speed: float = player.horizontal_speed()
	# air control can redirect but never exceeds the speed you took off with (or run speed)
	var cap: float = maxf(cur_speed, cfg.run_speed * input.length())
	player.steer_horizontal(input.normalized() * cap if input.length() > 0.0 else Vector3.ZERO,
		cfg.air_accel, cfg.air_decel, delta)
	player.face_direction(input, delta)

	if player.velocity.y < 3.0 and player.try_grab_wall(input):
		return

	player.move()
	_peak_y = maxf(_peak_y, player.global_position.y)

	if player.is_on_floor() and player.velocity.y <= 0.0:
		player.on_landed(_peak_y - player.global_position.y)
		transition_to(&"Ground")


func fall_height() -> float:
	return _peak_y - player.global_position.y
