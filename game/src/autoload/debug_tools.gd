extends Node
## Developer tools. Available in debug builds only (OS.is_debug_build()).
##  F1 overlay  F2 god mode (inf stamina, no damage)  F3 cycle time scale
##  F4 teleport to next `debug_teleport` marker   F5 noclip
## Other systems register extra lines with `add_watch(label, callable)`.

const TIME_SCALES: Array[float] = [1.0, 0.25, 0.5, 2.0, 4.0]

var god_mode: bool = false
var overlay_visible: bool = true

var _time_scale_index: int = 0
var _teleport_index: int = -1
var _watches: Dictionary = {}
var _label: Label
var _layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		set_process(false)
		set_process_unhandled_input(false)
		return
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_label = Label.new()
	_label.position = Vector2(12, 10)
	_label.add_theme_font_size_override(&"font_size", 15)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 5)
	_layer.add_child(_label)


func add_watch(label: String, getter: Callable) -> void:
	_watches[label] = getter


func remove_watch(label: String) -> void:
	_watches.erase(label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		overlay_visible = not overlay_visible
		_layer.visible = overlay_visible
	elif event.is_action_pressed(&"debug_god"):
		set_god_mode(not god_mode)
	elif event.is_action_pressed(&"debug_timescale"):
		_time_scale_index = (_time_scale_index + 1) % TIME_SCALES.size()
		Engine.time_scale = TIME_SCALES[_time_scale_index]
	elif event.is_action_pressed(&"debug_teleport"):
		teleport_next()
	elif event.is_action_pressed(&"debug_noclip"):
		toggle_noclip()


func set_god_mode(on: bool) -> void:
	god_mode = on
	var p: Player = _player()
	if p:
		p.god_mode = on
		p.stamina.infinite = on
		p.health.invulnerable = on


func teleport_next() -> void:
	var markers: Array[Node] = get_tree().get_nodes_in_group(&"debug_teleport")
	var p: Player = _player()
	if markers.is_empty() or p == null:
		return
	_teleport_index = (_teleport_index + 1) % markers.size()
	var m: Node3D = markers[_teleport_index] as Node3D
	p.teleport(m.global_position)
	print("[debug] teleport -> %s" % m.name)


func toggle_noclip() -> void:
	var p: Player = _player()
	if p == null:
		return
	if p.state_machine.current_name() == &"Noclip":
		p.state_machine.transition_to(&"Air")
	else:
		p.state_machine.transition_to(&"Noclip")


func _process(_delta: float) -> void:
	if not overlay_visible:
		return
	var lines: PackedStringArray = []
	lines.append("FPS %d  (%.1f ms)  x%.2f%s" % [Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Engine.time_scale,
		"  GOD" if god_mode else ""])
	lines.append("draw calls %d  prims %dk" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
	var p: Player = _player()
	if p:
		lines.append("state %s  speed %.2f  vy %.2f" % [p.state_machine.current_name(), p.horizontal_speed(), p.velocity.y])
		lines.append("hp %d/%d  stamina %.0f/%.0f%s" % [p.health.hp, p.health.max_hp, p.stamina.current, p.stamina.max_stamina, "  EXHAUSTED" if p.stamina.exhausted else ""])
		lines.append("pos %.1f %.1f %.1f" % [p.global_position.x, p.global_position.y, p.global_position.z])
	for key: String in _watches:
		var getter: Callable = _watches[key]
		lines.append("%s: %s" % [key, str(getter.call()) if getter.is_valid() else "<invalid>"])
	lines.append("[F1] overlay [F2] god [F3] time [F4] teleport [F5] noclip")
	_label.text = "\n".join(lines)


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player
