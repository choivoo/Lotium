class_name TerrainWorld
extends Node3D
## Streams Blender-authored terrain chunks around a target (the player).
##  - Render: chunk meshes within `view_radius` (Chebyshev, in chunks), threaded loads,
##    instantiation budgeted per frame; a sunk low-res `far` mesh covers everything else.
##  - Collision: ConcavePolygonShape3D built from the heightmap with the *same* triangle
##    pattern as the Blender mesh (what you see = what you stand on), on worker threads.
##  - Props: per-chunk scatter list from terrain.json, spawned in small batches.
## Queries: `height_at(x, z)` is exact against the triangle surface.

signal chunk_shown(coord: Vector2i)
signal chunk_hidden(coord: Vector2i)

@export_dir var terrain_dir: String = "res://assets/terrain/hushwold"
@export var target_path: NodePath
@export var view_radius: int = 2
@export var collision_radius: int = 1
@export var unload_margin: int = 1
@export var update_interval: float = 0.1
@export var instantiations_per_frame: int = 1
@export var props_per_frame: int = 24
@export var prop_visibility_end: float = 260.0

const PROP_SCENES: Dictionary = {
	"tree_broadleaf": "res://assets/models/environment/tree_broadleaf.glb",
	"tree_pine": "res://assets/models/environment/tree_pine.glb",
	"rock_boulder": "res://assets/models/environment/rock_boulder.glb",
}
const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")

var meta: Dictionary = {}
var heights: PackedFloat32Array
var samples: int = 0
var spacing: float = 2.0
var origin: Vector2 = Vector2.ZERO
var chunk_cells: int = 64
var chunk_count: int = 8
var chunk_size: float = 128.0

var _target: Node3D
var _timer: float = 0.0
var _visual: Dictionary = {}      # Vector2i -> {"state": int, "node": Node3D, "path": String}
var _collision: Dictionary = {}   # Vector2i -> StaticBody3D, or _CollisionJob while building
var _prop_queue: Array = []       # [coord, Array of entries]
var _prop_scenes: Dictionary = {}
var _last_center: Vector2i = Vector2i(-9999, -9999)

enum ChunkState { REQUESTED, SHOWN }


class _CollisionJob:
	extends RefCounted
	var task_id: int = -1
	var faces: PackedVector3Array


func _ready() -> void:
	_load_meta()
	_spawn_far_mesh()
	_spawn_water()
	for kind: String in PROP_SCENES:
		_prop_scenes[kind] = load(PROP_SCENES[kind])
	if not target_path.is_empty():
		_target = get_node(target_path) as Node3D
	if _target:
		prepare_area(_target.global_position)
	var dt: Node = get_node_or_null(^"/root/DebugTools")
	if dt:
		dt.call(&"add_watch", "terrain", debug_summary)


func _exit_tree() -> void:
	for coord: Vector2i in _collision:
		var v: Variant = _collision[coord]
		if v is _CollisionJob:
			WorkerThreadPool.wait_for_task_completion((v as _CollisionJob).task_id)


func set_target(t: Node3D) -> void:
	_target = t
	_last_center = Vector2i(-9999, -9999)
	prepare_area(t.global_position)


## Builds collision around `pos` synchronously (spawn, teleport, load) so nothing falls through.
func prepare_area(pos: Vector3) -> void:
	for coord: Vector2i in _coords_around(chunk_at(pos), collision_radius):
		var v: Variant = _collision.get(coord)
		if v is _CollisionJob:
			WorkerThreadPool.wait_for_task_completion((v as _CollisionJob).task_id)
			_collision[coord] = _make_body(coord, (v as _CollisionJob).faces)
		elif v == null:
			_build_collision_now(coord)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0 and _target:
		_timer = update_interval
		_update_streaming()
	_poll_visual_loads()
	_poll_collision_jobs()
	_spawn_props_budgeted()


# --- data ----------------------------------------------------------------------

func _load_meta() -> void:
	var text: String = FileAccess.get_file_as_string(terrain_dir.path_join("terrain.json"))
	meta = JSON.parse_string(text) as Dictionary
	assert(not meta.is_empty(), "terrain.json missing in %s" % terrain_dir)
	samples = int(meta["samples"])
	spacing = float(meta["spacing"])
	origin = Vector2(float(meta["origin"][0]), float(meta["origin"][1]))
	chunk_cells = int(meta["chunk_cells"])
	chunk_count = int(meta["chunks"])
	chunk_size = chunk_cells * spacing
	heights = FileAccess.get_file_as_bytes(terrain_dir.path_join("height.r32")).to_float32_array()
	assert(heights.size() == samples * samples, "height.r32 size mismatch")


func sample(i: int, j: int) -> float:
	return heights[clampi(j, 0, samples - 1) * samples + clampi(i, 0, samples - 1)]


