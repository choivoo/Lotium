class_name Player
extends CharacterBody3D
## Player body. Owns shared movement primitives; per-mode logic lives in `states/`.

signal landed(fall_height: float)
signal jumped
signal respawned
signal teleported(position: Vector3)

@export var config: PlayerConfig
@export var camera_rig_path: NodePath

var input_enabled: bool = true
var god_mode: bool = false  # debug

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var is_sprinting: bool = false
var last_floor_y: float = 0.0
var last_safe_position: Vector3 = Vector3.ZERO

var _safe_timer: float = 0.0

@onready var state_machine: StateMachine = $StateMachine
@onready var stamina: StaminaComponent = $Stamina
@onready var health: HealthComponent = $Health
@onready var visual: Node3D = $Visual

var _camera_rig: Node3D


func _ready() -> void:
	add_to_group(&"player")
	floor_max_angle = deg_to_rad(config.floor_max_angle_deg)
	floor_snap_length = config.floor_snap
	if not camera_rig_path.is_empty():
		_camera_rig = get_node(camera_rig_path) as Node3D
	last_safe_position = global_position
	health.died.connect(_on_died)
	state_machine.start(self)


func _physics_process(delta: float) -> void:
	_tick_input_timers(delta)
	state_machine.physics_update(delta)
	stamina.tick(delta)
	_track_safe_position(delta)
	if global_position.y < config.kill_plane_y:
		respawn_to_safe(DamageInfo.create(4, DamageInfo.Kind.ENVIRONMENT))


func _unhandled_input(event: InputEvent) -> void:
	state_machine.handle_input(event)


# --- input -----------------------------------------------------------------

## Camera-relative movement input on the XZ plane, length 0..1 (analog preserved).
func get_move_input() -> Vector3:
	if not input_enabled:
		return Vector3.ZERO
	var raw: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if raw.length_squared() < 0.0001:
		return Vector3.ZERO
	var yaw: float = _camera_rig.global_rotation.y if _camera_rig else 0.0
	var dir := Vector3(raw.x, 0.0, raw.y).rotated(Vector3.UP, yaw)
	return dir.limit_length(1.0)


func wants_sprint() -> bool:
	return input_enabled and Input.is_action_pressed(&"sprint")


func consume_jump_buffer() -> bool:
	if jump_buffer_timer > 0.0:
		jump_buffer_timer = 0.0
		return true
	return false


func _tick_input_timers(delta: float) -> void:
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	coyote_timer = maxf(coyote_timer - delta, 0.0)
	if input_enabled and Input.is_action_just_pressed(&"jump"):
		jump_buffer_timer = config.jump_buffer_time


# --- movement primitives ----------------------------------------------------

## Moves horizontal velocity toward `target` (a velocity on XZ). Turning keeps speed instead of
## braking through zero, which is what makes direction changes feel responsive.
func steer_horizontal(target: Vector3, accel: float, decel: float, delta: float) -> void:
	var h := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = h.length()
	var target_speed: float = target.length()
	if target_speed < 0.001:
		h = h.move_toward(Vector3.ZERO, decel * delta)
	elif speed < 0.1:
		h = h.move_toward(target, accel * delta)
	else:
		var cur_dir: Vector3 = h / speed
		var tgt_dir: Vector3 = target / target_speed
		var angle: float = cur_dir.signed_angle_to(tgt_dir, Vector3.UP)
		if absf(rad_to_deg(angle)) > config.skid_angle_deg:
			cur_dir = tgt_dir  # pivot
			speed *= 0.35
		else:
			var max_turn: float = deg_to_rad(config.turn_rate_deg) * delta
			cur_dir = cur_dir.rotated(Vector3.UP, clampf(angle, -max_turn, max_turn))
		var rate: float = accel if target_speed > speed else decel
		speed = move_toward(speed, target_speed, rate * delta)
		h = cur_dir * speed
	velocity.x = h.x
	velocity.z = h.z


func apply_gravity(delta: float) -> void:
	var g: float = config.rise_gravity() if velocity.y > 0.0 else config.fall_gravity()
	velocity.y = maxf(velocity.y - g * delta, -config.max_fall_speed)


func do_jump() -> void:
	velocity.y = config.jump_velocity()
	var h := Vector3(velocity.x, 0.0, velocity.z) * config.sprint_jump_carry
	velocity.x = h.x
	velocity.z = h.z
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	jumped.emit()


