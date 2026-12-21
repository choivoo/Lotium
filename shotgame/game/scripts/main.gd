extends Control
# 막잔 룰렛 — 술 + 러시안 룰렛 심리전 (오리지널)
# 잔 6개 중 몇 개가 '독주'. 순서대로 한 잔씩: 내가 마시거나, 상대에게 먹인다.
# 내가 고른 잔이 물이면 내 차례 유지. 취기가 한계에 닿으면 뻗는다.

const MAXD_ME := 6
const OPP := [
	{"id": "rena", "name": "레나", "title": "골목 바의 바텐더", "maxd": 5, "smart": 0.55, "acc": "3ae8ff",
	 "intro": ["어서 와. 오늘 밤 첫 손님이네.", "룰은 간단해. 잔은 순서대로. 마시든가, 먹이든가.", "독주가 몇 잔인지는 알려줄게. 어느 잔인지는… 비밀."],
	 "lose": "후아… 너, 술 좀 하네. 다음 테이블로 가 봐. 거긴 나처럼 착하지 않아."},
	{"id": "doyun", "name": "도윤", "title": "뒷골목 타짜", "maxd": 6, "smart": 0.75, "acc": "9cff3a",
	 "intro": ["레나 누나를 이겼다고? 운이겠지.", "난 잔 냄새만 맡아도 안다. 각오해."],
	 "lose": "말도 안 돼… 내가 잔을 잘못 읽다니. 마담한테 가 봐. 거기서 끝날 거다."},
	{"id": "veronica", "name": "베로니카", "title": "지하 카지노의 여왕", "maxd": 7, "smart": 0.95, "acc": "ff2a4a",
	 "intro": ["여기까지 걸어서 온 손님은 오랜만이네요.", "내 테이블에서는 잔이 거짓말을 하지 않아요. 거짓말하는 건 사람이죠.", "자, 마지막 잔까지."],
	 "lose": "……훌륭해요. 오늘 밤, 이 도시의 마지막 잔은 당신 거예요."},
]
const ITEMS := {
	"sniff": ["냄새 맡기", "다음 잔이 독주인지 확인"],
	"ice": ["얼음 한 조각", "다음 독주의 취기 -1"],
	"swap": ["잔 바꿔치기", "다음 잔의 내용물을 뒤집는다"],
	"hang": ["해장 꿀물", "내 취기 -1"],
	"toast": ["건배 제의", "상대의 다음 차례를 건너뛴다"],
	"dbl": ["폭탄 추가", "다음 독주의 취기 +2"],
}

var font: Font
var font_b: Font
var stage := 0
var me_d := 0
var op_d := 0
var glasses: Array = []
var known := {}           # who -> 다음 잔 정보 (true/false), 잔이 넘어가면 초기화
var ice := false
var dbl := false
var skip := {"me": false, "op": false}
var turn := "me"
var items := {"me": [], "op": []}
var busy := false
var round_no := 0
var wob := 0.0

var bg: TextureRect
var por: TextureRect
var rack: Control
var log_lb: RichTextLabel
var info_lb: Label
var me_bar: Control
var op_bar: Control
var btn_me: Button
var btn_op: Button
var item_box: HBoxContainer
var op_items_lb: Label
var dlg: PanelContainer
var dlg_tx: Label
var dlg_btns: HBoxContainer
var wobble: ColorRect
var sfx: Array = []
var bgm: AudioStreamPlayer

func _ready() -> void:
	randomize()
	font = load("res://assets/fonts/Galmuri11.ttf")
	font_b = load("res://assets/fonts/Galmuri11-Bold.ttf")
	_build()
	_title()

# ---------- UI ----------
func _style(c: Color, b: Color, w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.border_color = b; s.set_border_width_all(w)
	s.set_corner_radius_all(6); s.set_content_margin_all(10); return s

func _btn(t: String, cb: Callable, w := 200) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(w, 52)
	b.add_theme_font_override("font", font_b); b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _style(Color("2a1630"), Color("e05aa0")))
	b.add_theme_stylebox_override("hover", _style(Color("44204c"), Color("ff8ac8")))
	b.add_theme_stylebox_override("pressed", _style(Color("601e52"), Color("ffffff")))
	b.add_theme_stylebox_override("disabled", _style(Color("1a1420"), Color("4a3a50")))
	b.pressed.connect(func(): _sfx("click"); cb.call())
	return b

