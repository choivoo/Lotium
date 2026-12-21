extends CanvasLayer
## 전투 HUD + 미니맵 + 대화 + 메뉴(일시정지/파티·도감/인벤토리·제작/지도/설정) + 터치 조작.

var world: World
var root: Control
var hp_bar: ProgressBar
var st_bar: ProgressBar
var rs_bar: ProgressBar
var info: Label
var comp_lbl: Label
var quest_lbl: Label
var prompt_lbl: Label
var target_lbl: Label
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var toasts: VBoxContainer
var banner_box: VBoxContainer
var dlg: PanelContainer
var dlg_name: Label
var dlg_text: Label
var dlg_choices: VBoxContainer
var dlg_lines: Array = []
var dlg_cb: Callable
var dlg_pending: Array = []
var panel: PanelContainer
var panel_kind = ""
var minimap: Control
var debug_lbl: Label
var touch: Control
var stick_id = -1
var stick_origin = Vector2.ZERO
var look_id = -1
var look_last = Vector2.ZERO
var stick_knob: Panel
var stick_base: Panel
var map_draw: Control

const ACCENT := Color(0.55, 0.85, 1.0)

func setup(w: World) -> void:
	world = w
	w.hud = self
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# 상태 바
	var bars = VBoxContainer.new()
	bars.position = Vector2(20, 16)
	root.add_child(bars)
	info = lbl("", 18)
	bars.add_child(info)
	hp_bar = bar(Color(0.95, 0.35, 0.4), 260)
	st_bar = bar(Color(0.95, 0.85, 0.35), 200)
	rs_bar = bar(Color(0.7, 0.55, 1.0), 200)
	for b in [hp_bar, st_bar, rs_bar]:
		bars.add_child(b)
	comp_lbl = lbl("", 16)
	bars.add_child(comp_lbl)
	quest_lbl = lbl("", 17)
	quest_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quest_lbl.position = Vector2(-380, 200)
	quest_lbl.size = Vector2(360, 120)
	quest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(quest_lbl)
	prompt_lbl = lbl("", 22)
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	prompt_lbl.position = Vector2(-200, 90)
	prompt_lbl.size = Vector2(400, 30)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_lbl)
	target_lbl = lbl("", 18)
	target_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	target_lbl.position = Vector2(-200, 16)
	target_lbl.size = Vector2(400, 30)
	target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(target_lbl)
	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_box.position = Vector2(-300, 50)
	boss_box.custom_minimum_size = Vector2(600, 0)
	var bn = lbl(tr("EN_HOLLOW"), 20)
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(bn)
	boss_bar = bar(Color(0.75, 0.45, 1.0), 600)
	boss_box.add_child(boss_bar)
	boss_box.visible = false
	root.add_child(boss_box)
	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	toasts.position = Vector2(20, -20)
	root.add_child(toasts)
	banner_box = VBoxContainer.new()
	banner_box.set_anchors_preset(Control.PRESET_CENTER)
	banner_box.position = Vector2(-400, -170)
	banner_box.custom_minimum_size = Vector2(800, 0)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)
	minimap = Control.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-190, 14)
	minimap.size = Vector2(176, 176)
	minimap.draw.connect(_draw_minimap)
	root.add_child(minimap)
	debug_lbl = lbl("", 14)
	debug_lbl.position = Vector2(20, 300)
	root.add_child(debug_lbl)
	build_dialogue()
	build_touch()
	Game.toast.connect(toast)
	Game.changed.connect(refresh_quest)
	refresh_quest()

func lbl(t: String, size := 16) -> Label:
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func bar(c: Color, w: float) -> ProgressBar:
	var b = ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 14)
	b.show_percentage = false
	var fg = StyleBoxFlat.new()
	fg.bg_color = c
	fg.set_corner_radius_all(7)
	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(7)
	bg.border_color = Color(1, 1, 1, 0.3)
	bg.set_border_width_all(1)
	b.add_theme_stylebox_override("fill", fg)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func style(c := Color(0.07, 0.09, 0.16, 0.92)) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(14)
	s.border_color = Color(ACCENT, 0.6)
	s.set_border_width_all(2)
	s.set_content_margin_all(16)
	return s

