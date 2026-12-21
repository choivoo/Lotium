class_name World
extends Node3D
## 초록 손길(Verdant Reach) 지역: 결정적 절차 지형 + 하븐폴 마을 + 초원/숲/절벽/호수/고대 유적 던전.

const SEED := 20261221
const SIZE := 260.0
const STEP := 2.0
const DAY_LEN := 480.0

var noise = FastNoiseLite.new()
var noise2 = FastNoiseLite.new()
var player: Player
var companion: Creature
var hud: Node
var sun: DirectionalLight3D
var env: Environment
var rain: CPUParticles3D
var weather = "clear"
var weather_t = 120.0
var in_combat = false
var last_target: Unit
var boss: Boss
var boss_started = false
var gate: Node3D
var braziers: Array = []
var interactables: Array = []
var spawners: Array = []
var npcs: Array = []
var check_t = 0.0
var blocking = 0
var debug = false
var rng = RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = SEED
	noise.seed = SEED
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	noise2.seed = SEED + 7
	noise2.frequency = 0.03
	build_env()
	build_terrain()
	build_water()
	build_trees()
	build_town()
	build_ruins()
	build_cliff()
	build_landmarks()
	spawn_player()
	spawn_creatures()
	Game.quest_done.connect(_on_quest_done)

func ui_blocking() -> bool:
	return blocking > 0 or (hud and hud.is_blocking())

# ---------------- 지형 ----------------
static func smooth(a: float, b: float, x: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0) * clampf((x - a) / (b - a), 0.0, 1.0) * (3.0 - 2.0 * clampf((x - a) / (b - a), 0.0, 1.0))

func height(x: float, z: float) -> float:
	var h = noise.get_noise_2d(x, z) * 10.0 + noise2.get_noise_2d(x, z) * 1.5 + 2.0
	var p = Vector2(x, z)
	var flats = {"havenfall": [24.0, 1.0], "ruins": [30.0, 0.6], "meadow": [20.0, 2.0]}
	for k in flats.keys():
		var d = p.distance_to(DBc.PLACES[k])
		h = lerpf(h, flats[k][1], smooth(flats[k][0], flats[k][0] * 0.55, d))
	var dl = p.distance_to(DBc.PLACES.lake)
	h = lerpf(h, -5.0, smooth(20.0, 9.0, dl))
	# 절벽 고원 + 경사로
	var dc = p.distance_to(DBc.PLACES.cliff)
	h = lerpf(h, 16.0, smooth(15.0, 11.0, dc))
	var a = Vector2(48, -48)
	var b: Vector2 = DBc.PLACES.cliff + Vector2(-9, 7)
	var t = clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	var dr = p.distance_to(a + (b - a) * t)
	if dc > 9.0:
		h = lerpf(h, lerpf(height_base(a), 16.0, t), smooth(4.0, 2.5, dr))
	var edge = maxf(absf(x), absf(z))
	h += smooth(95.0, 125.0, edge) * 30.0
	return h

func height_base(p: Vector2) -> float:
	return noise.get_noise_2d(p.x, p.y) * 10.0 + 2.0

func road_dist(p: Vector2) -> float:
	var best = 999.0
	for k in ["meadow", "forest", "ruins", "lake"]:
		var a: Vector2 = DBc.PLACES.havenfall
		var b: Vector2 = DBc.PLACES[k]
		var t = clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + (b - a) * t))
	return best

func build_terrain() -> void:
	var n = int(SIZE / STEP) + 1
	var hs = PackedFloat32Array()
	hs.resize(n * n)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts = []
	for iz in n:
		for ix in n:
			var x = -SIZE / 2 + ix * STEP
			var z = -SIZE / 2 + iz * STEP
			var h = height(x, z)
			hs[iz * n + ix] = h / STEP
			verts.append(Vector3(x, h, z))
	for iz in n - 1:
		for ix in n - 1:
			var i = iz * n + ix
			var q = [verts[i], verts[i + 1], verts[i + n], verts[i + n + 1]]
			var nrm: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
			var c = ground_color(q[0], nrm)
			for v in [q[0], q[1], q[2], q[1], q[3], q[2]]:
				st.set_color(c)
				st.add_vertex(v)
	st.generate_normals()
	var mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.roughness = 0.95
	mi.material_override = m
	add_child(mi)
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	var shape = HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = hs
	col.shape = shape
	col.scale = Vector3(STEP, STEP, STEP)
	body.add_child(col)
	add_child(body)

func ground_color(v: Vector3, nrm: Vector3) -> Color:
	var p = Vector2(v.x, v.z)
	var slope = 1.0 - nrm.y
	var c = Color(0.38, 0.6, 0.3).lerp(Color(0.5, 0.66, 0.34), noise2.get_noise_2d(v.x * 3, v.z * 3) * 0.5 + 0.5)
	if p.distance_to(DBc.PLACES.forest) < 35:
		c = c.lerp(Color(0.25, 0.48, 0.25), 0.6)
	if p.distance_to(DBc.PLACES.meadow) < 22:
		c = c.lerp(Color(0.6, 0.8, 0.35), 0.5)
	if v.y < -0.8:
		c = Color(0.85, 0.8, 0.6)
	if p.distance_to(DBc.PLACES.ruins) < 30:
		c = c.lerp(Color(0.5, 0.5, 0.42), 0.55)
	if road_dist(p) < 2.5:
		c = Color(0.72, 0.6, 0.42)
	if slope > 0.35:
		c = Color(0.5, 0.47, 0.45)
	if v.y > 22:
		c = c.lerp(Color(0.95, 0.97, 1.0), 0.7)
	return c

