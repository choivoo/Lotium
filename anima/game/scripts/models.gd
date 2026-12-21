class_name Models
extends RefCounted
## 절차적 스타일라이즈드 모델 (툰 셰이딩 + 림라이트). 각 종마다 고유한 실루엣.

const HAIR_COLORS := [Color(0.15, 0.12, 0.2), Color(0.95, 0.85, 0.6), Color(0.85, 0.35, 0.3), Color(0.45, 0.65, 1.0), Color(0.95, 0.95, 1.0), Color(0.6, 0.9, 0.6)]
const SKINS := [Color(1.0, 0.88, 0.8), Color(0.98, 0.8, 0.68), Color(0.82, 0.6, 0.45), Color(0.55, 0.38, 0.28)]
const EYES := [Color(0.3, 0.5, 0.95), Color(0.8, 0.35, 0.2), Color(0.3, 0.75, 0.4), Color(0.7, 0.4, 0.9)]
const OUTFITS := [[Color(0.25, 0.4, 0.75), Color(0.95, 0.92, 0.85)], [Color(0.7, 0.25, 0.3), Color(0.2, 0.18, 0.2)], [Color(0.3, 0.6, 0.4), Color(0.85, 0.75, 0.5)]]

static var _mats := {}

static func mat(c: Color, emit := 0.0, rim := 0.35) -> StandardMaterial3D:
	var key = "%s_%s_%s" % [c.to_html(), emit, rim]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.7
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.3
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

static func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO, emit := 0.0, name := "") -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c, emit)
	mi.position = pos
	mi.scale = scl
	mi.rotation_degrees = rot
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi

static func sphere(r := 0.5) -> SphereMesh:
	var m = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 20
	m.rings = 10
	return m

static func capsule(r := 0.3, h := 1.0) -> CapsuleMesh:
	var m = CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 16
	return m

static func cone(r := 0.3, h := 0.6) -> CylinderMesh:
	var m = CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	return m

static func box(s := Vector3.ONE) -> BoxMesh:
	var m = BoxMesh.new()
	m.size = s
	return m

static func cyl(r := 0.3, h := 1.0) -> CylinderMesh:
	var m = CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 14
	return m

## 플레이어/NPC 인간형. 애니메이션용 피벗: body, head, arm_l, arm_r, leg_l, leg_r
static func human(custom: Dictionary) -> Node3D:
	var root = Node3D.new()
	var skin: Color = SKINS[int(custom.get("skin", 1)) % SKINS.size()]
	var hair: Color = HAIR_COLORS[int(custom.get("hair_color", 0)) % HAIR_COLORS.size()]
	var eye: Color = EYES[int(custom.get("eyes", 0)) % EYES.size()]
	var of: Array = OUTFITS[int(custom.get("outfit", 0)) % OUTFITS.size()]
	var body = Node3D.new(); body.name = "body"; body.position.y = 0.95; root.add_child(body)
	part(body, capsule(0.26, 0.75), of[0], Vector3(0, 0.05, 0))
	part(body, cyl(0.3, 0.32), of[1], Vector3(0, -0.28, 0), Vector3(1, 1, 0.85))  # 스커트/허리
	part(body, box(Vector3(0.42, 0.06, 0.3)), of[1], Vector3(0, 0.12, 0))  # 벨트
	part(body, cone(0.12, 0.25), of[1], Vector3(0, 0.33, 0.16), Vector3(1, 1, 1), Vector3(90, 0, 0))  # 칼라
	var head = Node3D.new(); head.name = "head"; head.position.y = 0.62; body.add_child(head)
	part(head, sphere(0.27), skin, Vector3.ZERO, Vector3(1, 1.05, 0.95))
	for sx in [-1, 1]:
		part(head, sphere(0.07), Color.WHITE, Vector3(0.1 * sx, 0.0, 0.22), Vector3(1, 1.3, 0.4))
		part(head, sphere(0.05), eye, Vector3(0.1 * sx, -0.005, 0.25), Vector3(1, 1.4, 0.4), Vector3.ZERO, 0.3, "eye")
		part(head, sphere(0.03), Color(1, 0.6, 0.6, 1), Vector3(0.15 * sx, -0.1, 0.21), Vector3(1.5, 0.6, 0.3))
	# 머리카락 (스타일별 덩어리)
	var style = int(custom.get("hair", 0)) % 3
	part(head, sphere(0.3), hair, Vector3(0, 0.07, -0.03), Vector3(1.05, 0.95, 1.05))
	for i in 5:
		var a = -0.5 + i * 0.25
		part(head, cone(0.09, 0.3), hair, Vector3(a * 0.45, 0.12, 0.2), Vector3.ONE, Vector3(-150, 0, a * 30))
	if style == 0:  # 포니테일
		part(head, capsule(0.1, 0.6), hair, Vector3(0, -0.05, -0.33), Vector3.ONE, Vector3(25, 0, 0), 0.0, "tail")
	elif style == 1:  # 롱
		part(head, box(Vector3(0.5, 0.7, 0.18)), hair, Vector3(0, -0.3, -0.18))
	else:  # 숏 스파이크
		for i in 4:
			part(head, cone(0.1, 0.35), hair, Vector3(-0.15 + i * 0.1, 0.25, -0.1), Vector3.ONE, Vector3(-30, 0, -30 + i * 20))
	for sx in [-1, 1]:
		var arm = Node3D.new(); arm.name = "arm_l" if sx < 0 else "arm_r"; arm.position = Vector3(0.33 * sx, 0.32, 0); body.add_child(arm)
		part(arm, capsule(0.08, 0.55), of[0], Vector3(0, -0.25, 0))
		part(arm, sphere(0.08), skin, Vector3(0, -0.55, 0))
		var leg = Node3D.new(); leg.name = "leg_l" if sx < 0 else "leg_r"; leg.position = Vector3(0.13 * sx, -0.4, 0); body.add_child(leg)
		part(leg, capsule(0.1, 0.55), skin, Vector3(0, -0.25, 0))
		part(leg, box(Vector3(0.16, 0.14, 0.28)), of[1].darkened(0.4), Vector3(0, -0.52, 0.04))
	# 검 (우측 손)
	var sword = Node3D.new(); sword.name = "sword"; sword.position = Vector3(0, -0.55, 0.05); root.find_child("arm_r", true, false).add_child(sword)
	part(sword, box(Vector3(0.06, 0.9, 0.02)), Color(0.85, 0.95, 1.0), Vector3(0, 0, 0.45), Vector3.ONE, Vector3(90, 0, 0), 0.4)
	part(sword, box(Vector3(0.22, 0.05, 0.05)), Color(0.9, 0.75, 0.3), Vector3(0, 0, 0.02))
	return root

