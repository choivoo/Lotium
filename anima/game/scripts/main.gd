extends Node
## 진입점: 입력 매핑, 타이틀, 캐릭터 커스터마이즈, 오프닝 시네마틱, 월드 시작.

var world: World
var hud: CanvasLayer
var ui: CanvasLayer
var preview: Node3D

const KEYS := {
	"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "dodge": [KEY_CTRL, KEY_C], "parry": [KEY_F], "lock": [KEY_T],
	"interact": [KEY_E], "companion": [KEY_Q], "transform": [KEY_R], "party": [KEY_TAB], "map": [KEY_M],
	"inventory": [KEY_I], "pause": [KEY_ESCAPE], "party1": [KEY_1], "party2": [KEY_2], "party3": [KEY_3],
	"quicksave": [KEY_F5], "debug": [KEY_F3],
}
const PADS := {
	"jump": JOY_BUTTON_A, "dodge": JOY_BUTTON_B, "attack": JOY_BUTTON_X, "heavy": JOY_BUTTON_Y, "interact": JOY_BUTTON_DPAD_UP,
	"companion": JOY_BUTTON_LEFT_SHOULDER, "transform": JOY_BUTTON_RIGHT_SHOULDER, "lock": JOY_BUTTON_RIGHT_STICK,
	"sprint": JOY_BUTTON_LEFT_STICK, "pause": JOY_BUTTON_START, "party": JOY_BUTTON_BACK, "parry": JOY_BUTTON_DPAD_DOWN,
}

func _ready() -> void:
	add_to_group("main")
	setup_input()
	to_title()

func setup_input() -> void:
	for a in KEYS.keys() + ["attack", "heavy", "look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
	for a in KEYS.keys():
		for k in KEYS[a]:
			var e = InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	var m = InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT; InputMap.action_add_event("attack", m)
	var m2 = InputEventMouseButton.new(); m2.button_index = MOUSE_BUTTON_RIGHT; InputMap.action_add_event("heavy", m2)
	var m3 = InputEventMouseButton.new(); m3.button_index = MOUSE_BUTTON_MIDDLE; InputMap.action_add_event("lock", m3)
	for a in PADS.keys():
		var j = InputEventJoypadButton.new(); j.button_index = PADS[a]; InputMap.action_add_event(a, j)
	var axes = {"left": [JOY_AXIS_LEFT_X, -1], "right": [JOY_AXIS_LEFT_X, 1], "forward": [JOY_AXIS_LEFT_Y, -1], "back": [JOY_AXIS_LEFT_Y, 1],
		"look_left": [JOY_AXIS_RIGHT_X, -1], "look_right": [JOY_AXIS_RIGHT_X, 1], "look_up": [JOY_AXIS_RIGHT_Y, -1], "look_down": [JOY_AXIS_RIGHT_Y, 1]}
	for a in axes.keys():
		var j = InputEventJoypadMotion.new(); j.axis = axes[a][0]; j.axis_value = axes[a][1]; InputMap.action_add_event(a, j)

func clear() -> void:
	Engine.time_scale = 1.0
	for c in get_children():
		c.queue_free()
	world = null
	hud = null
	ui = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func panel_style() -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.08, 0.15, 0.85)
	s.set_corner_radius_all(18)
	s.border_color = Color(0.55, 0.85, 1.0, 0.6)
	s.set_border_width_all(2)
	s.set_content_margin_all(24)
	return s

func label(t: String, size: int, col := Color.WHITE) -> Label:
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0.1, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func button(t: String, cb: Callable) -> Button:
	var b = Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(320, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func(): Sfx.play("ui"); cb.call())
	return b

## 배경용 3D 장면 (타이틀/커스터마이즈 공용)
func backdrop() -> void:
	var s = Node3D.new()
	add_child(s)
	var we = WorldEnvironment.new()
	var env = Environment.new()
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.35, 0.8)
	sm.sky_horizon_color = Color(1.0, 0.7, 0.6)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	s.add_child(we)
	var l = DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-35, 40, 0)
	l.light_color = Color(1, 0.9, 0.8)
	s.add_child(l)
	var g = MeshInstance3D.new()
	var pm = PlaneMesh.new(); pm.size = Vector2(80, 80)
	g.mesh = pm
	g.material_override = Models.mat(Color(0.45, 0.7, 0.35))
	s.add_child(g)
	preview = Models.human(Game.state.custom)
	preview.position = Vector3(-1.4, 0, 0)
	preview.rotation.y = 0.5
	s.add_child(preview)
	var xs = [["somi", Vector3(0.3, 0, 0.8)], ["bulkkori", Vector3(1.6, 0, -0.2)], ["baramgit", Vector3(-2.6, 1.0, -1.0)]]
	for x in xs:
		var c = Models.creature(x[0])
		c.position = x[1]
		c.rotation.y = -0.4
		s.add_child(c)
	var cam = Camera3D.new()
	cam.position = Vector3(0.6, 1.4, 5.0)
	cam.rotation_degrees = Vector3(-6, 8, 0)
	s.add_child(cam)
	var tw = cam.create_tween().set_loops()
	tw.tween_property(cam, "position:x", -0.4, 6.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cam, "position:x", 0.6, 6.0).set_trans(Tween.TRANS_SINE)