## Exact height of the rendered/collided triangle surface at world (x, z).
func height_at(x: float, z: float) -> float:
	var gx: float = clampf((x - origin.x) / spacing, 0.0, samples - 1.001)
	var gz: float = clampf((z - origin.y) / spacing, 0.0, samples - 1.001)
	var i: int = int(gx)
	var j: int = int(gz)
	var fx: float = gx - i
	var fz: float = gz - j
	var a: float = sample(i, j)
	var b: float = sample(i + 1, j)
	var c: float = sample(i, j + 1)
	var d: float = sample(i + 1, j + 1)
	if (i + j) % 2 == 0:  # diagonal b-c
		if fx + fz <= 1.0:
			return a + (b - a) * fx + (c - a) * fz
		return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)
	# diagonal a-d
	if fx >= fz:
		return a + (b - a) * fx + (d - b) * fz
	return a + (c - a) * fz + (d - c) * fx


func landmark(name: String) -> Vector3:
	var l: Array = meta["landmarks"][name]
	return Vector3(l[0], l[1], l[2])


func chunk_at(pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(int(floor((pos.x - origin.x) / chunk_size)), 0, chunk_count - 1),
		clampi(int(floor((pos.z - origin.y) / chunk_size)), 0, chunk_count - 1))


func chunk_origin(coord: Vector2i) -> Vector3:
	return Vector3(origin.x + coord.x * chunk_size, 0.0, origin.y + coord.y * chunk_size)


