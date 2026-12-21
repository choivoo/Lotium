class_name CameraRig
extends Node3D
## Third-person orbit camera. Top-level (not inheriting player transforms), follows a target with
## separate horizontal/vertical damping so jumps don't bob the view, avoids walls with a
## SpringArm3D, and supports mouse + right stick with response curve.
## Structure: CameraRig (yaw) -> Pitch (Node3D) -> SpringArm3D -> Camera3D

@export var target_path: NodePath
@export var follow_offset: Vector3 = Vector3(0.0, 1.45, 0.0)
@export var distance: float = 4.6
@export var min_pitch_deg: float = -70.0
@export var max_pitch_deg: float = 55.0
@export var default_pitch_deg: float = -14.0

@export_group("Input")
@export var mouse_sensitivity: float = 0.0024
@export var stick_speed_deg: float = 210.0
@export var stick_exponent: float = 1.8    ## response curve: fine aim near center
@export var invert_y: bool = false

@export_group("Damping")
@export var horizontal_follow: float = 18.0
@export var vertical_follow: float = 6.0
@export var vertical_follow_airborne: float = 2.2

@export_group("Dynamic")
@export var base_fov: float = 62.0
@export var sprint_fov: float = 70.0
@export var fov_lerp: float = 5.0
@export var auto_recenter: bool = true
@export var recenter_delay: float = 1.6
@export var recenter_speed: float = 1.4

var _target: Node3D
var _yaw: float = 0.0
var _pitch: float = 0.0
var _focus: Vector3
var _since_look_input: float = 99.0

@onready var _pitch_node: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var camera: Camera3D = $Pitch/SpringArm3D/Camera3D


func _ready() -> void:
	top_level = true
	_target = get_node(target_path) as Node3D
	_pitch = deg_to_rad(default_pitch_deg)
	_recenter_instant()  # start behind the character (models face +Z)
	_arm.spring_length = distance
	_arm.margin = 0.25
	_arm.add_excluded_object((_target as CollisionObject3D).get_rid())
	_focus = _target.global_position + follow_offset
	global_position = _focus
	camera.fov = base_fov
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= m.relative.x * mouse_sensitivity
		_pitch -= m.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
		_since_look_input = 0.0
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"camera_reset"):
		_recenter_instant()


func _physics_process(delta: float) -> void:
	_apply_stick(delta)
	_auto_recenter(delta)
	_pitch = clampf(_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

	var goal: Vector3 = _target.global_position + follow_offset
	var grounded: bool = (_target as CharacterBody3D).is_on_floor()
	var v_rate: float = vertical_follow if grounded else vertical_follow_airborne
	_focus.x = lerpf(_focus.x, goal.x, 1.0 - exp(-horizontal_follow * delta))
	_focus.z = lerpf(_focus.z, goal.z, 1.0 - exp(-horizontal_follow * delta))
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-v_rate * delta))
	# never let the player leave the vertical frame on long falls
	_focus.y = clampf(_focus.y, goal.y - 1.2, goal.y + 1.2)

	global_position = _focus
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_node.rotation = Vector3(_pitch, 0.0, 0.0)

	var player: Player = _target as Player
	var want_fov: float = sprint_fov if player and player.is_sprinting and player.horizontal_speed() > 7.0 else base_fov
	camera.fov = lerpf(camera.fov, want_fov, 1.0 - exp(-fov_lerp * delta))


func _apply_stick(delta: float) -> void:
	var look: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if look.length_squared() < 0.0001:
		_since_look_input += delta
		return
	_since_look_input = 0.0
	var curved: Vector2 = look.normalized() * pow(look.length(), stick_exponent)
	var rate: float = deg_to_rad(stick_speed_deg) * delta
	_yaw -= curved.x * rate
	_pitch -= curved.y * rate * 0.75 * (-1.0 if invert_y else 1.0)


## Gently swings the camera behind a moving player after the user stops steering the camera.
func _auto_recenter(delta: float) -> void:
	if not auto_recenter or _since_look_input < recenter_delay:
		return
	var body: CharacterBody3D = _target as CharacterBody3D
	var h := Vector2(body.velocity.x, body.velocity.z)
	if h.length() < 2.0:
		return
	var behind_yaw: float = atan2(-h.x, -h.y)
	# only recenter for mostly-forward motion; never fight sideways strafing
	if absf(angle_difference(_yaw, behind_yaw)) > deg_to_rad(100.0):
		return
	_yaw = lerp_angle(_yaw, behind_yaw, recenter_speed * delta * clampf(h.length() / 6.0, 0.0, 1.0))


func _recenter_instant() -> void:
	var vis: Node3D = _target.get_node_or_null(^"Visual") as Node3D
	if vis:
		_yaw = vis.rotation.y + PI
		_pitch = deg_to_rad(default_pitch_deg)


func get_yaw() -> float:
	return _yaw


func set_yaw(value: float) -> void:
	_yaw = value
