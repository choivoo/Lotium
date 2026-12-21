extends Node
## Headless/automated screenshot capture. Inert unless launched with user args:
##   godot --path game <scene> -- --capture=<abs png path> [--frames=N] [--quit]
## Used by tools/godot/capture.sh for visual regression checks.

var _path: String = ""
var _frames: int = 30
var _quit: bool = true


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_path = arg.trim_prefix("--capture=")
		elif arg.begins_with("--frames="):
			_frames = arg.trim_prefix("--frames=").to_int()
		elif arg == "--no-quit":
			_quit = false
	set_process(not _path.is_empty())


func _process(_delta: float) -> void:
	_frames -= 1
	if _frames > 0:
		return
	set_process(false)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var err: Error = img.save_png(_path)
	print("[capture] %s -> %s" % [_path, error_string(err)])
	if _quit:
		get_tree().quit(0 if err == OK else 1)
