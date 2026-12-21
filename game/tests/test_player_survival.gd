extends PlayerTestBase
## Fall damage, water, drowning, void respawn.

func _drop_from(height: float) -> void:
	player.teleport(Vector3(0, height, 10))
	var t: int = 0
	while player.state_machine.current_name() == &"Air" and t < 600:
		await physics_frames(1)
		t += 1
	await physics_frames(2)


func _add_lake() -> WaterVolume:
	var w := WaterVolume.new()
	w.size = Vector3(20, 4, 20)
	world.add_child(w)
	w.global_position = Vector3(-15, 1.0, 15)  # surface y=3 (lake floats above the floor in this test)
	_box(Vector3(-15, -0.5 - 0.01, 15), Vector3(20, 1, 20))
	return w


func test_small_fall_no_damage() -> void:
	await _drop_from(cfg.fall_safe_height - 1.0)
	check(player.health.hp == player.health.max_hp, "no damage (hp %d)" % player.health.hp)


func test_medium_fall_damages() -> void:
	await _drop_from(cfg.fall_safe_height + 6.0)
	check(player.health.hp < player.health.max_hp, "took damage")
	check(player.health.hp > 0, "not lethal")


func test_lethal_fall_respawns() -> void:
	var spawn: Vector3 = player.last_safe_position
	await _drop_from(cfg.fall_lethal_height + 5.0)
	check(player.health.hp == player.health.max_hp, "revived full (placeholder death flow)")
	check(player.global_position.distance_to(spawn) < 1.5, "back at safe spot")


func test_god_mode_blocks_fall_damage() -> void:
	player.health.invulnerable = true
	await _drop_from(cfg.fall_safe_height + 10.0)
	check(player.health.hp == player.health.max_hp, "god mode")


func test_falling_into_water_swims_without_damage() -> void:
	_add_lake()
	player.teleport(Vector3(-15, 20, 15))
	await seconds(2.5)
	check(player.state_machine.current_name() == &"Swim", "swimming (%s)" % player.state_machine.current_name())
	check(player.health.hp == player.health.max_hp, "water cancels fall damage")
	check_near(player.water_depth(), cfg.swim_float_depth, 0.2, "floating depth")


func test_swim_drains_and_drowns() -> void:
	_add_lake()
	player.teleport(Vector3(-15, 3.5, 15))
	await seconds(1.5)
	player.stamina.current = 2.0
	Input.action_press(&"move_forward")
	await seconds(1.5)
	check(player.water_depth() < 0.0, "respawned out of water (depth %.2f)" % player.water_depth())
	check(player.health.hp == player.health.max_hp - 4, "drown penalty one heart (hp %d)" % player.health.hp)


func test_swim_dash_costs_stamina() -> void:
	_add_lake()
	player.teleport(Vector3(-15, 3.5, 15))
	await seconds(1.5)
	var s0: float = player.stamina.current
	Input.action_press(&"sprint")
	await physics_frames(2)
	check_near(s0 - player.stamina.current, cfg.swim_dash_cost, 0.5, "dash cost")
	check(player.horizontal_speed() > cfg.swim_speed, "dash burst speed %.2f" % player.horizontal_speed())


func test_void_respawn() -> void:
	await seconds(0.8)  # let safe position settle
	player.teleport(Vector3(200, cfg.kill_plane_y + 2.0, 200))
	await seconds(0.5)
	check(player.global_position.y > -1.0, "respawned from void (y=%.2f)" % player.global_position.y)