func is_blocking() -> bool:
	return dlg.visible or panel != null

# ---------------- 매 프레임 ----------------
func _process(_delta: float) -> void:
	if world == null or world.player == null:
		return
	var p = world.player
	hp_bar.max_value = p.max_hp
	hp_bar.value = p.hp
	st_bar.value = p.stamina
	rs_bar.value = p.resonance
	info.text = "Lv.%d  ◆ %d G   HP %d/%d" % [Game.state.level, Game.state.gold, p.hp, p.max_hp]
	var a = Game.active_id()
	var ctext = ""
	if p.form != "":
		ctext = tr("H_FORM") % tr(DBc.CREATURES[p.form].name) + ("  [Q %.0f]" % p.skill_cd if p.skill_cd > 0 else "  [Q]")
	elif a != "" and is_instance_valid(world.companion):
		var c = world.companion
		ctext = "%s %s Lv.%d  HP %d/%d  ♥%d" % [tr("H_COMP"), tr(c.data.name), c.level, c.hp, c.max_hp, Game.state.bonds[a].bond]
		ctext += ("  [Q %.0f]" % c.skill_cd) if c.skill_cd > 0 else "  [Q]"
	for s in p.statuses.keys():
		ctext += "  ⟨" + tr("S_" + s) + "⟩"
	if p.counter > 0.0:
		ctext += "  ★" + tr("H_COUNTER")
	comp_lbl.text = ctext
	var pr = world.interact_prompt()
	prompt_lbl.text = ("[E] " if not Game.is_touch() else "") + pr if pr != "" and not is_blocking() else ""
	var t: Unit = p.lock if is_instance_valid(p.lock) else (world.last_target if is_instance_valid(world.last_target) and world.last_target.alive() else null)
	if t and not t is Boss and t.global_position.distance_to(p.global_position) < 20:
		target_lbl.text = ("◎ " if t == p.lock else "") + "%s  %d/%d" % [tr(t.data.name), t.hp, t.max_hp]
	else:
		target_lbl.text = ""
	boss_box.visible = world.boss_started and is_instance_valid(world.boss)
	if boss_box.visible:
		boss_bar.max_value = world.boss.max_hp
		boss_bar.value = world.boss.hp
	minimap.queue_redraw()
	if world.debug:
		var txt = "FPS %d  ·  %s  ·  %.2f\n" % [Engine.get_frames_per_second(), world.weather, Game.state.time]
		for u in world.units():
			if u is Creature and u.global_position.distance_to(p.global_position) < 25:
				txt += "%s [%s] hp %d\n" % [u.species, u.ai_state, u.hp]
		debug_lbl.text = txt
	else:
		debug_lbl.text = ""
	if touch:
		touch.visible = Game.is_touch() and not is_blocking()
	if Input.is_action_just_pressed("pause"):
		if dlg.visible:
			pass
		elif panel:
			close_panel()
		else:
			open_panel("pause")
	if not dlg.visible:
		for k in ["party", "inventory", "map"]:
			if Input.is_action_just_pressed(k):
				if panel_kind == k:
					close_panel()
				elif panel == null:
					open_panel(k)
	if Input.is_action_just_pressed("quicksave") and not is_blocking():
		Game.save_game(p.global_position)

func refresh_quest() -> void:
	if quest_lbl == null:
		return
	var txt = ""
	for q in Game.active_quests():
		var n: int = Game.state.quests[q.id]
		txt += ("◆ " if q.main else "◇ ") + tr("Q_" + q.id)
		if q.count > 1:
			txt += " (%d/%d)" % [n, q.count]
		txt += "\n"
	if txt == "":
		txt = tr("Q_NONE")
	quest_lbl.text = txt

