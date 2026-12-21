class_name WaterVolume
extends Node3D
## Axis-aligned body of water. The top face is the surface. Registered statically so
## gameplay queries (`surface_at`) are cheap and don't need physics overlap callbacks.

static var _active: Array[WaterVolume] = []

@export var size: Vector3 = Vector3(20, 4, 20)  ## centered on this node; surface = y + size.y/2


func _enter_tree() -> void:
	_active.append(self)


func _exit_tree() -> void:
	_active.erase(self)


func surface_y() -> float:
	return global_position.y + size.y * 0.5


func contains_xz(pos: Vector3) -> bool:
	var l: Vector3 = pos - global_position
	return absf(l.x) <= size.x * 0.5 and absf(l.z) <= size.z * 0.5 and l.y >= -size.y * 0.5 - 2.0


## Highest water surface above/around `pos`, or NAN if not in any water column.
static func surface_at(pos: Vector3) -> float:
	var best: float = NAN
	for w: WaterVolume in _active:
		if w.contains_xz(pos) and pos.y <= w.surface_y() + 0.5:
			var s: float = w.surface_y()
			if is_nan(best) or s > best:
				best = s
	return best
