extends SceneTree
func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.w_dialog.visible = false
	m._enter_battle()
	for i in 5: await process_frame
	m.sel = m.heroes[2]; m.refresh_ui()
	for i in 5: await process_frame
	print("menu size ", m.w_menu.size, " min ", m.w_menu.get_combined_minimum_size())
	for c in m.w_menu_box.get_children(): print("  ", c.get_class(), " ", c.get_combined_minimum_size(), " ", c.size)
	quit()