func toast(t: String) -> void:
	var l = lbl(t, 18)
	toasts.add_child(l)
	if toasts.get_child_count() > 5:
		toasts.get_child(0).queue_free()
	var tw = l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func banner(title: String, sub := "") -> void:
	for c in banner_box.get_children():
		c.queue_free()
	var t = lbl(title, 44)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	banner_box.add_child(t)
	if sub != "":
		var s = lbl(sub, 20)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner_box.add_child(s)
	banner_box.modulate.a = 0.0
	var tw = create_tween()
	tw.tween_property(banner_box, "modulate:a", 1.0, 0.4)
	tw.tween_interval(2.4)
	tw.tween_property(banner_box, "modulate:a", 0.0, 0.8)

func form_changed(_on: bool) -> void:
	pass

# ---------------- 미니맵 ----------------
func _draw_minimap() -> void:
	var c = minimap.size / 2.0
	minimap.draw_circle(c, 88, Color(0.05, 0.1, 0.15, 0.7))
	minimap.draw_arc(c, 88, 0, TAU, 48, Color(ACCENT, 0.7), 2.0)
	var p = world.player.global_position
	var sc = 1.2
	var rot = -world.player.cam_yaw
	for k in DBc.PLACES.keys():
		var d: Vector2 = (DBc.PLACES[k] - Vector2(p.x, p.z)).rotated(rot) * sc
		if d.length() < 84:
			minimap.draw_circle(c + d, 4, Color(1, 0.9, 0.5) if ("pl_" + k) in Game.state.found else Color(0.6, 0.6, 0.6))
	var mq = Game.main_quest()
	var qp = quest_target(mq)
	if qp != Vector2.INF:
		var d2 = (qp - Vector2(p.x, p.z)).rotated(rot) * sc
		if d2.length() > 82:
			d2 = d2.normalized() * 82
		minimap.draw_circle(c + d2, 6, Color(1, 0.4, 0.3))
	for u in world.units():
		if u == world.player:
			continue
		var d3: Vector2 = (Vector2(u.global_position.x, u.global_position.z) - Vector2(p.x, p.z)).rotated(rot) * sc
		if d3.length() < 84:
			minimap.draw_circle(c + d3, 2.5, Color(1, 0.3, 0.3) if u.team == "enemy" else (Color(0.4, 1, 0.5) if u.team == "ally" else Color(0.9, 0.9, 1)))
	minimap.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(5, 5), c + Vector2(-5, 5)]), Color.WHITE)

func quest_target(q: Dictionary) -> Vector2:
	if q.is_empty():
		return Vector2.INF
	match q.target:
		"rina": return DBc.PLACES.havenfall
		"meadow", "somi": return DBc.PLACES.meadow
		"thornling", "bulkkori": return DBc.PLACES.forest
		"ruins", "braziers", "hollow": return DBc.PLACES.ruins
		"baramgit": return DBc.PLACES.cliff
		"lake": return DBc.PLACES.lake
	return Vector2.INF

# ---------------- 대화 ----------------
func build_dialogue() -> void:
	dlg = PanelContainer.new()
	dlg.add_theme_stylebox_override("panel", style())
	dlg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dlg.position = Vector2(-430, -230)
	dlg.custom_minimum_size = Vector2(860, 190)
	var v = VBoxContainer.new()
	dlg.add_child(v)
	dlg_name = lbl("", 22)
	dlg_name.add_theme_color_override("font_color", ACCENT)
	v.add_child(dlg_name)
	dlg_text = lbl("", int(20 * float(Game.settings.subtitle)))
	dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_text.custom_minimum_size = Vector2(820, 70)
	v.add_child(dlg_text)
	dlg_choices = VBoxContainer.new()
	v.add_child(dlg_choices)
	dlg.visible = false
	dlg.gui_input.connect(func(e): if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed): advance_dialogue())
	root.add_child(dlg)

func dialogue(who: String, lines: Array, choices: Array = [], cb: Callable = Callable()) -> void:
	dlg_lines = lines.duplicate()
	dlg_pending = choices
	dlg_cb = cb
	dlg_name.text = tr("N_" + who)
	dlg.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	advance_dialogue()