func to_title() -> void:
	clear()
	Sfx.set_music("menu")
	ui = CanvasLayer.new()
	add_child(ui)
	var art = TextureRect.new()
	art.texture = load("res://assets/keyart.jpg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(art)
	var tw = art.create_tween().set_loops()
	tw.tween_property(art, "scale", Vector2(1.05, 1.05), 12.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(art, "scale", Vector2(1.0, 1.0), 12.0).set_trans(Tween.TRANS_SINE)
	var shade = ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.12, 0.55)
	shade.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	shade.offset_left = -520
	ui.add_child(shade)
	var box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	box.position = Vector2(-460, -230)
	box.add_theme_constant_override("separation", 12)
	ui.add_child(box)
	box.add_child(label("ANIMA", 84, Color(0.85, 0.95, 1.0)))
	box.add_child(label(tr("TITLE_SUB"), 26, Color(1, 0.9, 0.75)))
	box.add_child(Control.new())
	box.add_child(button(tr("T_NEW"), func(): Game.new_state(); customize()))
	var cont = button(tr("T_CONTINUE"), func():
		if Game.load_game(): start_world())
	cont.disabled = not Game.has_save()
	box.add_child(cont)
	box.add_child(button(tr("T_LANG"), func():
		Game.settings.lang = "en" if Game.settings.lang == "ko" else "ko"
		Game.save_settings()
		to_title()))
	if not OS.has_feature("web"):
		box.add_child(button(tr("T_QUIT"), func(): get_tree().quit()))
	var ver = label("v1.0 · Godot · " + tr("T_OFFLINE"), 14, Color(1, 1, 1, 0.7))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(16, -30)
	ui.add_child(ver)
	(box.get_child(3) as Button).call_deferred("grab_focus")

func customize() -> void:
	clear()
	backdrop()
	ui = CanvasLayer.new()
	add_child(ui)
	var pc = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", panel_style())
	pc.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	pc.position = Vector2(-520, -260)
	ui.add_child(pc)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	v.add_child(label(tr("CUS_T"), 32))
	var rows = [["CUS_HAIR", "hair", 3], ["CUS_HAIRC", "hair_color", Models.HAIR_COLORS.size()], ["CUS_SKIN", "skin", Models.SKINS.size()],
		["CUS_EYES", "eyes", Models.EYES.size()], ["CUS_OUTFIT", "outfit", Models.OUTFITS.size()]]
	for r in rows:
		var h = HBoxContainer.new()
		var l = label(tr(r[0]), 20)
		l.custom_minimum_size.x = 160
		h.add_child(l)
		var val = label(str(int(Game.state.custom[r[1]]) + 1), 20)
		val.custom_minimum_size.x = 60
		var step = func(d: int):
			Game.state.custom[r[1]] = posmod(int(Game.state.custom[r[1]]) + d, r[2])
			val.text = str(int(Game.state.custom[r[1]]) + 1)
			refresh_preview()
		var b1 = Button.new(); b1.text = " ◀ "; b1.pressed.connect(step.bind(-1)); h.add_child(b1)
		h.add_child(val)
		var b2 = Button.new(); b2.text = " ▶ "; b2.pressed.connect(step.bind(1)); h.add_child(b2)
		v.add_child(h)
	var st = button(tr("CUS_START"), intro)
	v.add_child(st)
	v.add_child(button(tr("CUS_BACK"), to_title))
	st.call_deferred("grab_focus")

func refresh_preview() -> void:
	var p = preview.get_parent()
	var t = preview.transform
	preview.queue_free()
	preview = Models.human(Game.state.custom)
	preview.transform = t
	p.add_child(preview)

## 오프닝 시네마틱: 자막 + 카메라 연출 (건너뛰기 가능)
func intro() -> void:
	clear()
	Sfx.set_music("menu")
	var lines = ["INTRO1", "INTRO2", "INTRO3", "INTRO4"]
	ui = CanvasLayer.new()
	add_child(ui)
	var bg = ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	var l = label("", 28, Color(0.95, 0.92, 1.0))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_child(l)
	var skip = button(tr("SKIP"), start_world)
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position = Vector2(-340, -80)
	ui.add_child(skip)
	for line in lines:
		if ui == null or not is_instance_valid(l):
			return
		l.text = tr(line)
		l.modulate.a = 0.0
		var tw = create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.8)
		tw.tween_interval(2.6)
		tw.tween_property(l, "modulate:a", 0.0, 0.6)
		await tw.finished
	if is_instance_valid(l):
		start_world()

func start_world() -> void:
	clear()
	world = World.new()
	add_child(world)
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud.setup(world)
	if not Game.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Game.state.quests.has("m1") and Game.state.playtime < 1.0:
		hud.banner(tr("B_CH1"), tr("B_CH1_START"))
		hud.dialogue("rina", ["D_TUT1", "D_TUT2", "D_TUT3"] if not Game.is_touch() else ["D_TUT1", "D_TUT2T", "D_TUT3"])