## 크리처 종별 모델. 피벗: body, head, leg_* 등
static func creature(id: String) -> Node3D:
	var r = Node3D.new()
	var body = Node3D.new(); body.name = "body"; r.add_child(body)
	match id:
		"somi", "somi_bloom":
			var big = id == "somi_bloom"
			var c = Color(0.96, 0.97, 0.92)
			body.position.y = 0.45 if not big else 0.6
			part(body, sphere(0.42 if not big else 0.55), c, Vector3.ZERO)
			for i in 6:  # 솜털 덩어리
				var a = i * TAU / 6.0
				part(body, sphere(0.18), c, Vector3(cos(a) * 0.35, 0.15, sin(a) * 0.35))
			part(body, sphere(0.06), Color(0.1, 0.1, 0.15), Vector3(-0.13, 0.08, 0.38))
			part(body, sphere(0.06), Color(0.1, 0.1, 0.15), Vector3(0.13, 0.08, 0.38))
			var head = Node3D.new(); head.name = "head"; head.position.y = 0.4; body.add_child(head)
			part(head, capsule(0.04, 0.35), Color(0.4, 0.75, 0.3), Vector3(0, 0.1, 0))  # 새싹
			part(head, sphere(0.12), Color(0.5, 0.9, 0.4), Vector3(0.1, 0.27, 0), Vector3(1.4, 0.4, 0.8))
			part(head, sphere(0.12), Color(0.5, 0.9, 0.4), Vector3(-0.1, 0.27, 0), Vector3(1.4, 0.4, 0.8))
			if big:
				for i in 5:
					var a2 = i * TAU / 5.0
					part(head, sphere(0.1), Color(1.0, 0.6, 0.8), Vector3(cos(a2) * 0.18, 0.35, sin(a2) * 0.18), Vector3.ONE, Vector3.ZERO, 0.4)
		"bulkkori":
			body.position.y = 0.6
			part(body, capsule(0.3, 1.1), Color(0.85, 0.35, 0.15), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
			part(body, sphere(0.25), Color(1.0, 0.85, 0.6), Vector3(0, -0.1, 0.25), Vector3(1, 0.8, 1.2))
			var head = Node3D.new(); head.name = "head"; head.position = Vector3(0, 0.25, 0.55); body.add_child(head)
			part(head, sphere(0.28), Color(0.9, 0.4, 0.18), Vector3.ZERO, Vector3(1, 0.95, 1.1))
			part(head, sphere(0.14), Color(1.0, 0.85, 0.6), Vector3(0, -0.07, 0.22), Vector3(1, 0.7, 1))
			part(head, cone(0.1, 0.32), Color(0.9, 0.4, 0.18), Vector3(-0.15, 0.28, -0.02), Vector3.ONE, Vector3(0, 0, 15))
			part(head, cone(0.1, 0.32), Color(0.9, 0.4, 0.18), Vector3(0.15, 0.28, -0.02), Vector3.ONE, Vector3(0, 0, -15))
			part(head, sphere(0.05), Color(1, 0.9, 0.2), Vector3(-0.11, 0.06, 0.23), Vector3.ONE, Vector3.ZERO, 1.0)
			part(head, sphere(0.05), Color(1, 0.9, 0.2), Vector3(0.11, 0.06, 0.23), Vector3.ONE, Vector3.ZERO, 1.0)
			var tail = Node3D.new(); tail.name = "tail"; tail.position = Vector3(0, 0.1, -0.55); body.add_child(tail)
			for i in 3:
				part(tail, sphere(0.16 - i * 0.03), Color(1.0, 0.6 - i * 0.15, 0.1), Vector3(0, 0.15 * i, -0.15 * i), Vector3.ONE, Vector3.ZERO, 1.2 + i * 0.6)
			for i in 4:
				var leg = Node3D.new(); leg.name = "leg_%d" % i
				leg.position = Vector3(0.18 if i % 2 else -0.18, -0.15, 0.3 if i < 2 else -0.3); body.add_child(leg)
				part(leg, capsule(0.08, 0.45), Color(0.6, 0.2, 0.1), Vector3(0, -0.2, 0))
		"baramgit":
			body.position.y = 0.7
			part(body, sphere(0.32), Color(0.55, 0.85, 0.85), Vector3.ZERO, Vector3(0.9, 1.0, 1.2))
			part(body, sphere(0.22), Color(0.95, 1.0, 0.95), Vector3(0, -0.05, 0.15), Vector3(1, 1, 0.9))
			var head = Node3D.new(); head.name = "head"; head.position = Vector3(0, 0.35, 0.2); body.add_child(head)
			part(head, sphere(0.2), Color(0.55, 0.85, 0.85), Vector3.ZERO)
			part(head, cone(0.07, 0.2), Color(1.0, 0.8, 0.3), Vector3(0, -0.02, 0.22), Vector3.ONE, Vector3(90, 0, 0))
			part(head, cone(0.06, 0.35), Color(0.3, 0.7, 0.75), Vector3(0, 0.22, -0.05), Vector3.ONE, Vector3(-30, 0, 0))
			part(head, sphere(0.04), Color(0.1, 0.1, 0.2), Vector3(-0.09, 0.05, 0.16))
			part(head, sphere(0.04), Color(0.1, 0.1, 0.2), Vector3(0.09, 0.05, 0.16))
			for sx in [-1, 1]:
				var w = Node3D.new(); w.name = "wing_l" if sx < 0 else "wing_r"; w.position = Vector3(0.25 * sx, 0.1, 0); body.add_child(w)
				part(w, box(Vector3(0.9, 0.05, 0.4)), Color(0.4, 0.75, 0.8), Vector3(0.45 * sx, 0, 0), Vector3.ONE, Vector3(0, 0, 0))
				part(w, box(Vector3(0.5, 0.04, 0.3)), Color(0.85, 1.0, 1.0), Vector3(0.75 * sx, 0, -0.1), Vector3.ONE, Vector3.ZERO, 0.3)
			part(body, box(Vector3(0.3, 0.04, 0.5)), Color(0.3, 0.7, 0.75), Vector3(0, 0, -0.45), Vector3.ONE, Vector3(-15, 0, 0))
		"thornling":
			body.position.y = 0.55
			part(body, sphere(0.45), Color(0.3, 0.25, 0.3), Vector3.ZERO, Vector3(1, 0.85, 1))
			for i in 8:
				var a = i * TAU / 8.0
				part(body, cone(0.09, 0.45), Color(0.5, 0.15, 0.45), Vector3(cos(a) * 0.35, 0.2, sin(a) * 0.35), Vector3.ONE, Vector3(sin(a) * 50, 0, -cos(a) * 50))
			var head = Node3D.new(); head.name = "head"; head.position = Vector3(0, 0.1, 0.35); body.add_child(head)
			part(head, sphere(0.07), Color(1, 0.2, 0.5), Vector3(-0.12, 0.05, 0.05), Vector3.ONE, Vector3.ZERO, 2.0)
			part(head, sphere(0.07), Color(1, 0.2, 0.5), Vector3(0.12, 0.05, 0.05), Vector3.ONE, Vector3.ZERO, 2.0)
		"spitter":
			body.position.y = 0.5
			part(body, capsule(0.3, 0.9), Color(0.2, 0.3, 0.45), Vector3.ZERO)
			part(body, sphere(0.25), Color(0.4, 0.15, 0.5), Vector3(0, 0.45, 0))
			var head = Node3D.new(); head.name = "head"; head.position = Vector3(0, 0.45, 0.2); body.add_child(head)
			part(head, cyl(0.1, 0.3), Color(0.3, 0.6, 0.9), Vector3(0, 0, 0.1), Vector3.ONE, Vector3(90, 0, 0), 1.0)
			part(head, sphere(0.06), Color(1, 0.3, 0.6), Vector3(0, 0.12, 0.05), Vector3.ONE, Vector3.ZERO, 2.0)
		"brute":
			body.position.y = 1.0
			part(body, box(Vector3(1.2, 1.1, 0.9)), Color(0.35, 0.3, 0.32), Vector3.ZERO)
			part(body, box(Vector3(1.3, 0.3, 1.0)), Color(0.5, 0.15, 0.45), Vector3(0, 0.6, 0))
			var head = Node3D.new(); head.name = "head"; head.position = Vector3(0, 0.75, 0.35); body.add_child(head)
			part(head, box(Vector3(0.5, 0.35, 0.4)), Color(0.3, 0.27, 0.3), Vector3.ZERO)
			part(head, sphere(0.06), Color(1, 0.2, 0.5), Vector3(0, 0.05, 0.2), Vector3.ONE, Vector3.ZERO, 2.0)
			for sx in [-1, 1]:
				var arm = Node3D.new(); arm.name = "arm_l" if sx < 0 else "arm_r"; arm.position = Vector3(0.8 * sx, 0.3, 0); body.add_child(arm)
				part(arm, box(Vector3(0.4, 1.1, 0.4)), Color(0.38, 0.33, 0.35), Vector3(0, -0.45, 0))
		"hollow":
			body.position.y = 2.4
			part(body, box(Vector3(2.2, 2.4, 1.6)), Color(0.55, 0.55, 0.5), Vector3.ZERO)
			part(body, cyl(0.45, 0.2), Color(0.7, 0.5, 1.0), Vector3(0, 0.2, 0.81), Vector3.ONE, Vector3(90, 0, 0), 2.0)  # 코어
			part(body, box(Vector3(2.6, 0.35, 1.8)), Color(0.4, 0.55, 0.35), Vector3(0, 1.2, 0))  # 이끼
			var head = Node3D.new(); head.name = "head"; head.position = Vector3(0, 1.75, 0.2); body.add_child(head)
			part(head, box(Vector3(1.0, 0.8, 0.9)), Color(0.5, 0.5, 0.46), Vector3.ZERO)
			part(head, box(Vector3(0.7, 0.12, 0.1)), Color(0.8, 0.6, 1.0), Vector3(0, 0.05, 0.46), Vector3.ONE, Vector3.ZERO, 3.0, "visor")
			part(head, cone(0.15, 0.6), Color(0.45, 0.45, 0.4), Vector3(-0.4, 0.55, 0), Vector3.ONE, Vector3(0, 0, 20))
			part(head, cone(0.15, 0.6), Color(0.45, 0.45, 0.4), Vector3(0.4, 0.55, 0), Vector3.ONE, Vector3(0, 0, -20))
			for sx in [-1, 1]:
				var arm = Node3D.new(); arm.name = "arm_l" if sx < 0 else "arm_r"; arm.position = Vector3(1.4 * sx, 0.8, 0); body.add_child(arm)
				part(arm, box(Vector3(0.7, 2.2, 0.7)), Color(0.5, 0.5, 0.46), Vector3(0, -1.0, 0))
				part(arm, box(Vector3(0.9, 0.7, 0.9)), Color(0.45, 0.45, 0.42), Vector3(0, -2.2, 0))
				var leg = Node3D.new(); leg.name = "leg_l" if sx < 0 else "leg_r"; leg.position = Vector3(0.6 * sx, -1.2, 0); body.add_child(leg)
				part(leg, box(Vector3(0.7, 1.3, 0.7)), Color(0.45, 0.45, 0.42), Vector3(0, -0.55, 0))
	return r

## 크리처 오라 이펙트 (변신/진화 연출 등)
static func burst(parent: Node, pos: Vector3, c: Color, amount := 24, size := 0.15, speed := 4.0, life := 0.6) -> void:
	var p = CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -4, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var m = sphere(size)
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	p.material_override = mat(c, 2.0, 0.0)
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
