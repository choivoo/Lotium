extends Node
## 렌더 확인용: 월드를 띄우고 지정 위치에서 스크린샷 저장 (xvfb + opengl3)
func _ready() -> void:
	Game.settings.touch = OS.get_environment("TOUCH") if OS.has_environment("TOUCH") else "off"
	Game.new_state()
	Game.state.quests = {"m1": 0}
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.2).timeout
	main.start_world()
	var w: World = main.world
	w.hud.dlg.visible = false
	var spots = OS.get_environment("SPOTS").split(";") if OS.has_environment("SPOTS") else ["0,0,8,0"]
	var i = 0
	for s in spots:
		var p = s.split(",")
		var pl = Vector2(float(p[0]), float(p[1]))
		w.player.global_position = Vector3(pl.x, w.height(pl.x, pl.y) + 1.0, pl.y)
		w.player.cam_yaw = float(p[3])
		if p.size() > 4: Game.state.time = float(p[4])
		await get_tree().create_timer(float(p[2]) / 4.0).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/881895536929/scratchpad/shot_%d.png" % i)
		i += 1
	get_tree().quit()