func build_water() -> void:
	var w = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(50, 50)
	w.mesh = pm
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.55, 0.85, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	m.roughness = 0.1
	m.rim_enabled = true
	w.material_override = m
	w.position = Vector3(DBc.PLACES.lake.x, Player.WATER_Y, DBc.PLACES.lake.y)
	add_child(w)

func build_env() -> void:
	var we = WorldEnvironment.new()
	env = Environment.new()
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.55, 0.95)
	sm.sky_horizon_color = Color(0.75, 0.85, 1.0)
	sm.ground_horizon_color = Color(0.6, 0.7, 0.75)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.8)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.85, 1.0)
	env.fog_density = 0.0015
	env.glow_enabled = Game.settings.quality in ["high", "epic"]
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.2
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = Game.settings.quality != "low"
	sun.directional_shadow_max_distance = 60.0
	sun.light_energy = 1.2
	add_child(sun)
	rain = CPUParticles3D.new()
	rain.amount = 400 if Game.settings.quality != "low" else 120
	rain.lifetime = 1.2
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 1, 18)
	rain.direction = Vector3.DOWN
	rain.initial_velocity_min = 18
	rain.initial_velocity_max = 22
	rain.gravity = Vector3(0, -10, 0)
	var rm = BoxMesh.new()
	rm.size = Vector3(0.03, 0.5, 0.03)
	rain.mesh = rm
	rain.material_override = Models.mat(Color(0.7, 0.8, 1.0, 1), 0.3, 0.0)
	rain.emitting = false
	add_child(rain)

func build_trees() -> void:
	var pos = []
	var r = RandomNumberGenerator.new()
	r.seed = SEED + 1
	for i in 2600:
		var x = r.randf_range(-115, 115)
		var z = r.randf_range(-115, 115)
		var p = Vector2(x, z)
		var dens = 0.12 + (0.8 if p.distance_to(DBc.PLACES.forest) < 38 else 0.0)
		if r.randf() > dens:
			continue
		var ok = road_dist(p) > 4.0
		for k in ["havenfall", "meadow", "ruins", "lake", "cliff"]:
			if p.distance_to(DBc.PLACES[k]) < {"havenfall": 26, "meadow": 16, "ruins": 33, "lake": 22, "cliff": 16}[k]:
				ok = false
		if p.distance_to(DBc.PLACES.forest) < 7:
			ok = false
		if ok:
			pos.append(Vector3(x, height(x, z), z))
	var trunk = MultiMesh.new()
	trunk.transform_format = MultiMesh.TRANSFORM_3D
	trunk.mesh = Models.cyl(0.25, 3.0)
	trunk.instance_count = pos.size()
	var crown = MultiMesh.new()
	crown.transform_format = MultiMesh.TRANSFORM_3D
	crown.use_colors = true
	crown.mesh = Models.cone(1.8, 4.5)
	crown.instance_count = pos.size() * 2
	for i in pos.size():
		var s = r.randf_range(0.8, 1.4)
		var b = Basis.from_scale(Vector3.ONE * s).rotated(Vector3.UP, r.randf() * TAU)
		trunk.set_instance_transform(i, Transform3D(b, pos[i] + Vector3.UP * 1.4 * s))
		crown.set_instance_transform(i * 2, Transform3D(b, pos[i] + Vector3.UP * 3.8 * s))
		crown.set_instance_transform(i * 2 + 1, Transform3D(b.scaled(Vector3(0.75, 0.7, 0.75)), pos[i] + Vector3.UP * 5.6 * s))
		var g = Color(0.22, 0.5, 0.28).lerp(Color(0.4, 0.65, 0.3), r.randf())
		crown.set_instance_color(i * 2, g)
		crown.set_instance_color(i * 2 + 1, g.lightened(0.12))
	var t1 = MultiMeshInstance3D.new()
	t1.multimesh = trunk
	t1.material_override = Models.mat(Color(0.45, 0.32, 0.22))
	add_child(t1)
	var t2 = MultiMeshInstance3D.new()
	t2.multimesh = crown
	var cm = StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.vertex_color_is_srgb = true
	cm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	cm.rim_enabled = true
	cm.rim = 0.4
	t2.material_override = cm
	t2.visibility_range_end = 150.0
	add_child(t2)
	# 수풀/바위
	var rocks = MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	rocks.mesh = Models.sphere(0.8)
	rocks.instance_count = 160
	for i in 160:
		var x = r.randf_range(-110, 110)
		var z = r.randf_range(-110, 110)
		var b = Basis.from_scale(Vector3(r.randf_range(0.6, 2.0), r.randf_range(0.4, 1.0), r.randf_range(0.6, 2.0))).rotated(Vector3.UP, r.randf() * TAU)
		rocks.set_instance_transform(i, Transform3D(b, Vector3(x, height(x, z), z)))
	var rm = MultiMeshInstance3D.new()
	rm.multimesh = rocks
	rm.material_override = Models.mat(Color(0.55, 0.53, 0.5))
	add_child(rm)

