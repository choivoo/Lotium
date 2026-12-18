extends SceneTree
func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	m.w_dialog.visible = false
	m._enter_battle()
	await process_frame
	m.sel = m.heroes[1]
	print("busy=", m.busy, " sel=", m.sel.name, " qi=", m.sel.qi, " in_world=", m.in_world)
	m._choose_skill("rain")
	print("mode=", m.mode, " targets=", m.targets(m.sel, "rain").size())
	m.click_tile(Vector2i(4, 4))
	await create_timer(4.0).timeout
	print("after: mode=", m.mode, " ye acted=", m.heroes[1].acted)
	for e in m.foes: print(e.name, " ", e.hp)
	quit()
