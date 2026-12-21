extends PlayerTestBase
## Climb / mantle / glide contract.

func _run_into_climb_wall() -> void:
	player.teleport(Vector3(20, 0.1, -15))
	await seconds(0.3)
	Input.action_press(&"move_forward")
	var t: int = 0
	while player.state_machine.current_name() != &"Climb" and t < 120:
		await physics_frames(1)
		t += 1


func test_running_into_wall_starts_climb() -> void:
	await _run_into_climb_wall()
	check(player.state_machine.current_name() == &"Climb", "grabbed wall (state %s)" % player.state_machine.current_name())


func test_climb_speed_and_stamina() -> void:
	await _run_into_climb_wall()
	var y0: float = player.global_position.y
	var s0: float = player.stamina.current
	await seconds(1.0)
	check_near(player.global_position.y - y0, cfg.climb_speed, 0.25, "climb 1s height")
	check_near(s0 - player.stamina.current, cfg.climb_cost_per_sec, 1.5, "climb 1s stamina")


func test_idle_on_wall_costs_nothing() -> void:
	await _run_into_climb_wall()
	Input.action_release(&"move_forward")
	await seconds(0.8)  # pass regen delay window too
	var s0: float = player.stamina.current
	var y0: float = player.global_position.y
	await seconds(1.0)
	check(player.state_machine.current_name() == &"Climb", "still holding wall")
	check(player.stamina.current >= s0, "no drain while idle on wall")
	check_near(player.global_position.y, y0, 0.05, "no sliding while idle")


func test_climb_to_top_and_mantle() -> void:
	player.stamina.infinite = true
	await _run_into_climb_wall()
	var t: int = 0
	while not (player.state_machine.current_name() == &"Ground" and player.global_position.y > 11.0) and t < 900:
		await physics_frames(1)
		t += 1
	check(player.global_position.y > 11.9, "standing on top (y=%.2f, state %s)" % [player.global_position.y, player.state_machine.current_name()])


func test_stamina_out_falls_off() -> void:
	await _run_into_climb_wall()
	player.stamina.current = 3.0
	await seconds(0.6)
	check(player.state_machine.current_name() in [&"Air", &"Ground"], "fell off when exhausted (%s)" % player.state_machine.current_name())


func test_let_go_with_sprint() -> void:
	await _run_into_climb_wall()
	await seconds(0.5)
	Input.action_release(&"move_forward")
	Input.action_press(&"sprint")
	await physics_frames(2)
	check(player.state_machine.current_name() == &"Air", "let go (%s)" % player.state_machine.current_name())


func test_climb_jump_moves_further() -> void:
	await _run_into_climb_wall()
	await seconds(0.2)
	Input.action_release(&"move_forward")
	await physics_frames(2)
	var y0: float = player.global_position.y
	var s0: float = player.stamina.current
	Input.action_press(&"jump")
	for i: int in 20:
		await physics_frames(1)
		if OS.get_environment("TRACE") != "":
			print("  t%d %s y=%.2f vy=%.2f buf=%.2f" % [i, player.state_machine.current_name(), player.global_position.y, player.velocity.y, player.jump_buffer_timer])
	Input.action_release(&"jump")
	check_near(player.global_position.y - y0, cfg.climb_jump_distance, 0.3, "climb jump distance")
	check_near(s0 - player.stamina.current, cfg.climb_jump_cost, 1.0, "climb jump cost")


func _jump_off_tower() -> void:
	_box(Vector3(-20, 10, 0), Vector3(4, 20, 4))  # top y=20
	player.teleport(Vector3(-20, 20.1, 0))
	await seconds(0.3)
	Input.action_press(&"move_back")  # toward +Z off the edge
	while player.is_on_floor():
		await physics_frames(1)
	await seconds(0.3)


func test_glide_slows_fall_and_travels() -> void:
	await _jump_off_tower()
	Input.action_press(&"jump")
	await physics_frames(2)
	Input.action_release(&"jump")
	check(player.state_machine.current_name() == &"Glide", "gliding (%s)" % player.state_machine.current_name())
	var z0: float = player.global_position.z
	await seconds(1.5)
	check(player.velocity.y > -cfg.glide_fall_speed - 0.3, "fall speed capped (vy=%.2f)" % player.velocity.y)
	check(player.global_position.z - z0 > 8.0, "glided forward (%.2f m)" % (player.global_position.z - z0))


func test_no_glide_near_ground() -> void:
	Input.action_press(&"jump")
	await physics_frames(1)
	Input.action_release(&"jump")
	while player.velocity.y > -0.5:
		await physics_frames(1)
	Input.action_press(&"jump")
	await physics_frames(2)
	check(player.state_machine.current_name() != &"Glide", "no glide at low height")


func test_updraft_lifts_glider() -> void:
	var u := UpdraftArea.new()
	world.add_child(u)
	u.global_position = Vector3(-20, 0, 8)
	u.radius = 12.0
	await _jump_off_tower()
	Input.action_press(&"jump")
	await physics_frames(2)
	Input.action_release(&"jump")
	Input.action_release(&"move_back")
	var y0: float = player.global_position.y
	await seconds(1.5)
	check(player.global_position.y > y0, "rose in updraft (dy=%.2f)" % (player.global_position.y - y0))