func static_box(size: Vector3, pos: Vector3, c: Color, rot := 0.0, parent: Node = self) -> StaticBody3D:
	var b = StaticBody3D.new()
	var col = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = size
	col.shape = sh
	b.add_child(col)
	Models.part(b, Models.box(size), c, Vector3.ZERO)
	parent.add_child(b)
	b.position = pos
	b.rotation.y = rot
	return b

func build_town() -> void:
	var c: Vector2 = DBc.PLACES.havenfall
	var y = height(c.x, c.y)
	var houses = [[Vector3(-12, 0, -8), 0.3, Color(0.95, 0.9, 0.8), Color(0.75, 0.3, 0.3)], [Vector3(12, 0, -10), -0.4, Color(0.9, 0.85, 0.75), Color(0.3, 0.45, 0.75)],
		[Vector3(-14, 0, 10), 2.6, Color(0.93, 0.88, 0.78), Color(0.35, 0.6, 0.4)], [Vector3(14, 0, 12), 3.5, Color(0.88, 0.82, 0.72), Color(0.6, 0.35, 0.65)]]
	for h in houses:
		var hb = static_box(Vector3(7, 4, 6), Vector3(c.x, y + 2, c.y) + h[0], h[2], h[1])
		var roof = Models.part(hb, Models.cone(5.4, 3.0), h[3], Vector3(0, 3.5, 0), Vector3(1, 1, 0.85), Vector3(0, 45, 0))
		roof.mesh.radial_segments = 4
		Models.part(hb, Models.box(Vector3(1.2, 2.2, 0.1)), Color(0.45, 0.3, 0.2), Vector3(0, -0.9, 3.01))
		Models.part(hb, Models.box(Vector3(1.0, 1.0, 0.1)), Color(1.0, 0.9, 0.5), Vector3(2.0, 0.4, 3.01), Vector3.ONE, Vector3.ZERO, 0.8)
	# 광장 석상 (아니마 형상)
	var stat = static_box(Vector3(3, 1, 3), Vector3(c.x, y + 0.5, c.y), Color(0.7, 0.7, 0.68))
	var sm = Models.creature("baramgit")
	sm.scale = Vector3.ONE * 2.2
	sm.position.y = 0.5
	stat.add_child(sm)
	for mi in sm.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = Models.mat(Color(0.8, 0.82, 0.85))
	# 가로등
	for i in 6:
		var a = i * TAU / 6.0
		var lp = Vector3(c.x + cos(a) * 9, y, c.y + sin(a) * 9)
		Models.part(self, Models.cyl(0.08, 3.0), Color(0.25, 0.22, 0.2), lp + Vector3.UP * 1.5)
		Models.part(self, Models.sphere(0.25), Color(1.0, 0.85, 0.5), lp + Vector3.UP * 3.1, Vector3.ONE, Vector3.ZERO, 2.0)
	# NPC
	add_npc("rina", Vector3(3, y, 2), {"hair": 0, "hair_color": 2, "skin": 0, "eyes": 2, "outfit": 2}, [Vector3(3, y, 2), Vector3(-3, y, 4)])
	add_npc("merchant", Vector3(-8, y, -3), {"hair": 2, "hair_color": 1, "skin": 2, "eyes": 1, "outfit": 1}, [Vector3(-8, y, -3), Vector3(-10, y, -1)])
	add_npc("researcher", Vector3(9, y, -4), {"hair": 1, "hair_color": 3, "skin": 1, "eyes": 3, "outfit": 0}, [Vector3(9, y, -4), Vector3(8, y, -6)])
	# 작업대 / 숙소 침대 / 훈련 허수아비
	var bench = static_box(Vector3(2.2, 1, 1.1), Vector3(-6, y + 0.5, 6), Color(0.55, 0.4, 0.25))
	add_interact(bench, "craft", "P_CRAFT")
	var bed = static_box(Vector3(1.4, 0.6, 2.4), Vector3(-10.5, y + 0.3, 6.5), Color(0.85, 0.85, 0.95))
	add_interact(bed, "rest", "P_REST")
	var dummy = static_box(Vector3(0.6, 1.8, 0.6), Vector3(6, y + 0.9, 8), Color(0.75, 0.6, 0.35))
	add_interact(dummy, "train", "P_TRAIN")

func add_npc(id: String, pos: Vector3, look: Dictionary, path: Array) -> void:
	var c: Vector2 = DBc.PLACES.havenfall
	var n = StaticBody3D.new()
	var m = Models.human(look)
	m.get_node("body").get_node("arm_r").get_node("sword").queue_free()
	n.add_child(m)
	var col = CollisionShape3D.new()
	var cs = CapsuleShape3D.new()
	cs.radius = 0.4
	col.shape = cs
	col.position.y = 0.9
	n.add_child(col)
	var l = Label3D.new()
	l.text = tr("N_" + id)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.3
	l.font_size = 36
	l.outline_size = 8
	l.pixel_size = 0.01
	n.add_child(l)
	add_child(n)
	n.position = pos + Vector3(c.x, 0, c.y)
	n.set_meta("npc", id)
	n.set_meta("path", path.map(func(p): return p + Vector3(c.x, 0, c.y)))
	n.set_meta("label", l)
	npcs.append(n)
	add_interact(n, "talk_" + id, "P_TALK")

