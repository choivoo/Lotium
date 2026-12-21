class_name PlayerTestBase
extends TestCase
## Shared world for player tests: floor (top y=0), a ledge block (top y=4, z -50..-30),
## a 12 m climbable wall at z=-20 (front face z=-19), all helpers to add more geometry.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")

var player: Player
var cfg: PlayerConfig


func before_each() -> void:
	world = Node3D.new()
	add_child(world)
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))           # floor top y=0
	_box(Vector3(0, 2.0, -40), Vector3(6, 4, 20))           # ledge top y=4, spans z -50..-30
	_box(Vector3(20, 6.0, -20), Vector3(10, 12, 2))         # climb wall, front face z=-19, top y=12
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