func advance_dialogue() -> void:
	for c in dlg_choices.get_children():
		c.queue_free()
	if dlg_lines.is_empty():
		dlg.visible = false
		capture()
		if dlg_cb.is_valid():
			dlg_cb.call()
		return
	dlg_text.text = tr(dlg_lines.pop_front())
	Sfx.play("ui")
	if dlg_lines.is_empty() and not dlg_pending.is_empty():
		for ch in dlg_pending:
			var b = btn(tr(ch[0]), func():
				dlg_pending = []
				dlg.visible = false
				capture()
				ch[1].call())
			dlg_choices.add_child(b)
		b_focus(dlg_choices)

func _unhandled_input(e: InputEvent) -> void:
	if dlg.visible and dlg_choices.get_child_count() == 0 and (e.is_action_pressed("interact") or e.is_action_pressed("attack") or e.is_action_pressed("ui_accept")):
		advance_dialogue()
		get_viewport().set_input_as_handled()

func capture() -> void:
	if panel == null and not dlg.visible and not Game.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func btn(t: String, cb: Callable, w := 0.0) -> Button:
	var b = Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 20)
	if w > 0:
		b.custom_minimum_size.x = w
	b.pressed.connect(func(): Sfx.play("ui"); cb.call())
	return b

func b_focus(c: Control) -> void:
	for ch in c.get_children():
		if ch is Button:
			ch.call_deferred("grab_focus")
			return