func face_direction(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(dir.x, dir.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, 1.0 - exp(-config.visual_turn_rate * delta))


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func move() -> void:
	move_and_slide()


# --- probes ------------------------------------------------------------------

const CHEST_HEIGHT: float = 1.0
const HEAD_HEIGHT: float = 1.72
const WALL_PROBE_LENGTH: float = 0.75

## Raycast from `height` along `dir`. Returns {} or {position, normal, collider}.
func ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


## Returns the wall hit in `dir` at chest height if it is a climbable wall, else {}.
func probe_wall(dir: Vector3, height: float = CHEST_HEIGHT) -> Dictionary:
	if dir.length_squared() < 0.0001:
		return {}
	var origin: Vector3 = global_position + Vector3.UP * height
	var hit: Dictionary = ray(origin, origin + dir.normalized() * WALL_PROBE_LENGTH)
	if hit.is_empty():
		return {}
	var n: Vector3 = hit["normal"]
	if n.y > config.wall_max_normal_y or n.y < config.wall_min_normal_y:
		return {}
	var col: Object = hit["collider"]
	if col is Node and (col as Node).is_in_group(&"unclimbable"):
		return {}
	return hit


func distance_to_ground(max_dist: float = 50.0) -> float:
	var hit: Dictionary = ray(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * max_dist)
	return max_dist if hit.is_empty() else global_position.y - (hit["position"] as Vector3).y


func facing() -> Vector3:
	return Vector3(sin(visual.rotation.y), 0.0, cos(visual.rotation.y))


## Air/ground -> climb check shared by states. `push` is the desired move direction.
func try_grab_wall(push: Vector3) -> bool:
	if push.length() < 0.3 or not stamina.can_use():
		return false
	var hit: Dictionary = probe_wall(push)
	if hit.is_empty():
		return false
	var n: Vector3 = hit["normal"]
	if push.normalized().dot(-Vector3(n.x, 0.0, n.z).normalized()) < 0.55:
		return false
	state_machine.transition_to(&"Climb", {"normal": n})
	return true


# --- water / damage ------------------------------------------------------------

## Depth of the feet below the water surface (>0 = submerged), or -1 when not in water.
func water_depth() -> float:
	var surface: float = WaterVolume.surface_at(global_position)
	return -1.0 if is_nan(surface) else surface - global_position.y


func should_swim() -> bool:
	return water_depth() > config.swim_enter_depth


## Called by states on landing. Fall damage scales past the safe height; water cancels it.
func on_landed(fall_height: float) -> void:
	landed.emit(fall_height)
	if water_depth() > 0.0 or fall_height <= config.fall_safe_height:
		return
	var dmg: int
	if fall_height >= config.fall_lethal_height:
		dmg = DamageInfo.LETHAL
	else:
		dmg = 1 + int((fall_height - config.fall_safe_height) * config.fall_damage_per_meter)
	health.apply_damage(DamageInfo.create(dmg, DamageInfo.Kind.FALL))


func _track_safe_position(delta: float) -> void:
	var current: StringName = state_machine.current_name()
	if current != &"Ground" or not is_on_floor() or get_floor_normal().y < 0.8 or water_depth() > 0.0:
		_safe_timer = 0.0
		return
	_safe_timer += delta
	if _safe_timer >= 0.5:
		_safe_timer = 0.0
		last_safe_position = global_position


## Drowning / void: put the player back where they last stood safely, with a penalty.
func respawn_to_safe(penalty: DamageInfo) -> void:
	teleport(last_safe_position + Vector3.UP * 0.1)
	stamina.load_data({"max": stamina.max_stamina, "current": stamina.max_stamina})
	if penalty and not god_mode:
		health.apply_damage(penalty)
	respawned.emit()


func _on_died(_info: DamageInfo) -> void:
	# Placeholder until the game-over flow exists: revive at the last safe spot.
	health.revive_full()
	teleport(last_safe_position + Vector3.UP * 0.1)
	respawned.emit()


# --- debug / persistence -----------------------------------------------------

func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	teleported.emit(pos)
	state_machine.transition_to(&"Air")


func save_data() -> Dictionary:
	return {"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": visual.rotation.y, "stamina": stamina.save_data(), "health": health.save_data()}


func load_data(d: Dictionary) -> void:
	var p: Array = d.get("pos", [0, 0, 0])
	teleport(Vector3(p[0], p[1], p[2]))
	visual.rotation.y = float(d.get("yaw", 0.0))
	stamina.load_data(d.get("stamina", {}))
	health.load_data(d.get("health", {}))