func _build() -> void:
	bg = TextureRect.new(); bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = _tex("res://assets/bg/bar.png"); add_child(bg)
	if bg.texture == null:
		var c := ColorRect.new(); c.color = Color("160c1c"); c.set_anchors_preset(PRESET_FULL_RECT); add_child(c)
	por = TextureRect.new(); por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; por.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	por.anchor_left = 0.5; por.anchor_right = 0.5; por.offset_left = -330; por.offset_right = 330
	por.offset_top = 24; por.offset_bottom = 560; por.pivot_offset = Vector2(330, 500)
	add_child(por)
	# 바 카운터
	var counter := ColorRect.new(); counter.color = Color(0.03, 0.02, 0.04, 0.9)
	counter.anchor_right = 1; counter.anchor_top = 1; counter.anchor_bottom = 1; counter.offset_top = -300
	add_child(counter)
	var edge := ColorRect.new(); edge.color = Color("ff5ab0"); edge.anchor_right = 1; edge.anchor_top = 1; edge.anchor_bottom = 1
	edge.offset_top = -304; edge.offset_bottom = -296; add_child(edge)
	rack = Control.new(); rack.anchor_left = 0.5; rack.anchor_right = 0.5; rack.anchor_top = 1; rack.anchor_bottom = 1
	rack.offset_left = -330; rack.offset_right = 330; rack.offset_top = -290; rack.offset_bottom = -180
	rack.draw.connect(_draw_rack); add_child(rack)
	var bt := _tex("res://assets/props/bottle.png")
	if bt:
		var bo := TextureRect.new(); bo.texture = bt; bo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		bo.anchor_left = 1; bo.anchor_right = 1; bo.anchor_top = 1; bo.anchor_bottom = 1
		bo.offset_left = -330; bo.offset_right = -200; bo.offset_top = -420; bo.offset_bottom = -180; bo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(bo)
	op_bar = Control.new(); op_bar.position = Vector2(20, 20); op_bar.size = Vector2(380, 70); op_bar.draw.connect(func(): _draw_meter(op_bar, "op")); add_child(op_bar)
	me_bar = Control.new(); me_bar.anchor_top = 1; me_bar.anchor_bottom = 1; me_bar.offset_left = 20; me_bar.offset_top = -230; me_bar.offset_right = 420; me_bar.offset_bottom = -160
	me_bar.draw.connect(func(): _draw_meter(me_bar, "me")); add_child(me_bar)
	op_items_lb = Label.new(); op_items_lb.position = Vector2(20, 96); op_items_lb.add_theme_font_size_override("font_size", 16)
	op_items_lb.add_theme_color_override("font_color", Color("e8b8d8")); add_child(op_items_lb)
	info_lb = Label.new(); info_lb.anchor_left = 0.5; info_lb.anchor_right = 0.5; info_lb.anchor_top = 1; info_lb.anchor_bottom = 1
	info_lb.offset_left = -330; info_lb.offset_right = 330; info_lb.offset_top = -176; info_lb.offset_bottom = -146
	info_lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; info_lb.add_theme_font_override("font", font_b)
	info_lb.add_theme_font_size_override("font_size", 20); add_child(info_lb)
	# 행동 버튼 (오른쪽 아래 Netlify 배지 영역 피해서 위쪽·가운데 배치)
	var act := HBoxContainer.new(); act.anchor_left = 0.5; act.anchor_right = 0.5; act.anchor_top = 1; act.anchor_bottom = 1
	act.offset_left = -215; act.offset_right = 215; act.offset_top = -140; act.offset_bottom = -88
	act.add_theme_constant_override("separation", 30); add_child(act)
	btn_me = _btn("내가 마신다", func(): _choose("me", "me")); act.add_child(btn_me)
	btn_op = _btn("상대에게 먹인다", func(): _choose("me", "op")); act.add_child(btn_op)
	item_box = HBoxContainer.new(); item_box.anchor_top = 1; item_box.anchor_bottom = 1
	item_box.offset_left = 16; item_box.offset_top = -150; item_box.offset_right = 380; item_box.offset_bottom = -10
	item_box.add_theme_constant_override("separation", 8); add_child(item_box)
	log_lb = RichTextLabel.new(); log_lb.bbcode_enabled = true; log_lb.scroll_following = true
	log_lb.anchor_left = 1; log_lb.anchor_right = 1; log_lb.offset_left = -400; log_lb.offset_right = -16; log_lb.offset_top = 16; log_lb.offset_bottom = 300
	log_lb.add_theme_font_size_override("normal_font_size", 16); log_lb.add_theme_stylebox_override("normal", _style(Color(0, 0, 0, 0.55), Color(0.9, 0.4, 0.7, 0.4), 1))
	add_child(log_lb)
	# 취기 화면 흔들림
	wobble = ColorRect.new(); wobble.set_anchors_preset(PRESET_FULL_RECT); wobble.mouse_filter = MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float amt = 0.0;
