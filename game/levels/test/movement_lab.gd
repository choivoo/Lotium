extends Node3D
## Movement lab blockout, generated in code so dimensions are exact and documented.
## Every obstacle is labeled with its measurement for feel tuning.

const GRID_COLOR := Color(0.55, 0.6, 0.66)

@onready var _geo: Node3D = $Geometry


func _ready() -> void:
	_box("Floor", Vector3(0, -0.5, 0), Vector3(160, 1, 160), Color(0.56, 0.7, 0.4))
	# step ladder: heights 0.25..1.75 (jump height target 1.55)
	for i: int in 7:
		var h: float = 0.25 * (i + 1)
		_box("Step_%.2f" % h, Vector3(-12 + i * 3.0, h * 0.5, -10), Vector3(2, h, 2), Color(0.8, 0.72, 0.55))
		_label("%.2fm" % h, Vector3(-12 + i * 3.0, h + 0.4, -10))
	# gap jumps 1..6 m
	for i: int in 6:
		var gap: float = 1.0 + i
		var x: float = 14.0
		var z: float = -4.0 - i * 6.0
		_box("GapA_%d" % i, Vector3(x, 1.0, z), Vector3(3, 2, 3), Color(0.7, 0.62, 0.8))
		_box("GapB_%d" % i, Vector3(x + 3.0 + gap, 1.0, z), Vector3(3, 2, 3), Color(0.7, 0.62, 0.8))
		_label("gap %dm" % int(gap), Vector3(x + 1.5 + gap * 0.5, 2.6, z))
	# ramps 15..60 degrees (walkable limit 48)
	var angles: Array[float] = [15.0, 30.0, 45.0, 50.0, 60.0]
	for i: int in angles.size():
		_ramp(angles[i], Vector3(-14 + i * 5.0, 0, 8))
	# tall wall for future climbing + ledge
	_box("ClimbWall", Vector3(0, 6, 24), Vector3(12, 12, 2), Color(0.66, 0.64, 0.6))
	_label("climb wall 12m", Vector3(0, 12.6, 23))
	# high drop tower
	_box("Tower", Vector3(-24, 10, -24), Vector3(4, 20, 4), Color(0.6, 0.6, 0.68))
	_marker("TowerTop", Vector3(-24, 21, -24))
	_updraft(Vector3(-24, 0, -10))
	_marker("Spawn", Vector3(0, 1, 0))
	_marker("Steps", Vector3(-14, 1, -6))
	_marker("Gaps", Vector3(14, 3, -4))
	_marker("Ramps", Vector3(-8, 1, 3))
	# trees from the asset pipeline for scale reference
	var tree: PackedScene = load("res://assets/models/environment/tree_broadleaf.glb") as PackedScene
	for i: int in 8:
		var t: Node3D = tree.instantiate() as Node3D
		var a: float = TAU * i / 8.0
		t.position = Vector3(cos(a) * 40.0, 0, sin(a) * 40.0)
		t.rotation.y = a * 3.1
		_geo.add_child(t)


func _box(n: String, center: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = n
	body.position = center
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color)
	body.add_child(mi)
	_geo.add_child(body)


func _ramp(angle_deg: float, base: Vector3) -> void:
	var length: float = 8.0
	var rise: float = tan(deg_to_rad(angle_deg)) * length
	var hyp: float = sqrt(length * length + rise * rise)
	var body := StaticBody3D.new()
	body.name = "Ramp_%d" % int(angle_deg)
	body.position = base + Vector3(0, rise * 0.5, length * 0.5)
	body.rotation.x = -deg_to_rad(angle_deg)
	var size := Vector3(3.5, 0.4, hyp)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(Color(0.62, 0.74, 0.82) if angle_deg <= 48.0 else Color(0.85, 0.55, 0.5))
	body.add_child(mi)
	_geo.add_child(body)
	_label("%d°" % int(angle_deg), base + Vector3(0, 1.2, -0.5))


func _updraft(pos: Vector3) -> void:
	var u := UpdraftArea.new()
	u.name = "Updraft"
	u.position = pos
	u.radius = 3.5
	_geo.add_child(u)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.5
	cyl.bottom_radius = 3.5
	cyl.height = u.height
	mi.mesh = cyl
	mi.position.y = u.height * 0.5
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.72, 0.9, 0.66, 0.18)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u.add_child(mi)
	_label("updraft", pos + Vector3(0, 2.0, 0))


func _marker(n: String, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.name = n
	m.position = pos
	m.add_to_group(&"debug_teleport")
	_geo.add_child(m)


func _label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.outline_size = 10
	_geo.add_child(l)


func _mat(color: Color) -> Material:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/toon.gdshader")
	m.set_shader_parameter(&"albedo", color)
	return m
