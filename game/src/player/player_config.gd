class_name PlayerConfig
extends Resource
## All player movement tuning in one resource (data/player/player_default.tres).
## Every value here is meant to be tweaked live from the debug overlay or inspector.

@export_group("Ground")
@export var walk_speed: float = 3.2          ## stick tilt < run_threshold
@export var run_speed: float = 6.2
@export var sprint_speed: float = 9.6
@export var run_threshold: float = 0.6
@export var ground_accel: float = 42.0
@export var ground_decel: float = 55.0
@export var turn_rate_deg: float = 720.0     ## how fast velocity direction follows input (deg/s)
@export var skid_angle_deg: float = 140.0    ## reversals sharper than this pivot instantly
@export var visual_turn_rate: float = 16.0

@export_group("Air")
@export var jump_height: float = 1.55
@export var jump_time_to_peak: float = 0.36
@export var jump_time_to_ground: float = 0.30
@export var jump_cut_multiplier: float = 0.45  ## vertical speed kept when jump released early
@export var max_fall_speed: float = 42.0
@export var air_accel: float = 16.0
@export var air_decel: float = 6.0
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.15
@export var sprint_jump_carry: float = 1.0     ## fraction of horizontal speed kept on jump

@export_group("Stamina costs")
@export var sprint_cost_per_sec: float = 18.0
@export var jump_sprint_cost: float = 6.0

@export_group("Collision")
@export var floor_max_angle_deg: float = 48.0
@export var floor_snap: float = 0.45
@export var step_height: float = 0.35


func jump_velocity() -> float:
	return 2.0 * jump_height / jump_time_to_peak


func rise_gravity() -> float:
	return 2.0 * jump_height / (jump_time_to_peak * jump_time_to_peak)


func fall_gravity() -> float:
	return 2.0 * jump_height / (jump_time_to_ground * jump_time_to_ground)