void fragment(){
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y*9.0 + TIME*1.7)*0.006*amt;
	uv.y += cos(uv.x*7.0 + TIME*1.3)*0.005*amt;
	vec3 a = texture(scr, uv).rgb;
	vec3 b = texture(scr, uv + vec2(0.012*amt*sin(TIME*0.9), 0.0)).rgb;
	vec3 c = mix(a, (a+b)*0.5, clamp(amt*0.4,0.0,0.6));
	float v = 1.0 - smoothstep(0.4, 0.95, distance(UV, vec2(0.5))) * 0.35 * amt;
	COLOR = vec4(c * v + vec3(0.12,0.0,0.05)*amt*0.3, 1.0);
}"""
	var mat := ShaderMaterial.new(); mat.shader = sh; wobble.material = mat; add_child(wobble)
	# 대화창 (버튼은 패널 왼쪽 정렬 → 배지 회피)
	dlg = PanelContainer.new(); dlg.anchor_left = 0.5; dlg.anchor_right = 0.5; dlg.anchor_top = 0.5; dlg.anchor_bottom = 0.5
	dlg.offset_left = -440; dlg.offset_right = 440; dlg.offset_top = -40; dlg.offset_bottom = 170
	dlg.add_theme_stylebox_override("panel", _style(Color(0.07, 0.03, 0.08, 0.95), Color("e05aa0"), 3))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); dlg.add_child(v)
	dlg_tx = Label.new(); dlg_tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dlg_tx.add_theme_font_size_override("font_size", 22)
	dlg_tx.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(dlg_tx)
	dlg_btns = HBoxContainer.new(); dlg_btns.alignment = BoxContainer.ALIGNMENT_CENTER; dlg_btns.add_theme_constant_override("separation", 16); v.add_child(dlg_btns)
	add_child(dlg)
	for i in 5:
		var a := AudioStreamPlayer.new(); add_child(a); sfx.append(a)
	bgm = AudioStreamPlayer.new(); bgm.volume_db = -10; add_child(bgm)
	var mb := _btn("소리 켬", func(): pass, 110); mb.toggle_mode = true; mb.position = Vector2(440, 20)
	mb.toggled.connect(func(on): AudioServer.set_bus_mute(0, on); mb.text = "소리 끔" if on else "소리 켬"); add_child(mb)

func _tex(p: String) -> Texture2D:
	return load(p) if ResourceLoader.exists(p) else null

func _sfx(n: String) -> void:
	for a in sfx:
		if not a.playing: a.stream = load("res://assets/audio/%s.wav" % n); a.play(); return

func _process(_dt: float) -> void:
	var target := clampf(float(me_d) / MAXD_ME, 0, 1) * 1.6
	wob = lerpf(wob, target, 0.03)
	(wobble.material as ShaderMaterial).set_shader_parameter("amt", wob)

func _draw_meter(c: Control, who: String) -> void:
	var d := me_d if who == "me" else op_d
	var mx := MAXD_ME if who == "me" else int(OPP[stage].maxd)
	var nm: String = "나" if who == "me" else OPP[stage].name
	c.draw_string(font_b, Vector2(0, 20), "%s  취기 %d / %d" % [nm, d, mx], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffd0e8"))
	for i in mx:
		var r := Rect2(i * 40, 30, 32, 32)
		c.draw_rect(r, Color("3a1830"))
		if i < d: c.draw_rect(r.grow(-4), Color("ff4a7a") if i >= mx - 2 else Color("e8a040"))
		c.draw_rect(r, Color(OPP[stage].acc) if who == "op" else Color("ff5ab0"), false, 2)

func _draw_rack() -> void:
	var n := glasses.size()
	var total := 6
	for i in total:
		var x := 330 + (i - (total - 1) / 2.0) * 100
		var gone := i < total - n
		var r := Rect2(x - 26, 14, 52, 76)
		var glass := Color(0.75, 0.85, 1.0, 0.25 if gone else 0.55)
		rack.draw_rect(r, glass); rack.draw_rect(r, Color(1, 1, 1, 0.7 if not gone else 0.2), false, 2)
		if not gone:
			var liquid := Color(OPP[stage].acc).lerp(Color.WHITE, 0.35)
			if i == total - n and known.has("me"):
				liquid = Color("ff3a5a") if known.me else Color("7ad8ff")
			rack.draw_rect(Rect2(x - 30, 30, 60, 62), Color(liquid, 0.18)); rack.draw_rect(Rect2(x - 22, 38, 44, 48), liquid)
			if i == total - n:
				rack.draw_string(font_b, Vector2(x - 20, 10), "다음", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

# ---------- 흐름 ----------
func say(t: String, choices: Array) -> void:
	busy = true
	dlg.visible = true; dlg_tx.text = t
	for c in dlg_btns.get_children(): c.queue_free()
	for ch in choices:
		dlg_btns.add_child(_btn(ch[0], func(): dlg.visible = false; busy = false; ch[1].call(), 220))
	_refresh()

func _title() -> void:
	stage = 0; me_d = 0
	_set_opp(); por.texture = null
	var saved := _load_stage()
	var ch := [["새 게임", func(): _save(0); _start_stage()]]
	if saved > 0: ch.push_front(["이어하기 (%d번째 테이블)" % (saved + 1), func(): stage = saved; _start_stage()])
	say("막잔 룰렛\n\n잔은 6개. 그중 몇 잔이 독주다. 맨 앞 잔부터, 내가 마시거나 상대에게 먹인다.\n내가 마신 잔이 물이면 한 번 더. 취기가 한계에 닿으면 뻗는다.\n※ 이 게임은 픽션입니다. 현실의 과음은 위험합니다.", ch)

func _set_opp() -> void:
	var o: Dictionary = OPP[stage]
	por.texture = _tex("res://assets/chars/%s.png" % o.id)
	por.modulate = Color.WHITE

func _start_stage() -> void:
	me_d = 0; op_d = 0; round_no = 0; items = {"me": [], "op": []}; skip = {"me": false, "op": false}
	_set_opp(); _play_bgm()
	log_lb.clear()
	var o: Dictionary = OPP[stage]
	_intro(o.intro, 0)

func _intro(lines: Array, i: int) -> void:
	var o: Dictionary = OPP[stage]
	say("[%s · %s]\n%s" % [o.name, o.title, lines[i]], [["다음" if i < lines.size() - 1 else "잔을 받는다", func():
		if i < lines.size() - 1: _intro(lines, i + 1)
		else: _new_round(); turn = "me"; _next_turn()]])

func _play_bgm() -> void:
	var p := "res://assets/audio/bgm.ogg"
	if ResourceLoader.exists(p) and not bgm.playing:
		bgm.stream = load(p); bgm.play(); bgm.finished.connect(bgm.play)

func _new_round() -> void:
	round_no += 1
	var spiked := clampi(1 + randi() % 3 + (1 if stage == 2 else 0), 1, 4)
	glasses.clear()
	for i in 6: glasses.append(i < spiked)
	glasses.shuffle()
	known.clear(); ice = false; dbl = false
	for who in ["me", "op"]:
		for k in 2:
			if items[who].size() < 4: items[who].append(ITEMS.keys().pick_random())
	_log("[color=#ffd080]— %d라운드: 독주 %d잔 · 물 %d잔. 잔이 섞였다. 아이템 2개 지급.[/color]" % [round_no, spiked, 6 - spiked])
	_refresh()

func _log(t: String) -> void:
	log_lb.append_text(t + "\n")

func _refresh() -> void:
	var my := turn == "me" and not busy
	btn_me.disabled = not my; btn_op.disabled = not my
	for c in item_box.get_children(): c.queue_free()
	for i in items.me.size():
		var k: String = items.me[i]
		var b := _btn("", func(): _use("me", k), 84); b.tooltip_text = ITEMS[k][0] + " — " + ITEMS[k][1]
		b.custom_minimum_size = Vector2(84, 140); b.disabled = not my
		var ct := _tex("res://assets/cards/%s.png" % k)
		if ct:
			var tr := TextureRect.new(); tr.texture = ct; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.set_anchors_preset(PRESET_FULL_RECT)
			tr.offset_left = 3; tr.offset_top = 3; tr.offset_right = -3; tr.offset_bottom = -22; tr.mouse_filter = MOUSE_FILTER_IGNORE
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; b.add_child(tr)
		var lb := Label.new(); lb.text = ITEMS[k][0]; lb.add_theme_font_size_override("font_size", 12)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lb.anchor_top = 1; lb.anchor_bottom = 1; lb.anchor_right = 1
		lb.offset_top = -20; lb.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(lb)
		item_box.add_child(b)
	var names := []
	for k in items.op: names.append(ITEMS[k][0])
	op_items_lb.text = "상대 아이템: " + (", ".join(names) if names else "없음")
	var spk := glasses.count(true)
	info_lb.text = "남은 잔 %d · 독주 %d  |  %s" % [glasses.size(), spk, "내 차례" if turn == "me" else OPP[stage].name + "의 차례"]
	if ice: info_lb.text += " · 얼음"
	if dbl: info_lb.text += " · 폭탄"
	rack.queue_redraw(); me_bar.queue_redraw(); op_bar.queue_redraw()
	var o: Dictionary = OPP[stage]
	var drunk: float = float(op_d) / o.maxd
	var dp := "res://assets/chars/%s_drunk.png" % o.id
	if drunk >= 0.6 and ResourceLoader.exists(dp): por.texture = load(dp); por.modulate = Color.WHITE
	else: por.modulate = Color(1, 1 - drunk * 0.35, 1 - drunk * 0.35)

func _use(who: String, k: String) -> void:
	if busy: return
	items[who].erase(k)
	var nm: String = "나" if who == "me" else OPP[stage].name
	_log("%s: [color=#a0e0ff]%s[/color] 사용" % [nm, ITEMS[k][0]])
	_card_fx(k)
	match k:
		"sniff":
			known[who] = glasses[0]
			if who == "me": _log("  → 다음 잔은 %s" % ("[color=#ff5a7a]독주[/color]!" if glasses[0] else "[color=#7ad8ff]물[/color]."))
		"ice": ice = true
		"swap":
			glasses[0] = not glasses[0]
			for w in known.keys(): known[w] = not known[w]
		"hang":
			if who == "me": me_d = maxi(0, me_d - 1)
			else: op_d = maxi(0, op_d - 1)
			_sfx("heal")
		"toast": skip["op" if who == "me" else "me"] = true
		"dbl": dbl = true
	_refresh()

func _card_fx(k: String) -> void:
	var ct := _tex("res://assets/cards/%s.png" % k)
	if ct == null: return
	var tr := TextureRect.new(); tr.texture = ct; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; tr.size = Vector2(220, 390); tr.mouse_filter = MOUSE_FILTER_IGNORE
	tr.position = size / 2 - tr.size / 2 + Vector2(0, 60); tr.pivot_offset = tr.size / 2; tr.scale = Vector2(0.3, 0.3); tr.modulate.a = 0
	add_child(tr)
	var tw := create_tween().set_parallel()
	tw.tween_property(tr, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tr, "modulate:a", 1.0, 0.2)
	tw.chain().tween_interval(0.6)
	tw.chain().tween_property(tr, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(tr.queue_free)

func _choose(chooser: String, target: String) -> void:
	if busy or glasses.is_empty(): return
	busy = true; _refresh()
	var g: bool = glasses.pop_front()
	known.clear()
	var dmg := 0
	if g: dmg = maxi(1, 2 + (2 if dbl else 0) - (1 if ice else 0))
	ice = false; dbl = false
	var cn: String = "나" if chooser == "me" else OPP[stage].name
	var tn: String = "나" if target == "me" else OPP[stage].name
	var how := "스스로 마셨다" if chooser == target else "%s에게 먹였다" % tn
	# 연출: 잔 들기 → 결과
	var tw := create_tween()
	if target == "op": tw.tween_property(por, "scale", Vector2(1.04, 1.04), 0.25)
	else: tw.tween_property(self, "modulate", Color(1, 0.9, 0.95), 0.25)
	await tw.finished
	await get_tree().create_timer(0.45).timeout
	if g:
		_sfx("hit")
		if target == "me": me_d += dmg
		else: op_d += dmg
		_log("%s: %s → [color=#ff5a7a]독주! 취기 +%d[/color]" % [cn, how, dmg])
		_shake(target)
	else:
		_sfx("slash")
		_log("%s: %s → [color=#7ad8ff]물이었다.[/color]" % [cn, how])
	por.scale = Vector2.ONE; modulate = Color.WHITE
	busy = false
	if _check_end(): return
	var other := "op" if chooser == "me" else "me"
	if not (chooser == target and not g):
		turn = other
		if skip[other]:
			skip[other] = false; turn = chooser
			_log("  (건배로 %s의 차례를 건너뛴다)" % ("내" if other == "me" else OPP[stage].name))
	if glasses.is_empty(): _new_round()
	_next_turn()

func _shake(target: String) -> void:
	var n: Control = por if target == "op" else self
	var base := n.position
	var tw := create_tween()
	for i in 6: tw.tween_property(n, "position", base + Vector2(randf_range(-14, 14), randf_range(-8, 8)), 0.04)
	tw.tween_property(n, "position", base, 0.05)

func _check_end() -> bool:
	var o: Dictionary = OPP[stage]
	if me_d >= MAXD_ME:
		busy = true
		say("…눈앞이 빙글빙글 돈다. 당신은 카운터에 엎어졌다.\n\n%s: \"오늘은 여기까지네.\"" % o.name, [["다시 도전", _start_stage], ["타이틀로", _title]])
		return true
	if op_d >= o.maxd:
		_sfx("win")
		if stage == OPP.size() - 1:
			_save(0)
			say("%s: \"%s\"\n\n— 엔딩 —\n도시의 모든 테이블을 쓰러뜨렸다. 막잔은 당신의 것.\n(플레이해 주셔서 감사합니다)" % [o.name, o.lose], [["처음부터", _title]])
		else:
			stage += 1; _save(stage)
			say("%s: \"%s\"" % [o.name, o.lose], [["다음 테이블로", _start_stage]])
		return true
	return false

func _next_turn() -> void:
	_refresh()
	if turn == "op" and not busy:
		await get_tree().create_timer(0.9).timeout
		_ai()

# ---------- AI ----------
func _ai() -> void:
	if busy or turn != "op" or glasses.is_empty(): return
	var o: Dictionary = OPP[stage]
	var smart: float = o.smart
	var inv: Array = items.op
	if op_d >= o.maxd - 2 and "hang" in inv: _use("op", "hang"); await _pause()
	if not known.has("op") and "sniff" in inv and randf() < smart + 0.2: _use("op", "sniff"); await _pause()
	var p := float(glasses.count(true)) / glasses.size()
	var spk: Variant = known.get("op", null)
	if randf() > smart: spk = null if spk == null else spk  # 덜 똑똑하면 확률 판단을 흐리게
	if spk == true:
		if "swap" in inv and randf() < smart: _use("op", "swap"); await _pause(); _choose("op", "op"); return
		if "dbl" in inv: _use("op", "dbl"); await _pause()
		if "toast" in inv and randf() < 0.5: _use("op", "toast"); await _pause()
		_choose("op", "me"); return
	if spk == false:
		_choose("op", "op"); return
	var noisy := p + randf_range(-0.3, 0.3) * (1.0 - smart)
	if noisy >= 0.5:
		if "dbl" in inv and p > 0.6: _use("op", "dbl"); await _pause()
		_choose("op", "me")
	else:
		if "ice" in inv and p > 0.3: _use("op", "ice"); await _pause()
		_choose("op", "op")

func _pause() -> void:
	await get_tree().create_timer(0.7).timeout

# ---------- 저장 ----------
func _save(s: int) -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"stage": s}))

func _load_stage() -> int:
	if not FileAccess.file_exists("user://save.json"): return 0
	var d = JSON.parse_string(FileAccess.open("user://save.json", FileAccess.READ).get_as_text())
	return int(d.stage) if typeof(d) == TYPE_DICTIONARY else 0