func add_interact(node: Node3D, kind: String, prompt: String) -> void:
	node.set_meta("kind", kind)
	node.set_meta("prompt", prompt)
	interactables.append(node)

func build_ruins() -> void:
	var c: Vector2 = DBc.PLACES.ruins
	var y = height(c.x, c.y)
	var stone = Color(0.62, 0.6, 0.55)
	var moss = Color(0.4, 0.55, 0.35)
	# 외벽 (북동쪽 입구)
	for i in 28:
		var a = i * TAU / 28.0
		if absf(wrapf(a - PI * 0.25, -PI, PI)) < 0.25:
			continue
		var p = Vector3(c.x + cos(a) * 24, y + 2.5, c.y + sin(a) * 24)
		static_box(Vector3(5.6, 5 + (i % 3), 1.5), p, stone if i % 4 else moss, -a + PI / 2)
	# 내부 기둥 + 안쪽 성소 벽 (게이트)
	for i in 8:
		var a = i * TAU / 8.0 + 0.2
		var p = Vector3(c.x + cos(a) * 15, y + 3, c.y + sin(a) * 15)
		var pil = static_box(Vector3(1.4, 6, 1.4), p, stone)
		Models.part(pil, Models.box(Vector3(1.8, 0.4, 1.8)), moss, Vector3(0, 3, 0))
	for i in 20:
		var a = i * TAU / 20.0
		if absf(wrapf(a - PI * 0.25, -PI, PI)) < 0.2:
			continue
		var p = Vector3(c.x + cos(a) * 11, y + 2, c.y + sin(a) * 11)
		static_box(Vector3(3.6, 4, 1.2), p, stone.darkened(0.1), -a + PI / 2)
	var ga = PI * 0.25
	gate = static_box(Vector3(4.2, 4, 0.8), Vector3(c.x + cos(ga) * 11, y + 2, c.y + sin(ga) * 11), Color(0.45, 0.4, 0.55), -ga + PI / 2)
	Models.part(gate, Models.box(Vector3(1.0, 1.0, 0.1)), Color(0.8, 0.6, 1.0), Vector3(0, 0.5, 0.45), Vector3.ONE, Vector3.ZERO, 2.0)
	if Game.is_done("m7"):
		gate.position.y -= 4.5
	# 화로 퍼즐 (원소 스위치)
	for sx in [-1, 1]:
		var off = Vector3(cos(ga), 0, sin(ga)) * 14 + Vector3(-sin(ga), 0, cos(ga)) * 4 * sx
		var br = static_box(Vector3(1.0, 1.2, 1.0), Vector3(c.x, y + 0.6, c.y) + off, Color(0.35, 0.33, 0.3))
		var fire = Models.part(br, Models.cone(0.45, 1.0), Color(1, 0.55, 0.15), Vector3(0, 1.1, 0), Vector3.ONE, Vector3.ZERO, 3.0)
		fire.visible = Game.is_done("m7")
		br.set_meta("lit", Game.is_done("m7"))
		br.set_meta("fire", fire)
		add_interact(br, "brazier", "P_BRAZIER")
		braziers.append(br)
	# 체크포인트 석판
	var cp = static_box(Vector3(1.2, 1.6, 0.4), Vector3(c.x, y, c.y) + Vector3(cos(ga), 0, sin(ga)) * 20 + Vector3.UP * 0.8, Color(0.6, 0.7, 0.9))
	add_interact(cp, "checkpoint", "P_CHECKPOINT")

func build_cliff() -> void:
	var c: Vector2 = DBc.PLACES.cliff
	var y = height(c.x, c.y)
	var nest = Models.part(self, Models.cyl(1.6, 0.5), Color(0.6, 0.45, 0.3), Vector3(c.x, y + 0.25, c.y))
	nest.name = "nest"

func build_landmarks() -> void:
	for k in DBc.FAST_TRAVEL:
		var p: Vector2 = DBc.PLACES[k] + Vector2(5, 5) if k != "havenfall" else Vector2(5, -14)
		var st = static_box(Vector3(1.2, 3.2, 1.2), Vector3(p.x, height(p.x, p.y) + 1.6, p.y), Color(0.55, 0.75, 0.95))
		Models.part(st, Models.sphere(0.45), Color(0.6, 0.9, 1.0), Vector3(0, 2.0, 0), Vector3.ONE, Vector3.ZERO, 2.0)
		st.set_meta("place", k)
		add_interact(st, "waystone", "P_WAYSTONE")
	# 열매 덤불(초원) / 약초(숲)
	var r = RandomNumberGenerator.new()
	r.seed = SEED + 3
	for i in 12:
		var p: Vector2 = DBc.PLACES.meadow + Vector2(r.randf_range(-15, 15), r.randf_range(-15, 15))
		spawn_pickup("berry", Vector3(p.x, height(p.x, p.y), p.y))
	for i in 10:
		var p: Vector2 = DBc.PLACES.forest + Vector2(r.randf_range(-25, 25), r.randf_range(-25, 25))
		spawn_pickup("herb", Vector3(p.x, height(p.x, p.y), p.y))
	for i in 4:
		var p: Vector2 = DBc.PLACES.ruins + Vector2(r.randf_range(-20, 20), r.randf_range(-20, 20))
		spawn_pickup("crystal", Vector3(p.x, height(p.x, p.y), p.y))

