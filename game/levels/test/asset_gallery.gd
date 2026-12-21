extends Node3D
## Instances every .glb under `scan_dir` in a grid for visual inspection.

@export var scan_dir: String = "res://assets/models"
@export var spacing: float = 8.0
@export var columns: int = 5


func _ready() -> void:
	var paths: PackedStringArray = []
	_collect(scan_dir, paths)
	paths.sort()
	var root: Node3D = $Assets
	for i: int in paths.size():
		var packed: PackedScene = load(paths[i]) as PackedScene
		if packed == null:
			push_error("[gallery] failed to load %s" % paths[i])
			continue
		var inst: Node3D = packed.instantiate() as Node3D
		var cols_used: int = mini(columns, paths.size())
		var col: int = i % columns
		var row: int = i / columns
		inst.position = Vector3((col - (cols_used - 1) * 0.5) * spacing, 0.0, -row * spacing)
		root.add_child(inst)
		print("[gallery] loaded %s" % paths[i])
	print("[gallery] total=%d" % paths.size())
	_frame_camera(paths.size())


func _frame_camera(count: int) -> void:
	var cam: Camera3D = $Camera3D
	var rows: int = maxi(1, ceili(float(count) / columns))
	var width: float = mini(columns, maxi(count, 1)) * spacing
	var center := Vector3(0.0, 2.5, -(rows - 1) * spacing * 0.5)
	var dist: float = maxf(width, rows * spacing) * 0.9 + 6.0
	cam.position = center + Vector3(dist * 0.45, dist * 0.35, dist * 0.8)
	cam.look_at(center)


func _collect(dir_path: String, out: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".glb"):
			out.append(dir_path.path_join(f))
	for d: String in dir.get_directories():
		_collect(dir_path.path_join(d), out)