# ---------------- 메뉴 패널 ----------------
func open_panel(kind: String) -> void:
	close_panel()
	panel_kind = kind
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style())
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 60; panel.offset_right = -60; panel.offset_top = 40; panel.offset_bottom = -40
	root.add_child(panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var scroll = ScrollContainer.new()
	panel.add_child(scroll)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	var head = HBoxContainer.new()
	v.add_child(head)
	for k in ["pause", "party", "inventory", "map", "settings"]:
		var b = btn(tr("M_" + k), func(): open_panel(k))
		b.disabled = k == kind
		head.add_child(b)
	head.add_child(btn(" X ", close_panel))
	v.add_child(HSeparator.new())
	match kind:
		"pause": build_pause(v)
		"party": build_party(v)
		"inventory": build_inventory(v)
		"map": build_map(v)
		"settings": build_settings(v)
	b_focus(head)

func close_panel() -> void:
	if panel:
		panel.queue_free()
		panel = null
	panel_kind = ""
	capture()

func build_pause(v: VBoxContainer) -> void:
	v.add_child(lbl(tr("M_PAUSED"), 30))
	v.add_child(lbl(tr("M_PLAYTIME") % [int(Game.state.playtime / 60.0)], 18))
	v.add_child(btn(tr("M_RESUME"), close_panel, 300))
	v.add_child(btn(tr("M_SAVE"), func(): Game.save_game(world.player.global_position), 300))
	v.add_child(btn(tr("M_LOAD"), func(): if Game.load_game(): get_tree().call_group("main", "start_world"), 300))
	v.add_child(btn(tr("M_TITLE"), func(): get_tree().call_group("main", "to_title"), 300))
	v.add_child(lbl(tr("M_KEYS"), 15))

func build_party(v: VBoxContainer) -> void:
	v.add_child(lbl(tr("M_PARTY_T"), 26))
	if Game.state.party.is_empty():
		v.add_child(lbl(tr("M_NOPARTY"), 18))
	for i in Game.state.party.size():
		var id: String = Game.state.party[i]
		var b: Dictionary = Game.state.bonds[id]
		var d: Dictionary = DBc.CREATURES[b.species]
		var h = HBoxContainer.new()
		var txt = "%s%s  Lv.%d  [%s · %s]  ♥%d  %s  HP %d ATK %d DEF %d" % ["★ " if i == int(Game.state.active) else "", tr(d.name), b.level, tr("E_" + d.element), tr("RA_" + d.rarity), b.bond, tr(b.pers), d.hp, d.atk, d.def]
		h.add_child(lbl(txt, 18))
		h.add_child(btn(tr("M_SETACTIVE"), func(): world.switch_companion(i); open_panel("party")))
		v.add_child(h)
		v.add_child(lbl("   " + tr(d.desc) + "   " + tr("M_SKILL") + ": " + tr("SK_" + d.skill) + " / " + tr("M_FORM") + ": " + tr("ST_" + d.form.style), 15))
	v.add_child(HSeparator.new())
	var seen = Game.state.found.filter(func(x): return DBc.CREATURES.has(x))
	v.add_child(lbl(tr("M_DEX") % [seen.size(), DBc.CREATURES.size()], 26))
	for id in DBc.CREATURES.keys():
		var d: Dictionary = DBc.CREATURES[id]
		if id in Game.state.found:
			var evo = ""
			if d.has("evolve"):
				evo = "  → " + tr(DBc.CREATURES[d.evolve.to].name) + " (Lv.%d)" % d.evolve.level
			v.add_child(lbl("● %s  [%s · %s · %s]%s\n    %s" % [tr(d.name), tr("E_" + d.element), tr(d.habitat), tr("RA_" + d.rarity), evo, tr(d.desc)], 16))
		else:
			v.add_child(lbl("○ ???  [%s]" % tr(d.habitat), 16))
	v.add_child(lbl(tr("M_ELEMENTS"), 15))

func build_inventory(v: VBoxContainer) -> void:
	v.add_child(lbl(tr("M_INV_T") % Game.state.gold, 26))
	for cat in ["consumable", "food", "material", "equip"]:
		for id in DBc.ITEMS.keys():
			var it: Dictionary = DBc.ITEMS[id]
			var n = int(Game.state.inv.get(id, 0))
			if it.cat != cat or n <= 0:
				continue
			var h = HBoxContainer.new()
			h.add_child(lbl("%s ×%d  —  %s" % [tr(it.name), n, tr(it.desc)], 18))
			if id == "potion":
				h.add_child(btn(tr("M_USE"), func():
					if Game.use_item("potion"): world.player.heal(50)
					open_panel("inventory")))
			if id == "charm":
				h.add_child(btn(tr("M_EQUIP") if Game.state.equip != "charm" else tr("M_UNEQUIP"), func():
					Game.state.equip = "" if Game.state.equip == "charm" else "charm"
					world.player.stat_refresh()
					open_panel("inventory")))
			v.add_child(h)
	v.add_child(HSeparator.new())
	v.add_child(lbl(tr("M_CRAFT_T"), 24))
	for i in DBc.RECIPES.size():
		var r: Dictionary = DBc.RECIPES[i]
		var need = []
		for k in r.in.keys():
			need.append("%s %d/%d" % [tr(DBc.ITEMS[k].name), int(Game.state.inv.get(k, 0)), r.in[k]])
		var h = HBoxContainer.new()
		h.add_child(lbl("%s  ←  %s" % [tr(DBc.ITEMS[r.out].name), ", ".join(need)], 18))
		h.add_child(btn(tr("M_CRAFT"), func(): Game.craft(i); open_panel("inventory")))
		v.add_child(h)

func build_map(v: VBoxContainer) -> void:
	v.add_child(lbl(tr("M_MAP_T"), 26))
	map_draw = Control.new()
	map_draw.custom_minimum_size = Vector2(520, 520)
	map_draw.draw.connect(_draw_map)
	var h = HBoxContainer.new()
	h.add_child(map_draw)
	var side = VBoxContainer.new()
	side.add_child(lbl(tr("M_TRAVEL"), 20))
	for k in DBc.FAST_TRAVEL:
		var b = btn(tr("PL_" + k), func(): world.fast_travel(k); close_panel(), 220)
		b.disabled = not ("way_" + k) in Game.state.found
		side.add_child(b)
	side.add_child(lbl(tr("M_TRAVEL_HINT"), 14))
	h.add_child(side)
	v.add_child(h)

func _draw_map() -> void:
	var s = 520.0 / 260.0
	var o = Vector2(260, 260)
	map_draw.draw_rect(Rect2(Vector2.ZERO, Vector2(520, 520)), Color(0.2, 0.35, 0.25))
	map_draw.draw_circle(o + DBc.PLACES.lake * s, 20 * s, Color(0.3, 0.55, 0.85))
	map_draw.draw_circle(o + DBc.PLACES.forest * s, 35 * s, Color(0.15, 0.3, 0.18))
	map_draw.draw_circle(o + DBc.PLACES.cliff * s, 14 * s, Color(0.5, 0.48, 0.45))
	map_draw.draw_arc(o + DBc.PLACES.ruins * s, 24 * s, 0, TAU, 32, Color(0.7, 0.7, 0.65), 3)
	for k in DBc.PLACES.keys():
		var known = ("pl_" + k) in Game.state.found
		map_draw.draw_circle(o + DBc.PLACES[k] * s, 6, Color(1, 0.9, 0.5) if known else Color(0.5, 0.5, 0.5))
		map_draw.draw_string(ThemeDB.fallback_font, o + DBc.PLACES[k] * s + Vector2(8, -6), tr("PL_" + k) if known else "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	var qp = quest_target(Game.main_quest())
	if qp != Vector2.INF:
		map_draw.draw_circle(o + qp * s, 10, Color(1, 0.35, 0.3, 0.6))
	var p = world.player.global_position
	map_draw.draw_circle(o + Vector2(p.x, p.z) * s, 6, Color.WHITE)

func build_settings(v: VBoxContainer) -> void:
	v.add_child(lbl(tr("M_SET_T"), 26))
	var opts = [
		["SET_LANG", "lang", ["ko", "en"]],
		["SET_DIFF", "difficulty", ["easy", "normal", "hard"]],
		["SET_QUALITY", "quality", ["low", "medium", "high", "epic"]],
		["SET_FPS", "fps", [30, 60, 120]],
		["SET_SHAKE", "shake", [0.0, 0.5, 1.0]],
		["SET_SENS", "sens", [0.5, 1.0, 1.5, 2.0]],
		["SET_MUSIC", "music", [0.0, 0.25, 0.5, 0.75, 1.0]],
		["SET_SFX", "sfx", [0.0, 0.4, 0.8, 1.0]],
		["SET_SUB", "subtitle", [0.8, 1.0, 1.3]],
		["SET_TOUCH", "touch", ["auto", "on", "off"]],
		["SET_TSCALE", "touch_scale", [0.8, 1.0, 1.25]],
		["SET_TALPHA", "touch_alpha", [0.3, 0.55, 0.8]],
		["SET_FULL", "fullscreen", [false, true]],
	]
	for o in opts:
		var h = HBoxContainer.new()
		var l = lbl(tr(o[0]), 18)
		l.custom_minimum_size.x = 260
		h.add_child(l)
		for val in o[2]:
			var b = btn(tr("V_" + str(val)) if tr("V_" + str(val)) != "V_" + str(val) else str(val), func():
				Game.settings[o[1]] = val
				Game.save_settings()
				if o[1] == "touch_scale" or o[1] == "touch_alpha": rebuild_touch()
				open_panel("settings"))
			b.disabled = str(Game.settings[o[1]]) == str(val)
			h.add_child(b)
		v.add_child(h)
	v.add_child(lbl(tr("SET_NOTE"), 14))

# ---------------- 터치 조작 ----------------
func rebuild_touch() -> void:
	if touch:
		touch.queue_free()
	build_touch()

func build_touch() -> void:
	touch = Control.new()
	touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch.modulate.a = float(Game.settings.touch_alpha) + 0.2
	root.add_child(touch)
	var sc = float(Game.settings.touch_scale)
	stick_base = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.15)
	sb.set_corner_radius_all(int(80 * sc) - 2)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(2)
	stick_base.add_theme_stylebox_override("panel", sb)
	stick_base.size = Vector2(160, 160) * sc
	stick_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick_base.position = Vector2(60, -220 * sc)
	stick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch.add_child(stick_base)
	stick_knob = Panel.new()
	var kb = sb.duplicate()
	kb.bg_color = Color(1, 1, 1, 0.5)
	kb.set_corner_radius_all(int(35 * sc) - 2)
	stick_knob.add_theme_stylebox_override("panel", kb)
	stick_knob.size = Vector2(70, 70) * sc
	stick_knob.position = stick_base.size / 2 - stick_knob.size / 2
	stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_base.add_child(stick_knob)
	# 오른쪽: 전투 버튼 (원형 배치)
	var buttons = [["attack", "TB_ATK", Vector2(-150, -150), 110], ["heavy", "TB_HEAVY", Vector2(-280, -120), 80], ["dodge", "TB_DODGE", Vector2(-150, -285), 80],
		["jump", "TB_JUMP", Vector2(-270, -240), 76], ["companion", "TB_COMP", Vector2(-390, -110), 70], ["transform", "TB_FORM", Vector2(-380, -220), 70],
		["parry", "TB_PARRY", Vector2(-260, -350), 64], ["interact", "TB_INT", Vector2(-120, -400), 64], ["lock", "TB_LOCK", Vector2(-480, -150), 60],
		["switch", "TB_SWITCH", Vector2(-480, -240), 60], ["menu", "TB_MENU", Vector2(-90, 20), 56]]
	for b in buttons:
		var tb = Button.new()
		tb.text = tr(b[1])
		tb.add_theme_font_size_override("font_size", int(16 * sc))
		var st = StyleBoxFlat.new()
		st.bg_color = Color(0.1, 0.15, 0.25, 0.55)
		st.set_corner_radius_all(int(b[3] * sc / 2) - 2)
		st.border_color = Color(ACCENT, 0.8)
		st.set_border_width_all(2)
		tb.add_theme_stylebox_override("normal", st)
		tb.add_theme_stylebox_override("pressed", st)
		tb.add_theme_stylebox_override("hover", st)
		tb.size = Vector2(b[3], b[3]) * sc
		var anchor = Control.PRESET_BOTTOM_RIGHT if b[0] != "menu" else Control.PRESET_TOP_RIGHT
		tb.set_anchors_preset(anchor)
		tb.position = b[2] * sc if b[0] != "menu" else Vector2(-290, 20)
		tb.focus_mode = Control.FOCUS_NONE
		var act: String = b[0]
		tb.button_down.connect(func(): touch_btn(act, true))
		tb.button_up.connect(func(): touch_btn(act, false))
		touch.add_child(tb)
	touch.visible = false

func touch_btn(act: String, down: bool) -> void:
	if act == "menu":
		if down: open_panel("pause")
		return
	if act == "heavy" or down:
		world.player.action(act, down)

func _input(e: InputEvent) -> void:
	if world == null or not Game.is_touch() or is_blocking():
		return
	var vs = root.get_viewport_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x < vs.x * 0.35 and e.position.y > vs.y * 0.35 and stick_id == -1:
				stick_id = e.index
				stick_origin = e.position
				stick_base.global_position = e.position - stick_base.size / 2
			elif e.position.x > vs.x * 0.35 and look_id == -1:
				look_id = e.index
				look_last = e.position
		else:
			if e.index == stick_id:
				stick_id = -1
				world.player.touch_move = Vector2.ZERO
				stick_knob.position = stick_base.size / 2 - stick_knob.size / 2
			if e.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			var d: Vector2 = (e.position - stick_origin).limit_length(stick_base.size.x / 2)
			world.player.touch_move = d / (stick_base.size.x / 2)
			stick_knob.position = stick_base.size / 2 - stick_knob.size / 2 + d
		elif e.index == look_id:
			world.player.touch_look += (e.position - look_last)
			look_last = e.position