func _coords_around(c: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var p := Vector2i(c.x + dx, c.y + dz)
			if p.x >= 0 and p.y >= 0 and p.x < chunk_count and p.y < chunk_count:
				out.append(p)
	# nearest first so the player's own chunk always streams in first
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
	return out


# --- streaming -------------------------------------------------------------------

func _update_streaming() -> void:
	var c: Vector2i = chunk_at(_target.global_position)
	if c == _last_center:
		return
	_last_center = c
	for coord: Vector2i in _coords_around(c, view_radius):
		if not _visual.has(coord):
			var path: String = terrain_dir.path_join("chunk_%d_%d.glb" % [coord.x, coord.y])
			ResourceLoader.load_threaded_request(path, "PackedScene", false, ResourceLoader.CACHE_MODE_REUSE)
			_visual[coord] = {"state": ChunkState.REQUESTED, "node": null, "path": path}
	for coord: Vector2i in _coords_around(c, collision_radius):
		if not _collision.has(coord):
			_start_collision_job(coord)
	for coord: Vector2i in _visual.keys():
		if _cheb(coord, c) > view_radius + unload_margin:
			_unload_visual(coord)
	for coord: Vector2i in _collision.keys():
		if _cheb(coord, c) > collision_radius + unload_margin and _collision[coord] is StaticBody3D:
			(_collision[coord] as StaticBody3D).queue_free()
			_collision.erase(coord)


func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _poll_visual_loads() -> void:
	var budget: int = instantiations_per_frame
	for coord: Vector2i in _visual:
		if budget <= 0:
			return
		var entry: Dictionary = _visual[coord]
		if entry["state"] != ChunkState.REQUESTED:
			continue
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(entry["path"])
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var packed: PackedScene = ResourceLoader.load_threaded_get(entry["path"]) as PackedScene
			var node: Node3D = packed.instantiate() as Node3D
			node.name = "Chunk_%d_%d" % [coord.x, coord.y]
			node.position = chunk_origin(coord)
			add_child(node)
			entry["node"] = node
			entry["state"] = ChunkState.SHOWN
			budget -= 1
			var list: Array = (meta["scatter"] as Dictionary).get("%d_%d" % [coord.x, coord.y], [])
			if not list.is_empty():
				_prop_queue.append([coord, list.duplicate()])
			chunk_shown.emit(coord)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("[terrain] failed to load %s" % entry["path"])
			entry["state"] = ChunkState.SHOWN


func _unload_visual(coord: Vector2i) -> void:
	var entry: Dictionary = _visual[coord]
	if entry["node"]:
		(entry["node"] as Node).queue_free()
	elif entry["state"] == ChunkState.REQUESTED:
		ResourceLoader.load_threaded_get(entry["path"])  # drain the request
	_visual.erase(coord)
	for k: int in range(_prop_queue.size() - 1, -1, -1):
		if _prop_queue[k][0] == coord:
			_prop_queue.remove_at(k)
	chunk_hidden.emit(coord)


func _spawn_props_budgeted() -> void:
	var budget: int = props_per_frame
	while budget > 0 and not _prop_queue.is_empty():
		var job: Array = _prop_queue[0]
		var coord: Vector2i = job[0]
		var list: Array = job[1]
		var parent: Node3D = _visual.get(coord, {}).get("node") as Node3D
		if parent == null:
			_prop_queue.pop_front()
			continue
		while budget > 0 and not list.is_empty():
			var e: Array = list.pop_back()
			var packed: PackedScene = _prop_scenes.get(e[0]) as PackedScene
			if packed:
				var p: Node3D = packed.instantiate() as Node3D
				p.position = Vector3(e[1], e[2], e[3]) - parent.position
				p.rotation.y = e[4]
				p.scale = Vector3.ONE * float(e[5])
				parent.add_child(p)
				_set_visibility_range(p)
			budget -= 1
		if list.is_empty():
			_prop_queue.pop_front()


func _set_visibility_range(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).visibility_range_end = prop_visibility_end
		(n as GeometryInstance3D).visibility_range_end_margin = 20.0
	for child: Node in n.get_children():
		_set_visibility_range(child)


# --- collision -------------------------------------------------------------------

func _start_collision_job(coord: Vector2i) -> void:
	var job := _CollisionJob.new()
	job.task_id = WorkerThreadPool.add_task(_build_faces.bind(coord, job), false, "terrain collision")
	_collision[coord] = job


func _poll_collision_jobs() -> void:
	for coord: Vector2i in _collision.keys():
		var v: Variant = _collision[coord]
		if v is _CollisionJob and WorkerThreadPool.is_task_completed((v as _CollisionJob).task_id):
			var job: _CollisionJob = v as _CollisionJob
			WorkerThreadPool.wait_for_task_completion(job.task_id)
			_collision[coord] = _make_body(coord, job.faces)


func _build_collision_now(coord: Vector2i) -> void:
	if _collision.has(coord):
		return
	var job := _CollisionJob.new()
	_build_faces(coord, job)
	_collision[coord] = _make_body(coord, job.faces)


## Thread-safe: reads `heights` only. Triangle pattern must match hushwold.py grid_mesh().
func _build_faces(coord: Vector2i, job: _CollisionJob) -> void:
	var faces := PackedVector3Array()
	faces.resize(chunk_cells * chunk_cells * 6)
	var k: int = 0
	var i0: int = coord.x * chunk_cells
	var j0: int = coord.y * chunk_cells
	for j: int in range(j0, j0 + chunk_cells):
		var z0: float = origin.y + j * spacing
		var z1: float = z0 + spacing
		for i: int in range(i0, i0 + chunk_cells):
			var x0: float = origin.x + i * spacing
			var x1: float = x0 + spacing
			var a := Vector3(x0, heights[j * samples + i], z0)
			var b := Vector3(x1, heights[j * samples + i + 1], z0)
			var c := Vector3(x0, heights[(j + 1) * samples + i], z1)
			var d := Vector3(x1, heights[(j + 1) * samples + i + 1], z1)
			if (i + j) % 2 == 0:
				faces[k] = a; faces[k + 1] = b; faces[k + 2] = c
				faces[k + 3] = b; faces[k + 4] = d; faces[k + 5] = c
			else:
				faces[k] = a; faces[k + 1] = b; faces[k + 2] = d
				faces[k + 3] = a; faces[k + 4] = d; faces[k + 5] = c
			k += 6
	job.faces = faces


func _make_body(coord: Vector2i, faces: PackedVector3Array) -> StaticBody3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "Collision_%d_%d" % [coord.x, coord.y]
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


# --- far mesh & water ----------------------------------------------------------------

func _spawn_far_mesh() -> void:
	var packed: PackedScene = load(terrain_dir.path_join("far.glb")) as PackedScene
	var far: Node3D = packed.instantiate() as Node3D
	far.name = "FarTerrain"
	far.position = Vector3(origin.x, 0.0, origin.y)
	add_child(far)
	for n: Node in far.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spawn_water() -> void:
	for w: Dictionary in meta.get("water", []):
		var surface: float = float(w["surface"])
		var depth: float = float(w["depth"])
		var radius: float = float(w["radius"])
		var extent: float = radius * 2.0 if radius > 0.0 else 4000.0
		var center := Vector3(float(w["center"][0]), surface - depth * 0.5, float(w["center"][1]))
		var vol := WaterVolume.new()
		vol.name = String(w["name"])
		vol.size = Vector3(extent, depth, extent)
		vol.position = center
		add_child(vol)
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(extent, extent)
		var subdiv: int = 48 if radius > 0.0 else 8
		plane.subdivide_width = subdiv
		plane.subdivide_depth = subdiv
		mi.mesh = plane
		var mat := ShaderMaterial.new()
		mat.shader = WATER_SHADER
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, depth * 0.5, 0.0)
		vol.add_child(mi)


# --- debug -----------------------------------------------------------------------------

func shown_chunk_count() -> int:
	var n: int = 0
	for coord: Vector2i in _visual:
		if _visual[coord]["state"] == ChunkState.SHOWN:
			n += 1
	return n


func collision_chunk_count() -> int:
	var n: int = 0
	for coord: Vector2i in _collision:
		if _collision[coord] is StaticBody3D:
			n += 1
	return n


func debug_summary() -> String:
	return "chunks %d/%d  col %d  props queued %d" % [shown_chunk_count(), _visual.size(), collision_chunk_count(), _prop_queue.size()]