func spawn_pickup(item: String, pos: Vector3) -> void:
	var n = Node3D.new()
	add_child(n)
	n.position = pos
	match item:
		"berry":
			Models.part(n, Models.sphere(0.7), Color(0.3, 0.6, 0.3), Vector3(0, 0.5, 0), Vector3(1, 0.7, 1))
			for j in 5:
				Models.part(n, Models.sphere(0.12), Color(0.9, 0.2, 0.4), Vector3(cos(j) * 0.5, 0.7, sin(j) * 0.5), Vector3.ONE, Vector3.ZERO, 0.4, "fruit")
		"herb":
			for j in 4:
				Models.part(n, Models.cone(0.1, 0.6), Color(0.5, 0.9, 0.6), Vector3(cos(j) * 0.15, 0.3, sin(j) * 0.15), Vector3.ONE, Vector3(cos(j) * 20, 0, sin(j) * 20), 0.3)
		"crystal":
			Models.part(n, Models.cone(0.3, 1.0), Color(0.7, 0.55, 1.0), Vector3(0, 0.5, 0), Vector3.ONE, Vector3.ZERO, 1.5)
	n.set_meta("item", item)
	add_interact(n, "pickup", "P_PICK")

# ---------------- 스폰 ----------------
func spawn_player() -> void:
	player = Player.new()
	player.setup_world(self)
	var p: Array = Game.state.pos
	var pos = Vector3(p[0], p[1], p[2])
	pos.y = maxf(pos.y, height(pos.x, pos.z) + 0.5)
	player.position = pos
	add_child(player)
	player.checkpoint = pos
	spawn_companion()

func spawn_companion() -> void:
	if is_instance_valid(companion):
		companion.queue_free()
		companion = null
	var a = Game.active_id()
	if a == "":
		return
	var b: Dictionary = Game.state.bonds[a]
	companion = Creature.new().init(b.species, "companion", player.global_position + Vector3(2, 1, 2), b.level)
	companion.set_meta("bond_id", a)
	companion.setup_world(self)
	add_child(companion)

func spawn_creatures() -> void:
	var r = RandomNumberGenerator.new()
	r.seed = SEED + 5
	if not Game.state.bonds.has("somi"):
		wild("somi", DBc.PLACES.meadow, 2)
	for i in 3:  # 주변 생태계용 소미 무리 (유대 대상 아님 → 관찰)
		var w = wild("somi", DBc.PLACES.meadow + Vector2(r.randf_range(-12, 12), r.randf_range(-12, 12)), 1)
		w.set_meta("ambient", true)
	if not Game.state.bonds.has("bulkkori"):
		wild("bulkkori", DBc.PLACES.forest + Vector2(-8, 10), 3)
	if not Game.state.bonds.has("baramgit"):
		wild("baramgit", DBc.PLACES.cliff, 4)
	for i in 5:
		add_spawner("thornling", DBc.PLACES.forest + Vector2(r.randf_range(-18, 18), r.randf_range(-22, 8)), 2)
	var rc: Vector2 = DBc.PLACES.ruins
	for i in 3:
		add_spawner("spitter", rc + Vector2(r.randf_range(-6, 6), r.randf_range(-6, 6)) + Vector2(10, 10), 3)
	add_spawner("brute", rc + Vector2(13, 6), 4)
	if not Game.is_done("m8"):
		boss = Boss.new()
		boss.init("hollow", "enemy", Vector3(rc.x, height(rc.x, rc.y) + 0.5, rc.y), 5)
		boss.setup_world(self)
		add_child(boss)

func wild(sp: String, at: Vector2, lv: int) -> Creature:
	var c = Creature.new().init(sp, "wild", Vector3(at.x, height(at.x, at.y) + 1.0, at.y), lv)
	c.setup_world(self)
	add_child(c)
	return c

func add_spawner(sp: String, at: Vector2, lv: int) -> void:
	var s = {"sp": sp, "at": at, "lv": lv, "unit": null, "t": 0.0}
	spawners.append(s)
	respawn(s)

func respawn(s: Dictionary) -> void:
	var at: Vector2 = s.at
	var c = Creature.new().init(s.sp, "enemy", Vector3(at.x, height(at.x, at.y) + 1.0, at.y), s.lv)
	c.setup_world(self)
	add_child(c)
	s.unit = c

# ---------------- 질의 ----------------
func units() -> Array:
	var out = []
	for c in get_children():
		if c is Unit and not c.dead:
			out.append(c)
	return out

func nearest_enemy(from: Vector3, r: float) -> Unit:
	var best: Unit = null
	var bd = r
	for u in units():
		if u.team == "enemy" and u.visible:
			var d: float = u.global_position.distance_to(from)
			if d < bd:
				bd = d
				best = u
	return best

