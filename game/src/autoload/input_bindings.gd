extends Node
## Registers default input actions in code (single source of truth, easy to diff and rebind).
## Rebinding UI will later persist overrides in user://settings.cfg.

const DEADZONE: float = 0.18

## action -> list of [type, code] ; types: key, mouse, joy_button, joy_axis(+/-)
const DEFAULTS: Dictionary = {
	&"move_forward": [["key", KEY_W], ["joy_axis", JOY_AXIS_LEFT_Y, -1.0]],
	&"move_back": [["key", KEY_S], ["joy_axis", JOY_AXIS_LEFT_Y, 1.0]],
	&"move_left": [["key", KEY_A], ["joy_axis", JOY_AXIS_LEFT_X, -1.0]],
	&"move_right": [["key", KEY_D], ["joy_axis", JOY_AXIS_LEFT_X, 1.0]],
	&"look_left": [["joy_axis", JOY_AXIS_RIGHT_X, -1.0]],
	&"look_right": [["joy_axis", JOY_AXIS_RIGHT_X, 1.0]],
	&"look_up": [["joy_axis", JOY_AXIS_RIGHT_Y, -1.0]],
	&"look_down": [["joy_axis", JOY_AXIS_RIGHT_Y, 1.0]],
	&"jump": [["key", KEY_SPACE], ["joy_button", JOY_BUTTON_A]],
	&"sprint": [["key", KEY_SHIFT], ["joy_button", JOY_BUTTON_B]],
	&"interact": [["key", KEY_E], ["joy_button", JOY_BUTTON_X]],
	&"attack": [["mouse", MOUSE_BUTTON_LEFT], ["joy_button", JOY_BUTTON_Y]],
	&"camera_reset": [["mouse", MOUSE_BUTTON_MIDDLE], ["joy_button", JOY_BUTTON_RIGHT_STICK]],
	&"ability_primary": [["key", KEY_Q], ["joy_button", JOY_BUTTON_RIGHT_SHOULDER]],
	&"ability_cycle": [["key", KEY_TAB], ["joy_button", JOY_BUTTON_DPAD_UP]],
	&"pause": [["key", KEY_ESCAPE], ["joy_button", JOY_BUTTON_START]],
	# debug (stripped behaviour in release builds by DebugTools)
	&"debug_overlay": [["key", KEY_F1]],
	&"debug_god": [["key", KEY_F2]],
	&"debug_timescale": [["key", KEY_F3]],
	&"debug_teleport": [["key", KEY_F4]],
	&"debug_noclip": [["key", KEY_F5]],
}


func _enter_tree() -> void:
	register_defaults()


static func register_defaults() -> void:
	for action: StringName in DEFAULTS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, DEADZONE)
		for spec: Array in DEFAULTS[action]:
			var ev: InputEvent = _make_event(spec)
			if ev:
				InputMap.action_add_event(action, ev)


static func _make_event(spec: Array) -> InputEvent:
	match String(spec[0]):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = spec[1] as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = spec[1] as MouseButton
			return m
		"joy_button":
			var b := InputEventJoypadButton.new()
			b.button_index = spec[1] as JoyButton
			return b
		"joy_axis":
			var a := InputEventJoypadMotion.new()
			a.axis = spec[1] as JoyAxis
			a.axis_value = float(spec[2])
			return a
	return null
