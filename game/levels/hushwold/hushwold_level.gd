extends Node3D
## Hushwold plateau (vertical slice region). Spawns the player at the monastery and
## exposes terrain landmarks as debug teleport targets (F4).

@onready var terrain: TerrainWorld = $TerrainWorld
@onready var player: Player = $Player


func _ready() -> void:
	for key: String in (terrain.meta["landmarks"] as Dictionary):
		var m := Marker3D.new()
		m.name = key.capitalize()
		m.position = terrain.landmark(key) + Vector3.UP * 0.5
		m.add_to_group(&"debug_teleport")
		add_child(m)
	var spawn: Vector3 = terrain.landmark("monastery")
	terrain.prepare_area(spawn)
	player.teleport(spawn)
	player.last_safe_position = spawn
	terrain.set_target(player)
	# debug teleports / respawns: make sure collision exists wherever the player lands
	player.teleported.connect(terrain.prepare_area)
