extends TestCase
## Terrain contract: mesh == heightmap == collision, streaming stays bounded, player can live on it.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")

var terrain: TerrainWorld
var probe: Node3D


func before_each() -> void:
	world = Node3D.new()
	add_child(world)
	probe = Node3D.new()
	world.add_child(probe)
	terrain = TerrainWorld.new()
	world.add_child(terrain)
	probe.global_position = terrain.landmark("monastery")
	terrain.set_target(probe)


func after_each() -> void:
	world.queue_free()
	await physics_frames(2)


func _ray_down(x: float, z: float) -> float:
	var from := Vector3(x, 400.0, z)
	var q := PhysicsRayQueryParameters3D.create(from, Vector3(x, -100.0, z))
	var hit: Dictionary = terrain.get_world_3d().direct_space_state.intersect_ray(q)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).y


func test_collision_matches_height_query() -> void:
	await physics_frames(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var c: Vector3 = terrain.landmark("monastery")
	var worst: float = 0.0
	for k: int in 300:
		var x: float = c.x + rng.randf_range(-120.0, 120.0)
		var z: float = c.z + rng.randf_range(-120.0, 120.0)
		var hit: float = _ray_down(x, z)
		if is_nan(hit):
			failures.append("no collision at %.1f, %.1f" % [x, z])
			return
		worst = maxf(worst, absf(hit - terrain.height_at(x, z)))
	check(worst < 0.02, "collision vs height_at max error %.4f m" % worst)


func test_chunk_mesh_matches_heightmap() -> void:
	for coord: Vector2i in [Vector2i(0, 0), Vector2i(3, 4), Vector2i(5, 2), Vector2i(7, 7)]:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = doc.append_from_file(ProjectSettings.globalize_path(
			terrain.terrain_dir.path_join("chunk_%d_%d.glb" % [coord.x, coord.y])), state)
		check(err == OK, "gltf parse %s" % coord)
		var mesh: ImporterMesh = (state.get_meshes()[0] as GLTFMesh).mesh
		var verts: PackedVector3Array = mesh.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]
		var o: Vector3 = terrain.chunk_origin(coord)
		var bad: int = 0
		for v: Vector3 in verts:
			var h: float = terrain.height_at(o.x + v.x, o.z + v.z)
			if absf(v.y - h) > 0.01 and absf(v.y - (h - 4.0)) > 0.01:  # surface or skirt
				bad += 1
		check(bad == 0, "chunk %s: %d/%d vertices off the heightmap" % [coord, bad, verts.size()])


func test_streaming_bounded_and_follows() -> void:
	var path: Array[Vector3] = [Vector3(-400, 0, -400), Vector3(0, 0, 0), Vector3(400, 0, 300)]
	for p: Vector3 in path:
		probe.global_position = p
		for i: int in 240:
			await get_tree().process_frame
		var c: Vector2i = terrain.chunk_at(p)
		var r: int = terrain.view_radius
		var expected: int = 0
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var q := Vector2i(c.x + dx, c.y + dz)
				if q.x >= 0 and q.y >= 0 and q.x < terrain.chunk_count and q.y < terrain.chunk_count:
					expected += 1
					check(terrain.get_node_or_null("Chunk_%d_%d" % [q.x, q.y]) != null, "chunk %s shown near %s" % [q, p])
		var limit: int = (2 * (r + terrain.unload_margin) + 1) * (2 * (r + terrain.unload_margin) + 1)
		check(terrain.shown_chunk_count() <= limit, "bounded: %d chunks (limit %d)" % [terrain.shown_chunk_count(), limit])
		check(terrain.collision_chunk_count() <= 25, "collision bounded: %d" % terrain.collision_chunk_count())


func test_player_walks_on_terrain() -> void:
	var player: Player = PLAYER_SCENE.instantiate() as Player
	world.add_child(player)
	var spawn: Vector3 = terrain.landmark("monastery")
	player.teleport(spawn)
	terrain.set_target(player)
	player.teleported.connect(terrain.prepare_area)
	await seconds(0.5)
	check(player.is_on_floor(), "grounded at spawn")
	(player.get_node(^"CameraRig") as CameraRig).set_yaw(0.0)
	Input.action_press(&"move_forward")
	var worst: float = 0.0
	for i: int in 180:
		await physics_frames(1)
		if player.is_on_floor():
			var p: Vector3 = player.global_position
			worst = maxf(worst, absf(p.y - terrain.height_at(p.x, p.z)))
	Input.action_release(&"move_forward")
	check(player.global_position.distance_to(spawn) > 8.0, "walked away from spawn")
	check(worst < 0.25, "feet stay on surface (max gap %.3f)" % worst)


func test_lake_is_swimmable() -> void:
	var player: Player = PLAYER_SCENE.instantiate() as Player
	world.add_child(player)
	var lake: Dictionary = terrain.meta["water"][0]
	var p := Vector3(float(lake["center"][0]), float(lake["surface"]) + 3.0, float(lake["center"][1]))
	terrain.prepare_area(p)
	player.teleport(p)
	await seconds(2.0)
	check(player.state_machine.current_name() == &"Swim", "swimming in the lake (%s)" % player.state_machine.current_name())


func test_collision_build_time() -> void:
	var t0: int = Time.get_ticks_usec()
	var job := TerrainWorld._CollisionJob.new()
	terrain._build_faces(Vector2i(4, 4), job)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	print("        collision faces for one chunk: %.1f ms (worker thread)" % ms)
	check(job.faces.size() == terrain.chunk_cells * terrain.chunk_cells * 6, "face count")
