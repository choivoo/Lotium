extends Node
## Headless/automated screenshot capture. Inert unless launched with user args:
##   godot --path game <scene> -- --capture=<abs png path> [--frames=N] [--no-quit]
##        [--camera=px,py,pz:tx,ty,tz]   (free camera looking at a target, for level shots)
## Used by tools/godot/capture.sh for visual regression checks.

var _path: String = ""
var _frames: int = 30
var _quit: bool = true
var _camera_spec: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_path = arg.trim_prefix("--capture=")
		elif arg.begins_with("--frames="):
			_frames = arg.trim_prefix("--frames=").to_int()
		elif arg == "--no-quit":
			_quit = false
		elif arg.begins_with("--camera="):
			_camera_spec = arg.trim_prefix("--camera=")
	set_process(not _path.is_empty())


func _process(_delta: float) -> void:
	_frames -= 1
	if not _camera_spec.is_empty():
		_apply_camera()
	if _frames > 0:
		return
	set_process(false)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var err: Error = img.save_png(_path)
	print("[capture] %s -> %s" % [_path, error_string(err)])
	if _quit:
		get_tree().quit(0 if err == OK else 1)


var _cam: Camera3D


func _apply_camera() -> void:
	var parts: PackedStringArray = _camera_spec.split(":")
	var p: PackedFloat64Array = parts[0].split_floats(",")
	var t: PackedFloat64Array = parts[1].split_floats(",")
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 3000.0
		_cam.fov = 60.0
		get_tree().current_scene.add_child(_cam)
		var outline: Node = load("res://src/world/post_outline.gd").new() as Node
		_cam.add_child(outline)
	_cam.position = Vector3(p[0], p[1], p[2])
	_cam.look_at(Vector3(t[0], t[1], t[2]))
	_cam.make_current()
