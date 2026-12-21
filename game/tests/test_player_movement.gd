extends TestCase
## Movement feel contract: these numbers are the tuning targets in PlayerConfig.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")

var player: Player
var cfg: PlayerConfig


func before_each() -> void:
	world = Node3D.new()
	add_child(world)
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))           # floor top y=0
	_box(Vector3(0, 2.0, -40), Vector3(6, 4, 20))           # ledge top y=4, spans z -50..-30
	player = PLAYER_SCENE.instantiate() as Player
	world.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	cfg = player.config
	(player.get_node(^"CameraRig") as CameraRig).set_yaw(0.0)  # forward = -Z, deterministic
	await physics_frames(10)


func after_each() -> void:
	world.queue_free()


func _box(center: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	s.shape = shape
	b.add_child(s)
	b.position = center
	world.add_child(b)


func _ramp(angle_deg: float, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 0.5, 30)
	s.shape = shape
	b.add_child(s)
	b.position = at
	b.rotation.x = deg_to_rad(angle_deg)  # rising toward -Z
	world.add_child(b)


func test_spawn_lands_on_ground() -> void:
	check(player.is_on_floor(), "player grounded after spawn")
	check(player.state_machine.current_name() == &"Ground", "state Ground, got %s" % player.state_machine.current_name())


func test_jump_reaches_target_height() -> void:
	var y0: float = player.global_position.y
	Input.action_press(&"jump")
	var peak: float = y0
	for i: int in 90:
		await physics_frames(1)
		peak = maxf(peak, player.global_position.y)
	check_near(peak - y0, cfg.jump_height, cfg.jump_height * 0.06, "full jump height")
	check(player.is_on_floor(), "landed again")


func test_jump_airtime_matches_config() -> void:
	Input.action_press(&"jump")
	await physics_frames(2)
	var frames: int = 2
	while not player.is_on_floor() and frames < 200:
		await physics_frames(1)
		frames += 1
	var expected: float = cfg.jump_time_to_peak + cfg.jump_time_to_ground
	check_near(frames / 60.0, expected, 0.06, "air time")


func test_short_hop_is_lower() -> void:
	var y0: float = player.global_position.y
	Input.action_press(&"jump")
	await physics_frames(4)
	Input.action_release(&"jump")
	var peak: float = y0
	for i: int in 60:
		await physics_frames(1)
		peak = maxf(peak, player.global_position.y)
	check(peak - y0 < cfg.jump_height * 0.6, "short hop %.2f should be < 60%% of full" % (peak - y0))
	check(peak - y0 > 0.2, "short hop still leaves ground (%.2f)" % (peak - y0))


func test_reaches_run_speed_quickly() -> void:
	Input.action_press(&"move_forward")
	await seconds(0.2)
	check(player.horizontal_speed() >= cfg.run_speed * 0.95,
		"run speed within 0.2s (got %.2f)" % player.horizontal_speed())


func test_stops_quickly() -> void:
	Input.action_press(&"move_forward")
	await seconds(0.5)
	Input.action_release(&"move_forward")
	await seconds(0.15)
	check(player.horizontal_speed() < 0.05, "stopped within 0.15s (got %.2f)" % player.horizontal_speed())


func test_analog_walk_speed() -> void:
	Input.action_press(&"move_forward", 0.4)
	await seconds(0.5)
	var dz: float = InputMap.action_get_deadzone(&"move_forward")
	var tilt: float = (0.4 - dz) / (1.0 - dz)  # Input.get_vector remaps past the deadzone
	var expected: float = cfg.walk_speed * tilt / cfg.run_threshold
	check_near(player.horizontal_speed(), expected, 0.15, "analog walk speed")


func test_sprint_faster_and_drains_stamina() -> void:
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await seconds(0.6)
	check(player.horizontal_speed() > cfg.run_speed + 1.0, "sprint faster than run (%.2f)" % player.horizontal_speed())
	check(player.stamina.current < player.stamina.max_stamina, "stamina drained")


func test_exhaustion_blocks_sprint_until_full() -> void:
	player.stamina.current = 1.0
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await seconds(0.3)
	check(player.stamina.exhausted, "exhausted after draining")
	await seconds(0.5)
	check(player.horizontal_speed() <= cfg.run_speed + 0.05, "no sprint while exhausted (%.2f)" % player.horizontal_speed())
	Input.action_release(&"sprint")
	await seconds(6.0)
	check(not player.stamina.exhausted, "recovered after refilling")


func test_jump_buffer_on_landing() -> void:
	Input.action_press(&"jump")
	await physics_frames(1)
	Input.action_release(&"jump")
	# wait until falling and close to ground, then press slightly early
	while player.velocity.y > -1.0 or player.global_position.y > 0.35:
		await physics_frames(1)
	Input.action_press(&"jump")
	await physics_frames(1)
	Input.action_release(&"jump")
	await seconds(0.25)
	check(player.global_position.y > 0.4, "buffered jump fired on landing (y=%.2f)" % player.global_position.y)


func _walk_off_ledge() -> void:
	player.teleport(Vector3(0, 4.1, -48))
	await seconds(0.3)
	Input.action_press(&"move_back")  # toward +Z, ledge edge at z=-30
	while player.is_on_floor() or player.state_machine.current_name() == &"Ground":
		await physics_frames(1)


func test_coyote_jump_inside_window() -> void:
	await _walk_off_ledge()
	await physics_frames(int(cfg.coyote_time * 60.0 * 0.5))
	Input.action_press(&"jump")
	await physics_frames(3)
	check(player.velocity.y > 0.0, "coyote jump accepted (vy=%.2f)" % player.velocity.y)


func test_no_coyote_jump_after_window() -> void:
	await _walk_off_ledge()
	await physics_frames(int(cfg.coyote_time * 60.0) + 4)
	Input.action_press(&"jump")
	await physics_frames(3)
	check(player.velocity.y < 0.0, "late jump rejected (vy=%.2f)" % player.velocity.y)


func test_walkable_slope() -> void:
	_ramp(35.0, Vector3(10, 0, 0))
	player.teleport(Vector3(10, 0.1, 3))
	await seconds(0.4)
	var y0: float = player.global_position.y
	Input.action_press(&"move_forward")
	await seconds(1.2)
	check(player.global_position.y > y0 + 2.0, "climbed 35° slope (dy=%.2f)" % (player.global_position.y - y0))


func test_steep_slope_not_walkable() -> void:
	_ramp(60.0, Vector3(-10, 0, 0))
	player.teleport(Vector3(-10, 0.1, 3))
	await seconds(0.3)
	Input.action_press(&"move_forward")
	await seconds(1.5)
	check(player.global_position.y < 2.0, "cannot walk up 60° (y=%.2f)" % player.global_position.y)