func alert(src: Creature) -> void:
	for u in units():
		if u is Creature and u.mode == "enemy" and u != src and u.global_position.distance_to(src.global_position) < 12.0 and u.ai_state != "chase" and not u is Boss:
			u.ai_state = "chase"
			u.target = player

# ---------------- 연출 ----------------
func float_text(pos: Vector3, text: String, col := Color.WHITE, scale := 1.0) -> void:
	var l = Label3D.new()
	l.text = text
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = int(48 * scale)
	l.outline_size = 12
	l.pixel_size = 0.01
	add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	var tw = l.create_tween()
	tw.tween_property(l, "global_position", l.global_position + Vector3.UP * 1.2, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_callback(l.queue_free)

func hitstop(t: float) -> void:
	if Engine.time_scale < 0.99:
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(t, true, false, true).timeout
	Engine.time_scale = 1.0

func slowmo(t: float) -> void:
	Engine.time_scale = 0.3
	await get_tree().create_timer(t, true, false, true).timeout
	Engine.time_scale = 1.0

func toast(t: String) -> void:
	if hud:
		hud.toast(t)

func projectile(src: Unit, from: Vector3, to: Vector3, el: String, mult: float, spd := 14.0) -> void:
	var p = Node3D.new()
	add_child(p)
	p.global_position = from
	Models.part(p, Models.sphere(0.3), DBc.ELEMENT_COLOR[el], Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 2.5)
	var dir = (to - from).normalized()
	var life = 3.0
	while life > 0.0 and is_instance_valid(p) and is_instance_valid(src):
		await get_tree().physics_frame
		if ui_blocking():
			continue
		var dt = get_physics_process_delta_time()
		life -= dt
		p.global_position += dir * spd * dt
		for u in units():
			if u.team in ["player", "ally"] and u.global_position.distance_to(p.global_position - Vector3.UP) < 1.0:
				u.take_hit(src, mult, el, 4.0)
				life = 0.0
				break
		if p.global_position.y < height(p.global_position.x, p.global_position.z):
			life = 0.0
	if is_instance_valid(p):
		Models.burst(self, p.global_position, DBc.ELEMENT_COLOR[el], 10, 0.08, 3.0, 0.3)
		p.queue_free()

# ---------------- 상호작용 ----------------
func nearest_interact() -> Node3D:
	var best: Node3D = null
	var bd = 3.2
	for n in interactables:
		if not is_instance_valid(n) or not n.visible:
			continue
		var d = n.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = n
	for u in units():
		if u is Creature and u.mode in ["wild", "companion"] and not u.has_meta("ambient"):
			var d: float = u.global_position.distance_to(player.global_position)
			if d < bd and (u.mode == "wild" or d < 2.2):
				bd = d
				best = u
	return best

func interact_prompt() -> String:
	var n = nearest_interact()
	if n == null:
		return ""
	if n is Creature:
		var c: Creature = n
		if c.mode == "companion":
			return tr("P_PET")
		if c.species == "somi":
			return tr("P_FEED")
		if c.species == "bulkkori":
			return tr("P_BOND") if c.yielded else ""
		return tr("P_APPROACH")
	return tr(n.get_meta("prompt"))

func interact() -> void:
	var n = nearest_interact()
	if n == null:
		return
	if n is Creature:
		(n as Creature).interact(player)
		return
	var kind: String = n.get_meta("kind")
	match kind:
		"pickup":
			Game.add_item(n.get_meta("item"))
			Sfx.play("pick")
			n.visible = false
			get_tree().create_timer(45.0).timeout.connect(func(): if is_instance_valid(n): n.visible = true)
		"craft": hud.open_panel("inventory")
		"rest":
			player.heal(player.max_hp)
			Game.state.time = 0.3
			Game.save_game(player.global_position)
			Sfx.play("heal")
		"train":
			toast(tr("T_TRAIN"))
		"checkpoint":
			player.checkpoint = n.global_position + Vector3(2, 1, 2)
			Game.save_game(player.global_position)
		"waystone":
			var k: String = n.get_meta("place")
			if not ("way_" + k) in Game.state.found:
				Game.state.found.append("way_" + k)
				toast(tr("T_WAYSTONE") % tr("PL_" + k))
				Sfx.play("quest")
			else:
				hud.open_panel("map")
		"brazier":
			if n.get_meta("lit"):
				return
			if player.form == "bulkkori" or (is_instance_valid(companion) and companion.element == "flame"):
				light_brazier(n)
			else:
				toast(tr("T_NEED_FIRE"))
		_:
			if kind.begins_with("talk_"):
				talk(kind.substr(5))

func light_brazier(n: Node3D) -> void:
	n.set_meta("lit", true)
	(n.get_meta("fire") as Node3D).visible = true
	Sfx.play("fire")
	Models.burst(self, n.global_position + Vector3.UP, Color(1, 0.5, 0.1), 20, 0.12, 4.0, 0.5)
	Game.progress("puzzle", "braziers")
	if braziers.all(func(b): return b.get_meta("lit")):
		var tw = create_tween()
		tw.tween_property(gate, "position:y", gate.position.y - 4.5, 2.0)
		toast(tr("T_GATE"))
		player.shake(0.3)

func ignite_near(pos: Vector3, r: float) -> void:
	for b in braziers:
		if not b.get_meta("lit") and b.global_position.distance_to(pos) < r + 2.0:
			light_brazier(b)

func bond_wild(c: Creature) -> void:
	Sfx.play("bond")
	Models.burst(self, c.global_position + Vector3.UP, Color(1, 0.8, 0.95), 40, 0.12, 5.0, 0.9)
	Game.bond_creature(c.species)
	c.queue_free()
	hud.banner(tr("B_BOND"), tr(c.data.name))
	if Game.state.party.size() == 1 or not is_instance_valid(companion):
		Game.state.active = Game.state.party.size() - 1
		spawn_companion()

func companion_skill() -> void:
	if player.form != "":
		player.creature_skill()
	elif is_instance_valid(companion):
		if not companion.use_skill():
			toast(tr("T_COOLDOWN"))
	else:
		toast(tr("T_NOCOMP"))

func switch_companion(i: int) -> void:
	if i >= Game.state.party.size() or player.form != "":
		return
	Game.state.active = i
	spawn_companion()
	Sfx.play("ui")
	toast(tr("T_SWITCH") % tr(DBc.CREATURES[Game.species(Game.active_id())].name))

func on_transform(on: bool) -> void:
	if hud:
		hud.form_changed(on)

# ---------------- 대화 ----------------
func talk(id: String) -> void:
	var lines: Array = []
	var choices: Array = []
	match id:
		"rina":
			if Game.state.quests.has("m1"):
				lines = ["D_R1", "D_R2", "D_R3"]
				choices = [["C_R_OK", func(): Game.progress("talk", "rina")], ["C_R_WHY", func(): hud.dialogue("rina", ["D_R_WHY"], [], func(): Game.progress("talk", "rina"))]]
			elif Game.state.quests.has("m9"):
				lines = ["D_R_END1", "D_R_END2", "D_R_END3"]
				hud.dialogue("rina", lines, [], func(): Game.progress("talk", "rina"); hud.banner(tr("B_CH1"), tr("B_CH1_SUB")))
				return
			elif Game.is_done("m9"):
				lines = ["D_R_AFTER"]
			else:
				var mq = Game.main_quest()
				lines = ["D_R_HINT_" + str(mq.get("id", "m9"))]
		"merchant":
			lines = ["D_M1"]
			choices = [["C_BUY_POTION", func(): buy("potion", 25)], ["C_BUY_BERRY", func(): buy("berry", 6)], ["C_SELL", func(): sell_all()], ["C_BYE", func(): pass]]
		"researcher":
			lines = ["D_S1"] if Game.state.found.size() < 3 else ["D_S2"]
			choices = [["C_DEX", func(): hud.open_panel("party")], ["C_BYE", func(): pass]]
	hud.dialogue(id, lines, choices)

func buy(item: String, price: int) -> void:
	if Game.state.gold < price:
		toast(tr("T_NOGOLD"))
		return
	Game.state.gold -= price
	Game.add_item(item)

func sell_all() -> void:
	var n = int(Game.state.inv.get("crystal", 0))
	if n <= 0:
		toast(tr("T_NOSELL"))
		return
	Game.use_item("crystal", n)
	Game.state.gold += n * DBc.ITEMS.crystal.price
	toast(tr("T_SOLD") % (n * DBc.ITEMS.crystal.price))

# ---------------- 보스 ----------------
func start_boss() -> void:
	boss_started = true
	blocking += 1
	Sfx.set_music("boss")
	Sfx.play("boss")
	hud.banner(tr("EN_HOLLOW"), tr("B_BOSS_SUB"))
	player.lock = boss
	var tw = create_tween()
	boss.model.position.y = -3.0
	tw.tween_property(boss.model, "position:y", 0.0, 2.0)
	await get_tree().create_timer(2.4).timeout
	blocking -= 1
	boss.started = true

func boss_phase(p: int) -> void:
	hud.banner(tr("B_PHASE") % p, tr("B_PHASE%d" % p))
	player.shake(0.5)
	Sfx.play("boss", 1.2)

func boss_defeated() -> void:
	hud.banner(tr("B_VICTORY"), tr("B_VICTORY_SUB"))
	Sfx.set_music("explore")
	player.resonance = 100.0
	Game.save_game(player.global_position)

func player_down() -> void:
	blocking += 1
	hud.banner(tr("B_DOWN"), tr("B_DOWN_SUB"))
	Engine.time_scale = 1.0
	await get_tree().create_timer(2.0).timeout
	player.revert_form()
	player.hp = player.max_hp
	player.statuses.clear()
	player.global_position = player.checkpoint
	player.velocity = Vector3.ZERO
	Game.state.gold = int(Game.state.gold * 0.9)
	if is_instance_valid(boss) and boss_started:
		boss.hp = boss.max_hp
		boss.phase = 1
		boss.started = false
		boss_started = false
		var rc: Vector2 = DBc.PLACES.ruins
		boss.global_position = Vector3(rc.x, height(rc.x, rc.y) + 0.5, rc.y)
	blocking -= 1

func _on_quest_done(id: String) -> void:
	if id == "m6":  # 퀘스트 개방 전에 이미 밝힌 화로도 인정
		for b in braziers:
			if b.get_meta("lit"):
				Game.progress("puzzle", "braziers")
	if id == "m9":
		Game.save_game(player.global_position)

func fast_travel(k: String) -> void:
	if in_combat:
		toast(tr("T_NOTRAVEL"))
		return
	var p: Vector2 = DBc.PLACES[k] + (Vector2(7, 7) if k != "havenfall" else Vector2(5, -11))
	player.global_position = Vector3(p.x, height(p.x, p.y) + 1.0, p.y)
	player.velocity = Vector3.ZERO
	if is_instance_valid(companion):
		companion.global_position = player.global_position + Vector3(2, 0.5, 0)

# ---------------- 루프 ----------------
func _process(delta: float) -> void:
	if player == null:
		return
	Game.state.playtime += delta
	# 낮밤
	Game.state.time = fmod(Game.state.time + delta / DAY_LEN, 1.0)
	var t: float = Game.state.time
	var ang = (t - 0.25) * TAU
	sun.rotation = Vector3(-sin(ang) * 1.2 - 0.25, 0.6, 0)
	var day = clampf(sin(ang) * 2.0 + 0.4, 0.0, 1.0)
	sun.light_energy = 0.12 + day * 0.4 * (0.6 if weather in ["rain", "storm"] else 1.0)
	sun.light_color = Color(1.0, 0.75, 0.55).lerp(Color(1, 0.97, 0.92), day)
	var sm: ProceduralSkyMaterial = env.sky.sky_material
	sm.sky_top_color = Color(0.05, 0.07, 0.2).lerp(Color(0.3, 0.55, 0.95), day)
	sm.sky_horizon_color = Color(0.2, 0.2, 0.35).lerp(Color(0.75, 0.85, 1.0), day)
	if weather in ["rain", "storm"]:
		sm.sky_top_color = sm.sky_top_color.lerp(Color(0.4, 0.42, 0.48), 0.6)
	env.ambient_light_energy = 0.32 + day * 0.12
	env.fog_density = lerpf(env.fog_density, {"fog": 0.03, "rain": 0.012, "storm": 0.018, "snow": 0.015}.get(weather, 0.0015), delta)
	for n in npcs:
		var path: Array = n.get_meta("path")
		var tgt: Vector3 = path[0] if day > 0.3 else path[1]
		n.global_position = n.global_position.move_toward(tgt, delta * 1.2)
		(n.get_meta("label") as Label3D).text = tr("N_" + n.get_meta("npc")) + (" !" if n.get_meta("npc") == "rina" and (Game.state.quests.has("m1") or Game.state.quests.has("m9")) else "")
	# 날씨
	weather_t -= delta
	if weather_t <= 0.0:
		weather_t = randf_range(90, 180)
		weather = ["clear", "clear", "rain", "fog", "wind", "storm"][randi() % 6]
		toast(tr("W_" + weather))
	rain.emitting = weather in ["rain", "storm"]
	rain.global_position = player.global_position + Vector3.UP * 14
	if weather == "storm" and randf() < delta * 0.1:
		env.ambient_light_energy = 3.0
		Sfx.play("boss", 2.0)
	# 퀘스트 장소 도달/발견
	check_t -= delta
	if check_t <= 0.0:
		check_t = 0.5
		var pp = Vector2(player.global_position.x, player.global_position.z)
		for k in DBc.PLACES.keys():
			if pp.distance_to(DBc.PLACES[k]) < (27.0 if k == "ruins" else 14.0):
				Game.progress("reach", k)
				if not ("pl_" + k) in Game.state.found:
					Game.state.found.append("pl_" + k)
					hud.banner(tr("PL_" + k), tr("PLD_" + k))
					Game.gain_xp(20)
		# 전투 상태 → 음악
		in_combat = false
		for u in units():
			if u.team == "enemy" and u.global_position.distance_to(player.global_position) < 16.0 and (u is Boss and boss_started or (u is Creature and u.ai_state == "chase")):
				in_combat = true
		var ruins_d = pp.distance_to(DBc.PLACES.ruins)
		if boss_started:
			Sfx.set_music("boss")
		elif in_combat:
			Sfx.set_music("combat")
		elif ruins_d < 26:
			Sfx.set_music("dungeon")
		elif pp.distance_to(DBc.PLACES.havenfall) < 25:
			Sfx.set_music("town")
		else:
			Sfx.set_music("explore")
		if ruins_d < 26 and player.checkpoint.distance_to(player.global_position) > 60:
			pass
		# 보스 시작 조건
		if is_instance_valid(boss) and not boss_started and ruins_d < 9.0 and Game.is_done("m7"):
			start_boss()
		# 적 리스폰 (밤에는 더 빨리)
		for s in spawners:
			if not is_instance_valid(s.unit):
				s.t += 0.5 * (2.0 if day < 0.3 else 1.0)
				if s.t > 60.0:
					s.t = 0.0
					respawn(s)
	if Input.is_action_just_pressed("debug"):
		debug = not debug
