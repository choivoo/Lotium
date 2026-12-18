extends Node3D
## 재기(再起) — 전투 씬. 3D 전장(Blender) + 2D 도트 캐릭터(Sprite3D 빌보드) + 터치 UI.

const N := 8
const D4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const FW := 48
const FH := 56
const ROWS := {"idle": [0, 24, true], "walk": [1, 12, true], "attack": [2, 12, false], "hurt": [3, 6, false]}
const FONT_PATH := "res://assets/fonts/Galmuri11.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/Galmuri11-Bold.ttf"

class Unit:
	var id := ""
	var name := ""
	var title := ""
	var hero := false
	var hp := 0
	var mhp := 0
	var qi := 0
	var mqi := 0
	var mv := 3
	var atk := 1.0
	var mom := 0
	var max_mom := 0
	var skills: Array = []
	var pos := Vector2i.ZERO
	var lv := 1
	var dmg := 0
	var heavy := 0
	var shape := ""
	var ranged := false
	var big := false
	var boss := false
	var stun := 0
	var bleed := 0
	var bleed_d := 0.0
	var guard := false
	var counter := false
	var moved := false
	var acted := false
	var prev = null
	var plan: Dictionary = {}
	var taunt: Unit = null
	var heavy_tog := false
	var p2 := false
	var node: Sprite3D
	var tex: Texture2D
	var portrait: AtlasTexture
	var boost := 1.0

var heroes: Array = []
var party: Array = []      # 합류한 영웅 전체
var broot: Node3D
var in_world := false
var foes: Array = []
var rocks: Array = []
var rock_nodes: Array = []
var stage := 0
var turn := 1
var sel: Unit = null
var mode := ""
var hover = null          # Vector2i 또는 null
var busy := true
var logs: Array = []
var popups: Array = []     # {pos: Vector3, text, color, life}
var shake := 0.0
var cam_yaw := 45.0
var cam_zoom := 1.0

var cam: Camera3D
var env: WorldEnvironment
var sun: DirectionalLight3D
var tiles: Dictionary = {}  # Vector2i -> MeshInstance3D
var font: Font
var font_b: Font
var ui: CanvasLayer
var overlay: Control
var w_order: HBoxContainer
var w_party: VBoxContainer
var w_menu: PanelContainer
var w_menu_box: VBoxContainer
var w_preview: Label
var w_info: RichTextLabel
var w_confirm: Button
var w_dialog: PanelContainer
var w_toast: Label
var w_bar: HBoxContainer
var w_world_bar: HBoxContainer
var anim_t := 0.0

# ================= 시작 =================
func _ready() -> void:
	randomize()
	font = load(FONT_PATH)
	font_b = load(FONT_BOLD_PATH)
	_build_world()
	_build_ui()
	_new_game()

func _join(id: String) -> void:
	for u in party:
		if u.id == id: return
	var h: Dictionary = GameData.HEROES[id]
	var u := Unit.new()
	u.id = h.id; u.name = h.name; u.title = h.title; u.hero = true
	u.hp = h.hp; u.mhp = h.hp; u.qi = h.qi; u.mqi = h.mqi; u.mv = h.mv
	u.max_mom = h.get("max_mom", 0); u.skills = h.skills
	_make_sprite(u)
	u.node.visible = false
	party.append(u); heroes = party
	_world_party_sprites()

func _new_game() -> void:
	for u in party: u.node.queue_free()
	party.clear(); heroes.clear()
	for id in GameData.START_PARTY: _join(id)
	stage = 0; ups_taken = []
	_world_reset()
	_title_screen()

const SAVE_PATH := "user://save.json"
var ups_taken: Array = []

func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"v": 1, "stage": stage, "ups": ups_taken}))

func _load_game() -> void:
	var d = JSON.parse_string(FileAccess.open(SAVE_PATH, FileAccess.READ).get_as_text())
	if typeof(d) != TYPE_DICTIONARY: _go_world(); return
	stage = int(d.stage)
	for i in stage:
		var st: Dictionary = GameData.STAGES[i]
		if st.has("join"): _join(st.join)
	for f in d.ups: _apply_up(f)
	ups_taken = d.ups
	for h in heroes: h.hp = h.mhp; h.qi = h.mqi
	_go_world()

# ================= 3D 월드 =================
func _build_world() -> void:
	broot = Node3D.new()
	add_child(broot)
	var scene: PackedScene = load("res://assets/env/battlefield.glb")
	broot.add_child(scene.instantiate())
	cam = Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52, -30, 0)
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	env = WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	# 격자 하이라이트 판
	for x in N:
		for y in N:
			var m := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(0.94, 0.94)
			m.mesh = pm
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(1, 1, 1, 0.06)
			m.material_override = mat
			m.position = Vector3(x + 0.5, 0.012, y + 0.5)
			broot.add_child(m)
			tiles[Vector2i(x, y)] = m
	_place_camera()
	_build_overworld()

func _set_mood(night: bool) -> void:
	var e := env.environment
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	if night:
		sm.sky_top_color = Color("1a1d3a"); sm.sky_horizon_color = Color("4a3d62")
		sm.ground_horizon_color = Color("3a3150"); sm.ground_bottom_color = Color("15142a")
		sun.light_color = Color("9fb2ff"); sun.light_energy = 0.55
		e.ambient_light_color = Color("5a5a8a"); e.ambient_light_energy = 0.45
		e.fog_light_color = Color("3a3458")
	else:
		sm.sky_top_color = Color("4f8f92"); sm.sky_horizon_color = Color("bcd9cf")
		sm.ground_horizon_color = Color("a9c9bf"); sm.ground_bottom_color = Color("6f9a90")
		sun.light_color = Color("fff1d8"); sun.light_energy = 1.1
		e.ambient_light_color = Color("a8bcc8"); e.ambient_light_energy = 0.32
		e.fog_light_color = Color("c4ddd4")
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.fog_enabled = true
	e.fog_density = 0.0035
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.95

func _place_camera() -> void:
	var center := Vector3(4.3, 0.6, 4.3)
	var dist := 17.5 * cam_zoom
	var pitch := deg_to_rad(27.0)
	var yaw := deg_to_rad(cam_yaw)
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.position = center + off
	cam.look_at(center, Vector3.UP)

var _px_cache := {}
func _px_meta(id: String) -> Dictionary:
	if not _px_cache.has(id):
		var m := {}
		var jp := "res://assets/px/%s.json" % id
		if FileAccess.file_exists(jp): m = JSON.parse_string(FileAccess.open(jp, FileAccess.READ).get_as_text())
		_px_cache[id] = m
	return _px_cache[id]

## 캐릭터 스프라이트: AI로 그린 6포즈 도트(assets/px) — 없으면 구형 24fps 시트(assets/chars)
const PX_HEIGHT := {"bear": 2.1, "king": 2.2, "boss": 1.85, "baek": 1.75, "hye": 1.7}
func _sprite(id: String, big := false) -> Sprite3D:
	var s := Sprite3D.new()
	var meta := _px_meta(id)
	if not meta.is_empty():
		s.texture = load("res://assets/px/%s.png" % id)
		s.hframes = int(meta.frames); s.vframes = 1
		# 머리 높이 기준으로 세계 크기 통일 (캐릭터별 도트 밀도 차이 보정)
		var body_h: float = float(meta.get("body_h", meta.h))
		s.pixel_size = PX_HEIGHT.get(id, 1.6) / body_h
		s.offset = Vector2(meta.w / 2.0 - float(meta.head_x), meta.h / 2.0 - 1.0)
		s.set_meta("px", true)
		s.set_meta("ox", s.offset.x)
	else:
		s.texture = load("res://assets/chars/%s.png" % id)
		s.hframes = 24; s.vframes = 4
		s.pixel_size = 0.034 if not big else 0.04
		s.offset = Vector2(0, FH / 2 - 2)
		s.set_meta("px", false)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.set_meta("anim", "idle"); s.set_meta("t0", -randf() * 2.0)
	var sh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34; cm.bottom_radius = 0.34; cm.height = 0.01
	sh.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0, 0, 0, 0.35)
	sh.material_override = smat
	sh.position.y = 0.015
	s.add_child(sh)
	return s

func face(s: Sprite3D, left: bool) -> void:
	s.flip_h = left
	if s.get_meta("px", false): s.offset.x = -float(s.get_meta("ox")) if left else float(s.get_meta("ox"))

## 24fps 애니메이션: idle/walk 반복, attack/hurt 1회 후 idle
func set_anim(s: Sprite3D, a: String) -> void:
	if s == null: return
	if s.get_meta("anim") == a and ROWS[a][2]: return
	s.set_meta("anim", a); s.set_meta("t0", anim_t)

func _anim_step(s: Sprite3D) -> void:
	var a: String = s.get_meta("anim")
	var f := int((anim_t - float(s.get_meta("t0"))) * 24.0)   # 24fps 틱
	if s.get_meta("px", false):
		var n := s.hframes
		var six := n >= 6
		var fr := 0; var sy := 1.0; var sx := 1.0; var jit := 0.0
		match a:
			"idle":
				fr = 0
				sy = 1.0 + 0.018 * sin(f / 24.0 * TAU * 0.8)   # 호흡
				sx = 1.0 - 0.008 * sin(f / 24.0 * TAU * 0.8)
			"walk":
				var step := (f / 5) % 4
				fr = [1, 0 if not six else 2, 1 if not six else 2, 0][step] if not six else [1, 1, 2, 2][step]
				sy = 1.0 - 0.03 * absf(sin(f / 10.0 * PI))
			"attack":
				if f < 5: fr = 3 if six else 0; sx = 0.96; sy = 1.04
				elif f < 14: fr = 4 if six else 2; sx = 1.06; sy = 0.97
				else:
					s.set_meta("anim", "idle"); s.set_meta("t0", anim_t)
			"hurt":
				fr = 5 if six else 3
				jit = (0.04 if f % 2 == 0 else -0.04) if f < 8 else 0.0
				if f >= 10: s.set_meta("anim", "idle"); s.set_meta("t0", anim_t)
		s.frame = clampi(fr, 0, n - 1)
		s.scale = Vector3(sx, sy, 1.0)
		var base_ox: float = float(s.get_meta("ox"))
		s.offset.x = (-base_ox if s.flip_h else base_ox) + jit / s.pixel_size
		return
	var r: Array = ROWS[a]
	if not r[2] and f >= r[1]:
		s.set_meta("anim", "idle"); s.set_meta("t0", anim_t); a = "idle"; r = ROWS[a]; f = 0
	s.frame = r[0] * 24 + posmod(f, r[1])

func _make_sprite(u: Unit) -> void:
	var s := _sprite(u.id, u.big)
	face(s, not u.hero)
	u.node = s
	u.tex = s.texture
	broot.add_child(s)
	var at := AtlasTexture.new()
	at.atlas = u.tex
	if s.get_meta("px", false):
		var mt := _px_meta(u.id)
		var hx := int(mt.head_x); var top := int(mt.h) - int(mt.body_h)
		var sz := int(float(mt.body_h) * 0.42)
		at.region = Rect2(hx - sz / 2, top, sz, sz)
	else:
		at.region = Rect2(12, 4, 24, 24)
	u.portrait = at

func tile_world(p: Vector2i) -> Vector3:
	return Vector3(p.x + 0.5, 0.0, p.y + 0.5)

# ================= 판 유틸 =================
func alive_units() -> Array:
	return (heroes + foes).filter(func(u): return u.hp > 0)

func unit_at(p: Vector2i) -> Unit:
	for u in alive_units():
		if u.pos == p: return u
	return null

func in_b(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < N and p.y < N

func is_free(p: Vector2i) -> bool:
	return in_b(p) and not rocks.has(p) and unit_at(p) == null

func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func reach(u: Unit, mv: int, block := {}) -> Array:
	var seen := {u.pos: 0}
	var q := [u.pos]
	var out := []
	while q.size() > 0:
		var c: Vector2i = q.pop_front()
		var d: int = seen[c]
		if d == mv: continue
		for dd in D4:
			var n: Vector2i = c + dd
			if seen.has(n) or not in_b(n) or rocks.has(n): continue
			var o := unit_at(n)
			if o and o.hero != u.hero: continue
			seen[n] = d + 1
			q.append(n)
			if o == null and not block.has(n): out.append(n)
	return out

# ================= 연출 =================
func toast(t: String) -> void:
	logs.append("— " + t)
	w_toast.text = t
	w_toast.visible = true
	w_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(w_toast, "modulate:a", 0.0, 0.4)

func pop(u: Unit, t: String, c: Color) -> void:
	popups.append({"pos": u.node.position + Vector3(0, 1.7 if not u.big else 2.1, 0), "text": t, "color": c, "life": 1.0})

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func move_unit(u: Unit, p: Vector2i) -> void:
	u.pos = p
	set_anim(u.node, "walk")
	var tw := create_tween()
	tw.tween_property(u.node, "position", tile_world(p), 0.28).set_trans(Tween.TRANS_SINE)
	await tw.finished
	set_anim(u.node, "idle")

func lunge(u: Unit, target: Vector2i) -> void:
	set_anim(u.node, "attack")
	var base := tile_world(u.pos)
	var dir := (tile_world(target) - base).normalized() * 0.35
	var tw := create_tween()
	tw.tween_property(u.node, "position", base + dir, 0.08)
	tw.tween_property(u.node, "position", base, 0.14)

func hurt(src, t: Unit, amt: float) -> void:
	if t.hp <= 0: return
	var a: float = src.atk * src.boost if src is Unit else 1.0
	var d := roundi(amt * a)
	if t.guard: d = roundi(d / 2.0)
	t.hp = maxi(0, t.hp - d)
	logs.append("%d턴 · %s → %s : %d 피해" % [turn, src.name if src is Unit else "출혈", t.name, d])
	shake = minf(0.25, 0.05 + d / 200.0)
	pop(t, str(d), Color("ff9a8a") if t.hero else Color.WHITE)
	set_anim(t.node, "hurt")
	t.node.modulate = Color(3, 3, 3)
	var tw := create_tween()
	tw.tween_property(t.node, "modulate", Color.WHITE, 0.25)
	if t.hp == 0:
		pop(t, "쓰러짐", Color("ffd76a"))
		t.plan = {}
		var tw2 := create_tween()
		tw2.tween_property(t.node, "modulate", Color(1, 1, 1, 0.0), 0.6)
		tw2.tween_callback(func(): t.node.visible = false)
	if t.boss and not t.p2 and t.hp > 0 and t.hp < t.mhp / 2:
		t.p2 = true; t.dmg += 5
		toast("%s: \"혈랑마공 제2성!\" — 매 턴 강공을 펼친다" % t.name)

func stun_foe(e: Unit, why: String) -> void:
	e.stun = 1; e.plan = {}
	pop(e, why, Color("ffd76a"))

# ================= 적 AI =================
func shape_tiles(shp: String, from: Vector2i, t: Vector2i) -> Array:
	var ts := [t]
	if shp == "sweep":
		var d := t - from
		ts.append(t + Vector2i(d.y, d.x)); ts.append(t - Vector2i(d.y, d.x))
	elif shp == "cross":
		for dd in D4: ts.append(t + dd)
	return ts.filter(func(p): return in_b(p))

func plan_all() -> void:
	var res := {}
	for e in foes:
		if e.hp <= 0: continue
		if e.stun > 0: e.plan = {}; continue
		var hs := heroes.filter(func(h): return h.hp > 0)
		if hs.is_empty(): return
		var tg: Unit
		if e.taunt and e.taunt.hp > 0: tg = e.taunt
		else:
			hs.sort_custom(func(a, b): return dist(a.pos, e.pos) * 1000 + a.hp < dist(b.pos, e.pos) * 1000 + b.hp)
			tg = hs[0]
		e.taunt = null
		var hv := false
		if e.heavy > 0:
			if e.boss and e.p2: hv = true
			else:
				e.heavy_tog = not e.heavy_tog; hv = e.heavy_tog
		var opts := [e.pos] + reach(e, e.mv, res)
		var from = null
		var tl := []
		var ok := opts.filter(func(p): var dd := dist(p, tg.pos); return (dd >= 2 and dd <= 5) if e.ranged else dd == 1)
		if ok.size() > 0:
			ok.sort_custom(func(a, b): return dist(a, e.pos) < dist(b, e.pos))
			from = ok[0]
			tl = [tg.pos] if e.ranged else shape_tiles(e.shape if hv else "", from, tg.pos)
		else:
			opts.sort_custom(func(a, b): return dist(a, tg.pos) < dist(b, tg.pos))
			from = opts[0]
		res[from] = true
		e.plan = {"from": from, "tiles": tl, "tg": tg, "heavy": hv and tl.size() > 0, "dmg": e.heavy if hv else e.dmg}

func foe_phase() -> void:
	for e in foes:
		if e.hp <= 0: continue
		if e.bleed > 0:
			e.bleed -= 1
			hurt(null, e, e.bleed_d)
			await wait(0.25)
			if e.hp <= 0: continue
		if e.stun > 0:
			e.stun -= 1; continue
		var p: Dictionary = e.plan
		if p.is_empty(): continue
		if p["from"] != e.pos:
			if not is_free(p["from"]):
				pop(e, "길이 막힘", Color("9fd8ff")); await wait(0.35); continue
			if dist(e.pos, p["from"]) > e.mv + 1:
				pop(e, "자세 붕괴", Color("9fd8ff")); await wait(0.35); continue
			await move_unit(e, p["from"])
		if p.tiles.is_empty(): continue
		if p.heavy and e.boss and not e.has_meta("cut"):
			e.set_meta("cut", true)
			await cutin(e.id, "혈랑마공" if e.id in ["boss", "king"] else "강공", Color("b01818"))
		lunge(e, p.tiles[0])
		for tt in p.tiles: spawn_fx("blood" if p.heavy else "hit", tile_world(tt), 2.2 if p.heavy else 1.5)
		await wait(0.12)
		for t in p.tiles:
			var h := unit_at(t)
			if h and h.hero:
				hurt(e, h, p.dmg)
				if h.counter and h.hp > 0 and dist(h.pos, e.pos) == 1:
					await wait(0.18)
					lunge(h, e.pos)
					pop(h, "반격!", Color("ffd76a"))
					hurt(h, e, p.dmg * 0.8)
		await wait(0.4)
		if heroes.all(func(h): return h.hp <= 0): return

# ================= 플레이어 기술 =================
func targets(u: Unit, key: String) -> Array:
	var s: Dictionary = GameData.SKILLS[key]
	var out := []
	if u == null: return []
	if s.k == "self": return [u.pos]
	for x in N:
		for y in N:
			var p := Vector2i(x, y)
			var d := dist(u.pos, p)
			var o := unit_at(p)
			if s.k == "dash":
				var dv := p - u.pos
				if (dv.x != 0 and dv.y != 0) or d < 2 or d > 4 or o == null or o.hero: continue
				var st := Vector2i(signi(dv.x), signi(dv.y))
				var clear := true
				for i in range(1, d):
					if not is_free(u.pos + st * i): clear = false
				if clear: out.append(p)
				continue
			if d < s.r[0] or d > s.r[1]: continue
			if s.k == "enemy" and o and not o.hero: out.append(p)
			elif s.k == "ally" and o and o.hero: out.append(p)
			elif s.k == "area" and not rocks.has(p): out.append(p)
	return out

func estimate(u: Unit, key: String, o: Unit):
	if o == null or o.hero: return null
	var s: Dictionary = GameData.SKILLS[key]
	if not s.has("dmg"): return null
	var d: float = s.dmg + (u.mom * 14 if key == "fin" else 0)
	var r := roundi(d * u.atk)
	return roundi(r / 2.0) if o.guard else r

func gain_mom(u: Unit) -> void:
	if u.max_mom > 0 and u.mom < u.max_mom:
		u.mom += 1
		pop(u, "기세 %d" % u.mom, Color("ffb85a"))

func do_skill(u: Unit, key: String, t: Vector2i) -> void:
	var s: Dictionary = GameData.SKILLS[key]
	u.qi -= s.c
	var o := unit_at(t)
	if ULT.has(key) and ULT[key] == u.id:
		await cutin(u.id, s.n, Color("3a6ad0") if u.id in ["jin", "hye"] else Color("d23a2a"))
	if o and o != u: lunge(u, t)
	var fxn: String = SKILL_FX.get(key, "hit")
	if key in ["rain", "volley"]:
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if (dx + dy) % 2 == 0: spawn_fx(fxn, tile_world(t + Vector2i(dx, dy)), 1.6)
	elif key == "fin":
		spawn_fx("slash", tile_world(t), 2.6); spawn_fx("gold", tile_world(t), 2.2)
	else:
		spawn_fx(fxn, tile_world(t), 1.8)
	match key:
		"slash":
			hurt(u, o, 14); gain_mom(u)
		"dash":
			var st := Vector2i(signi(t.x - u.pos.x), signi(t.y - u.pos.y))
			await move_unit(u, t - st)
			lunge(u, t); hurt(u, o, 12); gain_mom(u)
		"fin":
			var m := u.mom
			u.mom = 0
			if m >= 3: shake = 0.35
			hurt(u, o, 18 + m * 14)
			if m >= 2 and o.hp > 0: stun_foe(o, "파훼!")
		"breath", "iron":
			u.qi = mini(u.mqi, u.qi + s.gain); u.guard = true; u.counter = true
			pop(u, s.n, Color("8fd8ff"))
		"dagger":
			hurt(u, o, 9)
			if o.hp > 0: o.bleed = 3; o.bleed_d = 5 * u.atk
		"acu":
			stun_foe(o, "점혈!")
		"pill":
			o.hp = mini(o.mhp, o.hp + 35); o.bleed = 0
			pop(o, "+35", Color("7dff9a"))
		"rain":
			for e in foes.duplicate():
				if e.hp > 0 and absi(e.pos.x - t.x) <= 1 and absi(e.pos.y - t.y) <= 1:
					hurt(u, e, 8)
					if e.hp > 0: e.bleed = 3; e.bleed_d = 4 * u.atk
		"palm":
			hurt(u, o, 12)
			if o.hp > 0:
				var np := o.pos + (o.pos - u.pos)
				if is_free(np): await move_unit(o, np)
				else:
					pop(o, "충돌!", Color("ffd76a")); hurt(u, o, 8)
					var b := unit_at(np)
					if b and not b.hero: hurt(u, b, 8)
		"arrow":
			hurt(u, o, 13)
		"snipe":
			hurt(u, o, 26)
			if o.hp > 0 and not o.plan.is_empty() and o.plan.heavy:
				o.plan = {}; pop(o, "강공 저지!", Color("ffd76a"))
		"volley":
			for e in foes.duplicate():
				if e.hp > 0 and absi(e.pos.x - t.x) <= 1 and absi(e.pos.y - t.y) <= 1: hurt(u, e, 10)
		"hawk":
			u.qi = mini(u.mqi, u.qi + s.gain); u.boost = 1.5
			pop(u, "응안", Color("8fd8ff")); await wait(0.3); return
		"staff":
			hurt(u, o, 12)
			if o.hp > 0:
				var np2 := o.pos + (o.pos - u.pos)
				if is_free(np2): await move_unit(o, np2)
		"mantra":
			hurt(u, o, 8)
			if o.hp > 0: stun_foe(o, "항마!")
		"mercy":
			for h in heroes:
				if h.hp > 0 and dist(h.pos, u.pos) <= 2:
					h.hp = mini(h.mhp, h.hp + 25); pop(h, "+25", Color("7dff9a"))
		"bell":
			for h in heroes:
				if h.hp > 0 and dist(h.pos, u.pos) <= 2: h.guard = true
			pop(u, "금종조", Color("8fd8ff"))
		"roar":
			u.guard = true
			pop(u, "사자후", Color("ffd76a")); shake = 0.2
			for e in foes:
				if e.hp > 0 and dist(e.pos, u.pos) <= 4: e.taunt = u
			plan_all()
			toast("적들이 백진에게 시선을 돌렸다")
	u.boost = 1.0
	await wait(0.3)

# ================= 턴 흐름 =================
func start_turn() -> void:
	for h in heroes:
		h.moved = false; h.acted = false; h.guard = false; h.counter = false; h.prev = null
		if h.hp > 0: h.qi = mini(h.mqi, h.qi + 8)
	for e in foes: e.guard = false
	sel = null
	for h in heroes:
		if h.hp > 0: sel = h; break
	mode = ""; busy = false
	refresh_ui()

func end_turn() -> void:
	if busy: return
	busy = true; sel = null; mode = ""
	refresh_ui()
	await foe_phase()
	if await check_end(): return
	turn += 1
	plan_all()
	start_turn()

func check_end() -> bool:
	if heroes.all(func(h): return h.hp <= 0):
		busy = true
		await wait(0.7)
		show_dialog([["narr", "", "청운문의 불씨가 꺼졌다… 다시 일어서라."]], [["처음부터 다시", _new_game]])
		return true
	if foes.all(func(e): return e.hp <= 0):
		busy = true
		await wait(0.8)
		_victory()
		return true
	return false

func click_tile(p: Vector2i) -> void:
	if busy: return
	var u := sel
	var o := unit_at(p)
	if mode != "":
		if targets(u, mode).has(p):
			busy = true
			var k := mode
			mode = ""
			refresh_ui()
			await do_skill(u, k, p)
			u.acted = true; u.moved = true
			if await check_end(): return
			busy = false
			for h in heroes:
				if h.hp > 0 and not h.acted: sel = h; break
			refresh_ui()
			if heroes.all(func(h): return h.hp <= 0 or h.acted):
				await wait(0.35); end_turn()
			return
		mode = ""
		refresh_ui()
		if o == null: return
	if o and o.hero:
		sel = o; refresh_ui(); return
	if u and not u.moved and not u.acted and reach(u, u.mv).has(p):
		u.prev = u.pos
		busy = true
		await move_unit(u, p)
		u.moved = true; busy = false
		refresh_ui()

func undo_move() -> void:
	var u := sel
	if u and u.prev != null and not u.acted and not busy:
		u.pos = u.prev; u.node.position = tile_world(u.pos); u.prev = null; u.moved = false
		refresh_ui()

# ================= 스테이지 =================
func load_stage(i: int) -> void:
	var st: Dictionary = GameData.STAGES[i]
	stage = i; turn = 1
	rocks = st.rocks.duplicate()
	for r in rock_nodes: r.queue_free()
	rock_nodes.clear()
	for r in rocks: _spawn_rock(r)
	var spots := [Vector2i(1, 3), Vector2i(1, 5), Vector2i(0, 4), Vector2i(1, 1), Vector2i(0, 6), Vector2i(0, 2)]
	for j in heroes.size():
		var h: Unit = heroes[j]
		h.pos = spots[j]; h.node.position = tile_world(h.pos); h.mom = 0; h.bleed = 0; h.boost = 1.0
		h.node.visible = true; h.node.modulate = Color.WHITE
	for e in foes: e.node.queue_free()
	foes.clear()
	for f in st.foes:
		var t: Dictionary = GameData.ENEMIES[f[0]]
		var e := Unit.new()
		e.id = f[0]; e.name = t.name; e.lv = t.lv; e.hp = t.hp; e.mhp = t.hp; e.dmg = t.dmg; e.mv = t.mv
		e.heavy = t.get("heavy", 0); e.shape = t.get("shape", ""); e.ranged = t.get("ranged", false)
		e.big = t.get("big", false); e.boss = t.get("boss", false)
		e.pos = Vector2i(f[1], f[2])
		_make_sprite(e)
		e.node.position = tile_world(e.pos)
		e.node.visible = true
		foes.append(e)
	_set_mood(st.night)
	plan_all()
	start_turn()
	toast("적이 예고한 붉은 칸을 피하거나, 막거나, 먼저 끊어라")

func _spawn_rock(p: Vector2i) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.38; sm.height = 0.5; sm.radial_segments = 7; sm.rings = 4
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("7d8279")
	m.material_override = mat
	m.position = tile_world(p) + Vector3(0, 0.15, 0)
	m.rotation.y = randf() * TAU
	add_child(m)
	rock_nodes.append(m)

func _victory() -> void:
	sfx("win")
	var st: Dictionary = GameData.STAGES[stage]
	if stage == GameData.STAGES.size() - 1:
		show_dialog(GameData.ENDING, [["처음부터 다시", func(): DirAccess.remove_absolute(SAVE_PATH); _new_game()]], "end")
		return
	for h in heroes:
		if h.hp <= 0: h.hp = 1
		h.hp = mini(h.mhp, h.hp + roundi(h.mhp * 0.4)); h.qi = mini(h.mqi, h.qi + 30)
	var picks := GameData.UPGRADES.filter(func(up): return (up.f != "yeon" or _has("yeon")) and (up.f != "hye" or _has("hye")))
	picks.shuffle()
	picks = picks.slice(0, 3)
	var choices := []
	for up in picks:
		choices.append([up.n + "\n" + up.d, func(): _apply_up(up.f); ups_taken.append(up.f); stage += 1; _save(); _go_world()])
	var lines: Array = st.get("after", []).duplicate()
	lines.append(["narr", "", "승리 — 깨달음을 얻다. 모두 체력 40%·내력 30 회복. 하나를 택하라."])
	show_dialog(lines, choices)

func _has(id: String) -> bool:
	for u in party:
		if u.id == id: return true
	return false

func _unit(id: String) -> Unit:
	for u in party:
		if u.id == id: return u
	return null

func _apply_up(f: String) -> void:
	var j: Unit = heroes[0]; var y: Unit = heroes[1]; var b: Unit = heroes[2]
	match f:
		"jin_qi": j.mqi += 20; j.atk += 0.15
		"move": for h in heroes: h.mv += 1
		"ye_atk": y.atk += 0.35
		"hp": for h in heroes: h.mhp += 25; h.hp += 25
		"mom": j.max_mom += 2
		"heal": for h in heroes: h.hp = h.mhp; h.qi = h.mqi
		"baek": b.atk += 0.4; b.mhp += 30; b.hp += 30
		"yeon": _unit("yeon").atk += 0.3
		"hye": var hh := _unit("hye"); hh.mhp += 40; hh.hp += 40; hh.mqi += 20

var mus: AudioStreamPlayer
var sfxp: Array = []
var muted := false
var cur_bgm := ""

func bgm(n: String) -> void:
	if n == cur_bgm or mus == null: return
	cur_bgm = n; mus.stream = load("res://assets/audio/bgm_%s.ogg" % n); mus.play()

func sfx(n: String) -> void:
	for a in sfxp:
		if not a.playing:
			a.stream = load("res://assets/audio/%s.wav" % n); a.play(); return

func _saved_stage() -> int:
	if not FileAccess.file_exists(SAVE_PATH): return 0
	var d = JSON.parse_string(FileAccess.open(SAVE_PATH, FileAccess.READ).get_as_text())
	return int(d.stage) if typeof(d) == TYPE_DICTIONARY and d.has("stage") else 0

func _title_screen() -> void:
	bgm("title")
	_set_mood(false)
	broot.visible = false; wroot.visible = true; wcam.current = true
	w_pos = Vector3(30, 0, -20); w_pos.y = w_height(30, -20)
	var c := w_pos + Vector3(0, 2, 0)
	wcam.position = c + Vector3(30, 26, 30); wcam.look_at(c, Vector3.UP)
	show_dialog([["narr", "", "재기(再起)  v1.0\n망한 문파 청운문을 다시 일으키고, 원수 혈랑문에게 복수하라.\n\n· 제자를 눌러 푸른 칸으로 이동 → 기술 선택 → 노란 칸의 대상 선택\n· 붉은 칸은 적의 다음 공격 예고. 피하거나, 막거나, 먼저 끊어라.\n· 터치: 대상을 한 번 눌러 확인, 한 번 더 눌러 결정\n· 대륙: 땅을 눌러 이동, 금빛 기둥이 다음 목적지"]], (([["이어하기 (%d장)" % (_saved_stage() + 1), _load_game]] if _saved_stage() > 0 else []) + [["새 게임", func(): DirAccess.remove_absolute(SAVE_PATH); _go_world()]]), "title")

func _stage_intro() -> void:
	var st: Dictionary = GameData.STAGES[stage]
	_set_mood(st.night)
	var lines: Array = [["narr", "", st.sub + "\n" + st.title]] + st.talk
	if st.has("join") and not _has(st.join):
		_join(st.join)
		lines.append(["narr", "", "%s 합류!" % GameData.HEROES[st.join].name])
	show_dialog(lines, [["전투 개시", func(): _enter_battle()]], "ch%d" % stage)

func _enter_battle() -> void:
	bgm("battle")
	in_world = false
	wroot.visible = false; broot.visible = true
	cam.current = true
	for h in party: h.node.visible = true
	sun.rotation_degrees = Vector3(-52, -30, 0)
	_set_mood(GameData.STAGES[stage].night)
	load_stage(stage)

# ================= 입력 =================
var pending_tap = null
func _unhandled_input(ev: InputEvent) -> void:
	if in_world:
		_world_input(ev); return
	if ev is InputEventMouseMotion:
		var p = pick(ev.position)
		if p != hover:
			hover = p; refresh_info()
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: cam_zoom = clampf(cam_zoom - 0.08, 0.6, 1.4); _place_camera()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam_zoom = clampf(cam_zoom + 0.08, 0.6, 1.4); _place_camera()
		elif ev.button_index == MOUSE_BUTTON_RIGHT: mode = ""; refresh_ui()
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			var p = pick(ev.position)
			if p == null: return
			var touch: bool = ev.device == InputEvent.DEVICE_ID_EMULATION
			if touch and mode != "" and sel and targets(sel, mode).has(p) and pending_tap != p:
				pending_tap = p; hover = p; refresh_info(); return
			pending_tap = null
			hover = p
			click_tile(p)
	elif ev is InputEventMagnifyGesture:
		cam_zoom = clampf(cam_zoom / ev.factor, 0.6, 1.4); _place_camera()
	elif ev is InputEventKey and ev.pressed and not busy and not w_dialog.visible:
		if ev.keycode == KEY_E: end_turn()
		elif ev.keycode == KEY_ESCAPE: mode = ""; refresh_ui()
		elif ev.keycode == KEY_SPACE and mode != "" and hover != null: click_tile(hover)
		elif ev.keycode >= KEY_1 and ev.keycode <= KEY_4 and sel:
			var i: int = ev.keycode - KEY_1
			if i < sel.skills.size(): _choose_skill(sel.skills[i])

func pick(sp: Vector2):
	# 캐릭터 몸통을 눌러도 그 칸 선택
	var best = null; var bd := 1e9
	for u in heroes + foes:
		if u.hp <= 0 or u.node == null or not u.node.visible: continue
		var foot := cam.unproject_position(u.node.position)
		var head := cam.unproject_position(u.node.position + Vector3(0, 1.6 if not u.big else 2.0, 0))
		var hw := absf(foot.y - head.y) * 0.32
		if sp.x > foot.x - hw and sp.x < foot.x + hw and sp.y < foot.y + 6 and sp.y > head.y:
			var d := absf(sp.x - foot.x) + (foot.y - sp.y) * 0.1
			if d < bd: bd = d; best = u.pos
	if best != null: return best
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	if absf(d.y) < 0.001: return null
	var t := -o.y / d.y
	if t < 0: return null
	var w := o + d * t
	var p := Vector2i(floori(w.x), floori(w.z))
	return p if in_b(p) else null

func _choose_skill(k: String) -> void:
	if busy or sel == null or sel.acted: return
	var s: Dictionary = GameData.SKILLS[k]
	if sel.qi < s.c or (s.get("mom", false) and sel.mom == 0) or targets(sel, k).is_empty(): return
	if s.k == "self":
		mode = k; click_tile(sel.pos)
	else:
		mode = "" if mode == k else k
		refresh_ui()

# ================= 매 프레임 =================
func _process(dt: float) -> void:
	anim_t += dt
	for u in heroes + foes:
		if u.node and u.node.visible: _anim_step(u.node)
	_layout()
	if in_world:
		_world_process(dt); return
	# 하이라이트
	var mv := []
	if sel and mode == "" and not busy and not sel.moved and not sel.acted: mv = reach(sel, sel.mv)
	var tg := targets(sel, mode) if (mode != "" and sel) else []
	var danger := {}
	for e in foes:
		if e.hp > 0 and not e.plan.is_empty():
			for t in e.plan.tiles: danger[t] = danger.get(t, 0) + e.plan.dmg
	var hv_foe: Unit = unit_at(hover) if hover != null else null
	var pulse := 0.5 + 0.5 * sin(anim_t * 6.0)
	for p in tiles:
		var m: MeshInstance3D = tiles[p]
		var c := Color(1, 1, 1, 0.05 if (p.x + p.y) % 2 == 0 else 0.0)
		if mv.has(p): c = Color(0.3, 0.75, 0.9, 0.5)
		if danger.has(p):
			var strong: bool = hv_foe != null and not hv_foe.hero and not hv_foe.plan.is_empty() and hv_foe.plan.tiles.has(p)
			c = Color(0.9, 0.18, 0.12, 0.75 if strong else 0.4 + 0.15 * pulse)
		if tg.has(p): c = Color(0.95, 0.82, 0.3, 0.45 + 0.25 * pulse)
		if mode == "rain" and hover != null and tg.has(hover) and absi(p.x - hover.x) <= 1 and absi(p.y - hover.y) <= 1: c = Color(1, 0.95, 0.6, 0.7)
		if hover == p: c = c.lerp(Color(1, 1, 1, 0.5), 0.35)
		(m.material_override as StandardMaterial3D).albedo_color = c
	# 카메라 흔들림
	if shake > 0.0:
		_place_camera()
		cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake
		shake = maxf(0.0, shake - dt * 1.2)
		if shake == 0.0: _place_camera()
	for pp in popups: pp.life -= dt * 0.9; pp.pos.y += dt * 0.6
	popups = popups.filter(func(pp): return pp.life > 0)

func _layout() -> void:
	for w in [w_order, w_party, w_bar, w_info.get_parent()]: w.visible = not in_world
	if in_world: w_menu.visible = false; w_confirm.visible = false
	w_world_bar.visible = in_world and not w_dialog.visible
	var vs := get_viewport().get_visible_rect().size
	w_party.position = Vector2(vs.x - 252, 10)
	var ip: Control = w_info.get_parent()
	ip.position = Vector2(12, vs.y - 64 - ip.size.y)
	w_bar.position = Vector2(12, vs.y - 54)
	w_world_bar.position = Vector2(12, vs.y - 54)
	w_confirm.position = Vector2(vs.x - 180, vs.y - 156)
	w_toast.position = Vector2(vs.x / 2 - 300, 86)
	if w_menu.visible: _place_menu()
	overlay.queue_redraw()

# ================= UI =================
func _style(bg: Color, border: Color, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_content_margin_all(8)
	s.shadow_color = Color(0, 0, 0, 0.45); s.shadow_size = 4
	return s

func _build_ui() -> void:
	mus = AudioStreamPlayer.new(); mus.volume_db = -8; add_child(mus)
	mus.finished.connect(func(): mus.play())
	for i in 6: var a := AudioStreamPlayer.new(); a.volume_db = -4; add_child(a); sfxp.append(a)
	var mb := Button.new(); mb.text = "소리 켬"; mb.add_theme_font_override("font", font); mb.toggle_mode = true; mb.position = Vector2(560, 8); mb.custom_minimum_size = Vector2(110, 40)
	mb.toggled.connect(func(on): muted = on; mb.text = "소리 끔" if on else "소리 켬"; AudioServer.set_bus_mute(0, on))
	var ml := CanvasLayer.new(); ml.layer = 50; add_child(ml); ml.add_child(mb)
	ui = CanvasLayer.new()
	add_child(ui)
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 16
	th.set_stylebox("panel", "PanelContainer", _style(Color(0.06, 0.15, 0.16, 0.9), Color("6d9a90")))
	th.set_stylebox("normal", "Button", _style(Color("1d3a3b"), Color("4f7c76")))
	th.set_stylebox("hover", "Button", _style(Color("2c5352"), Color("c9b36a")))
	th.set_stylebox("pressed", "Button", _style(Color("e9d78a"), Color("fff2b8")))
	th.set_stylebox("disabled", "Button", _style(Color(0.1, 0.2, 0.2, 0.5), Color(0.3, 0.45, 0.42, 0.5)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Color("e8efe8"))
	th.set_color("font_pressed_color", "Button", Color("1a2b2a"))
	th.set_color("font_hover_color", "Button", Color("fff6d0"))
	th.set_color("font_disabled_color", "Button", Color(0.6, 0.7, 0.68, 0.5))
	th.set_color("font_color", "Label", Color("e8efe8"))
	th.set_color("default_color", "RichTextLabel", Color("cfe0d8"))
	th.set_font("bold_font", "RichTextLabel", font_b)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = th
	ui.add_child(root)

	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	root.add_child(overlay)

	w_order = HBoxContainer.new()
	w_order.position = Vector2(16, 12)
	w_order.add_theme_constant_override("separation", 6)
	root.add_child(w_order)

	w_party = VBoxContainer.new()
	w_party.custom_minimum_size = Vector2(240, 0)
	w_party.add_theme_constant_override("separation", 5)
	root.add_child(w_party)

	w_menu = PanelContainer.new()
	w_menu.custom_minimum_size = Vector2(230, 0)
	w_menu_box = VBoxContainer.new()
	w_menu_box.add_theme_constant_override("separation", 4)
	w_menu.add_child(w_menu_box)
	root.add_child(w_menu)

	w_preview = Label.new()
	w_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w_preview.custom_minimum_size = Vector2(214, 0)
	w_preview.add_theme_font_size_override("font_size", 14)
	w_preview.add_theme_color_override("font_color", Color("cfe0d8"))
	w_menu_box.add_child(w_preview)

	var info_panel := PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(360, 130)
	w_info = RichTextLabel.new()
	w_info.bbcode_enabled = true
	w_info.fit_content = true
	w_info.add_theme_font_size_override("normal_font_size", 14)
	w_info.add_theme_font_size_override("bold_font_size", 16)
	info_panel.add_child(w_info)
	root.add_child(info_panel)

	var bar := HBoxContainer.new()
	w_bar = bar
	bar.add_theme_constant_override("separation", 6)
	root.add_child(bar)
	for b in [["도움말", _help], ["전투 기록", _show_log], ["◀ 시점", func(): cam_yaw -= 30; _place_camera()], ["시점 ▶", func(): cam_yaw += 30; _place_camera()], ["턴 종료", end_turn]]:
		var bt := Button.new()
		bt.text = b[0]
		bt.custom_minimum_size = Vector2(64, 44)
		bt.pressed.connect(b[1])
		bar.add_child(bt)

	w_confirm = Button.new()
	w_confirm.text = "결정"
	w_confirm.custom_minimum_size = Vector2(160, 52)
	w_confirm.visible = false
	w_confirm.pressed.connect(func(): if hover != null: pending_tap = null; click_tile(hover))
	root.add_child(w_confirm)

	w_toast = Label.new()
	w_toast.custom_minimum_size = Vector2(600, 0)
	w_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_toast.add_theme_color_override("font_color", Color("f4e6b0"))
	w_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	w_toast.add_theme_constant_override("outline_size", 6)
	w_toast.add_theme_font_size_override("font_size", 18)
	root.add_child(w_toast)

	w_world_bar = HBoxContainer.new()
	w_world_bar.add_theme_constant_override("separation", 6)
	root.add_child(w_world_bar)
	for b in [["◀ 시점", func(): w_yaw -= 45.0], ["시점 ▶", func(): w_yaw += 45.0], ["목적지로", _auto_go], ["파티", _party_info], ["도움말", _help]]:
		var bt := Button.new()
		bt.text = b[0]
		bt.custom_minimum_size = Vector2(64, 44)
		bt.pressed.connect(b[1])
		w_world_bar.add_child(bt)

	w_dialog = PanelContainer.new()
	w_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	w_dialog.add_theme_stylebox_override("panel", _style(Color(0.02, 0.07, 0.08, 0.72), Color(0, 0, 0, 0), 0))
	root.add_child(w_dialog)

func _place_menu() -> void:
	if sel == null: return
	# 모바일 엄지 위치: 오른쪽 아래 고정
	var vs := get_viewport().get_visible_rect().size
	w_menu.size = w_menu.get_combined_minimum_size()
	w_menu.position = Vector2(vs.x - w_menu.size.x - 12, vs.y - w_menu.size.y - 168)

func refresh_ui() -> void:
	# 턴 순서
	for c in w_order.get_children(): c.queue_free()
	var lb := Label.new()
	lb.text = "TURN %d" % turn
	lb.add_theme_font_override("font", font_b)
	lb.add_theme_color_override("font_outline_color", Color.BLACK)
	lb.add_theme_constant_override("outline_size", 5)
	w_order.add_child(lb)
	for u in heroes + foes:
		if u.hp <= 0: continue
		var pc := PanelContainer.new()
		var st := _style(Color("3a1a1a") if not u.hero else Color("1b3336"), Color("fff2b8") if u == sel and not busy else (Color("c0504a") if not u.hero else Color("d9c58a")), 3 if u == sel else 2)
		st.set_content_margin_all(2)
		pc.add_theme_stylebox_override("panel", st)
		var tr := TextureRect.new()
		tr.texture = u.portrait
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(52, 52) if u == sel else Vector2(40, 40)
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.flip_h = not u.hero
		pc.add_child(tr)
		if u.acted or u.stun > 0: pc.modulate.a = 0.4
		w_order.add_child(pc)
	# 파티
	for c in w_party.get_children(): c.queue_free()
	for h in heroes:
		var pc := PanelContainer.new()
		if h == sel: pc.add_theme_stylebox_override("panel", _style(Color(0.1, 0.2, 0.18, 0.95), Color("f4dc7a"), 2))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		var nm := Label.new()
		nm.text = h.name + ("   " + "◆".repeat(h.mom) + "◇".repeat(h.max_mom - h.mom) if h.max_mom > 0 else "") + ("  (행동 완료)" if h.acted else "") + ("  전투 불능" if h.hp <= 0 else "")
		nm.add_theme_font_override("font", font_b)
		v.add_child(nm)
		v.add_child(_bar("체력", h.hp, h.mhp, Color("6fcf8a")))
		v.add_child(_bar("내력", h.qi, h.mqi, Color("5aa0e0")))
		pc.add_child(v)
		if h.hp <= 0 or h.acted: pc.modulate.a = 0.55
		pc.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and not busy and h.hp > 0: sel = h; mode = ""; refresh_ui())
		w_party.add_child(pc)
	# 기술 메뉴
	for c in w_menu_box.get_children():
		if c != w_preview: c.queue_free()
	w_menu.visible = sel != null and not busy and not sel.acted
	if w_menu.visible:
		var hd := Label.new()
		hd.text = "%s · 이동 %s · 내력 %d" % [sel.name, "완료" if sel.moved else str(sel.mv) + "칸", sel.qi]
		hd.add_theme_font_size_override("font_size", 14)
		hd.add_theme_color_override("font_color", Color("c8dcd3"))
		w_menu_box.add_child(hd)
		w_menu_box.move_child(hd, 0)
		var i := 1
		for k in sel.skills:
			var s: Dictionary = GameData.SKILLS[k]
			var bt := Button.new()
			bt.text = "%d. %s    %s" % [i, s.n, ("내력 %d" % s.c) if s.c > 0 else ("내력 +%d" % s.gain if s.has("gain") else "")]
			bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
			bt.custom_minimum_size = Vector2(0, 44)
			bt.disabled = sel.qi < s.c or (s.get("mom", false) and sel.mom == 0) or targets(sel, k).is_empty()
			bt.toggle_mode = true
			bt.button_pressed = mode == k
			bt.pressed.connect(_choose_skill.bind(k))
			bt.mouse_entered.connect(func(): _preview_text(k))
			w_menu_box.add_child(bt)
			w_menu_box.move_child(bt, i)
			i += 1
		var row := HBoxContainer.new()
		if sel.prev != null:
			var ub := Button.new(); ub.text = "이동 취소"; ub.custom_minimum_size = Vector2(0, 40); ub.pressed.connect(undo_move); row.add_child(ub)
		var eb := Button.new(); eb.text = "턴 종료"; eb.custom_minimum_size = Vector2(0, 40); eb.pressed.connect(end_turn); row.add_child(eb)
		w_menu_box.add_child(row)
		w_menu_box.move_child(row, i)
		w_menu.reset_size()
	refresh_info()

func _bar(label: String, v: int, m: int, c: Color) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new(); l.text = label; l.custom_minimum_size = Vector2(40, 0)
	l.add_theme_font_size_override("font_size", 13); l.add_theme_color_override("font_color", Color("9dbbb2"))
	var pb := ProgressBar.new()
	pb.max_value = m; pb.value = v; pb.show_percentage = false
	pb.custom_minimum_size = Vector2(110, 10)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fs := StyleBoxFlat.new(); fs.bg_color = c
	var bs := StyleBoxFlat.new(); bs.bg_color = Color("24383a")
	pb.add_theme_stylebox_override("fill", fs); pb.add_theme_stylebox_override("background", bs)
	var n := Label.new(); n.text = "%d / %d" % [v, m]; n.add_theme_font_size_override("font_size", 13)
	h.add_child(l); h.add_child(pb); h.add_child(n)
	return h

func _preview_text(k: String) -> void:
	var s: Dictionary = GameData.SKILLS[k]
	var t: String = s.n + " — " + s.d
	if mode != "" and hover != null and sel and targets(sel, mode).has(hover):
		var o := unit_at(hover)
		var e = estimate(sel, mode, o)
		if o: t = "%s · %s" % [o.name, ("예상 %d 피해" % e) if e != null else GameData.SKILLS[mode].n]
		t += "\n" + ("한 번 더 눌러 결정" if pending_tap != null else "클릭 또는 SPACE로 결정")
	elif mode != "":
		t = GameData.SKILLS[mode].n + " — 노란 칸의 대상을 고르세요"
	w_preview.text = t

func refresh_info() -> void:
	var valid: bool = mode != "" and hover != null and sel != null and targets(sel, mode).has(hover)
	w_confirm.visible = valid
	_preview_text(mode if mode != "" else (sel.skills[0] if sel else "slash"))
	var o: Unit = unit_at(hover) if hover != null else null
	var t := ""
	if o and not o.hero:
		t = "[b]%s[/b]  Lv.%d   체력 %d / %d\n%s\n[color=#8aa9a0]%s이동 %d%s%s[/color]" % [o.name, o.lv, o.hp, o.mhp, _intent(o), "원거리 · " if o.ranged else "", o.mv, (" · 출혈 %d" % o.bleed) if o.bleed > 0 else "", " · 원수" if o.boss else ""]
	elif o:
		t = "[b]%s[/b]   체력 %d / %d\n[color=#8aa9a0]%s[/color]\n%s이동 %d칸" % [o.name, o.hp, o.mhp, o.title, "[color=#8fd8ff]방어 자세[/color] · " if o.guard else "", o.mv]
	else:
		t = "[b]다음 적의 검[/b]  [color=#8aa9a0]붉은 칸 = 공격 예고[/color]"
		for e in foes:
			if e.hp > 0: t += "\n%s  —  %s" % [e.name, _intent(e)]
	w_info.text = t

func _intent(e: Unit) -> String:
	if e.stun > 0: return "[color=#ffd76a]기절 — 행동 불가[/color]"
	if e.plan.is_empty() or e.plan.tiles.is_empty(): return "[color=#8aa9a0]접근 중[/color]"
	return "[color=#ff8a78]%s %d[/color] → %s%s" % ["강공" if e.plan.heavy else "공격", e.plan.dmg, e.plan.tg.name, (" · 범위 %d칸" % e.plan.tiles.size()) if e.plan.tiles.size() > 1 else ""]

func _draw_overlay() -> void:
	if in_world:
		_draw_world_overlay(); return
	if foes.is_empty(): return
	# 위험 칸 피해 수치
	var danger := {}
	for e in foes:
		if e.hp > 0 and not e.plan.is_empty():
			for t in e.plan.tiles: danger[t] = danger.get(t, 0) + e.plan.dmg
	for p in danger:
		if unit_at(p) == null and not cam.is_position_behind(tile_world(p)):
			var sp := cam.unproject_position(tile_world(p))
			overlay.draw_string_outline(font_b, sp + Vector2(-20, 6), str(danger[p]), HORIZONTAL_ALIGNMENT_CENTER, 40, 16, 5, Color.BLACK)
			overlay.draw_string(font_b, sp + Vector2(-20, 6), str(danger[p]), HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color("ffe0d8"))
	for u in heroes + foes:
		if u.hp <= 0 or not u.node.visible: continue
		var top := cam.unproject_position(u.node.position + Vector3(0, 1.62 if not u.big else 2.0, 0))
		var w := 46.0
		overlay.draw_rect(Rect2(top + Vector2(-w / 2 - 1, -1), Vector2(w + 2, 7)), Color("0d2224"))
		overlay.draw_rect(Rect2(top + Vector2(-w / 2, 0), Vector2(w * u.hp / u.mhp, 5)), Color("6fcf8a") if u.hero else Color("e2574a"))
		if u.mom > 0:
			for i in u.mom: overlay.draw_rect(Rect2(top + Vector2(-w / 2 + i * 8, -8), Vector2(6, 4)), Color("ffb85a"))
		if u.guard: overlay.draw_string(font_b, top + Vector2(w / 2 + 4, 6), "盾", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("8fd8ff"))
		if u.bleed > 0: overlay.draw_string(font_b, top + Vector2(-w / 2 - 30, 6), "血%d" % u.bleed, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ff5a5a"))
		if u.hero:
			overlay.draw_string_outline(font, top + Vector2(-50, -6), u.name, HORIZONTAL_ALIGNMENT_CENTER, 100, 14, 4, Color.BLACK)
			overlay.draw_string(font, top + Vector2(-50, -6), u.name, HORIZONTAL_ALIGNMENT_CENTER, 100, 14, Color("f4efe0"))
			if u == sel and not busy:
				var ay := top.y - 34 + sin(anim_t * 6) * 3
				overlay.draw_colored_polygon(PackedVector2Array([Vector2(top.x - 8, ay), Vector2(top.x + 8, ay), Vector2(top.x, ay + 10)]), Color("f4dc7a"))
		else:
			# 이름표
			var base := cam.unproject_position(u.node.position + Vector3(0, 0.5, 0)) + Vector2(26, -8)
			var pr := Rect2(base, Vector2(150, 40))
			overlay.draw_rect(pr, Color(0.04, 0.09, 0.1, 0.88))
			overlay.draw_rect(Rect2(base, Vector2(150, 2)), Color("c0504a") if u.boss else Color("6d9a90"))
			overlay.draw_rect(Rect2(base + Vector2(5, 6), Vector2(22, 26)), Color("7a1a1a") if u.boss else Color("2c4a6a"))
			overlay.draw_rect(Rect2(base + Vector2(5, 6), Vector2(22, 26)), Color("cfe0f0"), false, 1.0)
			overlay.draw_string(font_b, base + Vector2(5, 25), str(u.lv), HORIZONTAL_ALIGNMENT_CENTER, 22, 15, Color.WHITE)
			overlay.draw_string(font_b, base + Vector2(33, 17), u.name, HORIZONTAL_ALIGNMENT_LEFT, 115, 14, Color("ff9a8a") if u.boss else Color("f4efe0"))
			var it := "접근 중"; var ic := Color("8aa9a0")
			if u.stun > 0: it = "기절"; ic = Color("ffd76a")
			elif not u.plan.is_empty() and not u.plan.tiles.is_empty():
				it = "%s %d → %s" % ["강공" if u.plan.heavy else "공격", u.plan.dmg, u.plan.tg.name]
				ic = (Color("ff3a2a") if int(anim_t * 4) % 2 == 0 else Color("ffd0c8")) if u.plan.heavy else Color("ffb070")
			overlay.draw_string(font, base + Vector2(33, 33), it, HORIZONTAL_ALIGNMENT_LEFT, 115, 12, ic)
	for pp in popups:
		if cam.is_position_behind(pp.pos): continue
		var sp := cam.unproject_position(pp.pos)
		var c: Color = pp.color; c.a = clampf(pp.life * 1.5, 0, 1)
		var sz := 26 if pp.text.is_valid_int() else 16
		overlay.draw_string_outline(font_b, sp - Vector2(60, 0), pp.text, HORIZONTAL_ALIGNMENT_CENTER, 120, sz, 6, Color(0, 0, 0, c.a))
		overlay.draw_string(font_b, sp - Vector2(60, 0), pp.text, HORIZONTAL_ALIGNMENT_CENTER, 120, sz, c)

# ================= 대화창 (초상화 일러스트 자리) =================
func show_dialog(lines: Array, choices: Array, bg := "") -> void:
	busy = true
	w_menu.visible = false
	for c in w_dialog.get_children(): c.queue_free()
	w_dialog.visible = true
	var idx := [0]
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	w_dialog.add_child(root)
	# 장 일러스트(CG) 배경
	var bgp := "res://assets/cg/%s.jpg" % bg
	if bg != "" and ResourceLoader.exists(bgp):
		var bgr := TextureRect.new()
		bgr.texture = load(bgp)
		bgr.set_anchors_preset(Control.PRESET_FULL_RECT)
		bgr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bgr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bgr.modulate = Color(0.85, 0.85, 0.85)
		root.add_child(bgr)
	var por := TextureRect.new()
	por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	por.anchor_top = 0.12; por.anchor_bottom = 1.0; por.anchor_left = 0.0; por.anchor_right = 0.0
	por.offset_left = 10; por.offset_right = 470; por.offset_bottom = -30
	root.add_child(por)
	var panel := PanelContainer.new()
	var ps := _style(Color(0.08, 0.06, 0.07, 0.9), Color("8a6a48"), 2)
	ps.set_content_margin_all(18); ps.content_margin_left = 30
	panel.add_theme_stylebox_override("panel", ps)
	panel.anchor_left = 0.0; panel.anchor_right = 1.0; panel.anchor_top = 1.0; panel.anchor_bottom = 1.0
	panel.offset_left = 20; panel.offset_right = -20; panel.offset_top = -280; panel.offset_bottom = -104
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var tag := PanelContainer.new()
	var ts := _style(Color("2a1c18"), Color("c9a36a"), 2); ts.set_content_margin_all(5); ts.content_margin_left = 18; ts.content_margin_right = 18
	tag.add_theme_stylebox_override("panel", ts)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var nm := Label.new()
	nm.add_theme_font_override("font", font_b)
	nm.add_theme_font_size_override("font_size", 20)
	nm.add_theme_color_override("font_color", Color("f4e6b0"))
	tag.add_child(nm)
	v.add_child(tag)
	por.move_to_front()
	var tx := Label.new()
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_theme_font_size_override("font_size", 21)
	tx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tx)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)
	var sl := [null]
	sl[0] = func():
		var ln: Array = lines[idx[0]]
		panel.offset_top = -280
		var who: String = GameData.SPEAKER.get(ln[0], "")
		nm.text = who; tag.visible = who != ""
		tx.text = ln[2]
		tx.visible_ratio = 0.0
		var tw := create_tween()
		tw.tween_property(tx, "visible_ratio", 1.0, 0.02 * ln[2].length())
		var pt := _portrait_for(ln[0], ln[1])
		por.texture = pt
		por.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pt is AtlasTexture else CanvasItem.TEXTURE_FILTER_LINEAR
		var has_por := pt != null
		panel.offset_left = 20
		tx.custom_minimum_size.x = 0
		ps.content_margin_left = 480 if has_por else 30
		if has_por and pt is not AtlasTexture:
			por.modulate = Color(1, 1, 1, 0); create_tween().tween_property(por, "modulate:a", 1.0, 0.15)
		for c in btns.get_children(): c.queue_free()
		if idx[0] < lines.size() - 1:
			var nb := Button.new(); nb.text = "다음 ▶"; nb.custom_minimum_size = Vector2(140, 46)
			nb.pressed.connect(func(): sfx("click"); idx[0] += 1; sl[0].call())
			btns.add_child(nb)
		else:
			for ch in choices:
				var b := Button.new(); b.text = ch[0]; b.custom_minimum_size = Vector2(140, 46)
				b.pressed.connect(func(): w_dialog.visible = false; busy = false; ch[1].call())
				btns.add_child(b)
	sl[0].call()

const EXPR := {"": "neutral", "determined": "neutral", "smile": "smile", "laugh": "smile", "smirk": "smile",
	"angry": "angry", "shock": "angry", "sad": "sad", "hurt": "sad", "worried": "sad"}

func _portrait_for(who: String, expr: String) -> Texture2D:
	if who == "narr": return null
	var e: String = EXPR.get(expr, "neutral")
	for path in ["res://assets/portraits/%s_%s.png" % [who, e], "res://assets/portraits/%s_neutral.png" % who]:
		if ResourceLoader.exists(path): return load(path)
	var cp := "res://assets/px/%s.png" % who
	if not ResourceLoader.exists(cp): return null
	var at := AtlasTexture.new()
	at.atlas = load(cp)
	var meta := _px_meta(who)
	at.region = Rect2(0, 0, meta.w, meta.h)
	return at

func _help() -> void:
	if busy: return
	show_dialog([["narr", "", "· 제자를 눌러 푸른 칸으로 이동 → 옆 메뉴에서 기술 → 노란 칸의 대상.\n· 붉은 칸 = 적의 다음 공격. 피하거나, 막거나(호신강기·운기조식은 반격), 먼저 끊어라(점혈수·기세 2↑ 파천일검).\n· 적이 설 자리를 막거나 밀쳐내면 공격이 무산된다.\n· 시점 버튼으로 카메라 회전 · 휠/핀치 확대 · 단축키 1~4, SPACE, E"]], [["닫기", func(): refresh_ui()]])

func _show_log() -> void:
	if busy: return
	var tail := logs.slice(maxi(0, logs.size() - 14))
	show_dialog([["narr", "", "\n".join(tail) if tail.size() > 0 else "아직 기록이 없다."]], [["닫기", func(): refresh_ui()]])

# ================= 대륙 (반 오픈월드) =================
var wroot: Node3D
var wcam: Camera3D
var wdata: Dictionary = {}
var w_hm: Array = []
var w_size := 200.0
var w_res := 161
var w_yaw := 45.0
var w_zoom := 1.0
var w_pos := Vector3.ZERO
var w_target = null
var w_trail: Array = []
var w_sprites: Array = []
var w_markers: Dictionary = {}
var w_hold := false
var w_cool := 0.0

func _build_overworld() -> void:
	wroot = Node3D.new()
	wroot.visible = false
	add_child(wroot)
	var wg: Node = (load("res://assets/world/world.glb") as PackedScene).instantiate()
	wroot.add_child(wg)
	_fix_world_mats(wg)
	var f := FileAccess.open("res://assets/world/world.json", FileAccess.READ)
	wdata = JSON.parse_string(f.get_as_text())
	w_hm = wdata.heights; w_size = wdata.size; w_res = int(wdata.res)
	wcam = Camera3D.new()
	wcam.fov = 40.0; wcam.far = 400.0
	wroot.add_child(wcam)
	for k in wdata.sites:
		var sd: Dictionary = wdata.sites[k]
		var m := Node3D.new()
		m.position = Vector3(sd.x, sd.y, sd.z)
		var pil := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.6; cm.bottom_radius = 1.2; cm.height = 40.0; cm.radial_segments = 12
		pil.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(1.0, 0.8, 0.35, 0.35)
		pil.material_override = mat
		pil.position.y = 20.0
		m.add_child(pil)
		var lb := Label3D.new()
		lb.text = GameData.SITES[k].name
		lb.font = font_b; lb.font_size = 64; lb.outline_size = 16
		lb.pixel_size = 0.012
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.modulate = Color("f4efe0"); lb.outline_modulate = Color(0.05, 0.08, 0.1)
		lb.position.y = 7.5
		m.add_child(lb)
		wroot.add_child(m)
		w_markers[k] = {"node": m, "pillar": pil, "label": lb}

func _fix_world_mats(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.name.begins_with("terrain"):
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.roughness = 1.0
			mi.material_override = m
		elif mi.name.begins_with("water"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.16, 0.42, 0.52, 0.78)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.3; m.roughness = 0.08
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.name.begins_with("clouds"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _fix_world_mats(c)

func w_height(x: float, z: float) -> float:
	var step := w_size / (w_res - 1)
	var fi := clampf((x + w_size / 2) / step, 0, w_res - 1.001)
	var fj := clampf((z + w_size / 2) / step, 0, w_res - 1.001)
	var i := int(fi); var j := int(fj)
	var tx := fi - i; var tz := fj - j
	var a: float = lerpf(w_hm[j][i], w_hm[j][i + 1], tx)
	var b: float = lerpf(w_hm[j + 1][i], w_hm[j + 1][i + 1], tx)
	return maxf(lerpf(a, b, tz), -0.3)

func _world_reset() -> void:
	var sd: Dictionary = wdata.sites.cheongun
	w_pos = Vector3(sd.x - 4, 0, sd.z + 14)
	w_pos.y = w_height(w_pos.x, w_pos.z)
	w_trail.clear()

func _world_party_sprites() -> void:
	if wroot == null: return
	for s in w_sprites: s.queue_free()
	w_sprites.clear()
	for u in party:
		var s := _sprite(u.id)
		s.pixel_size = 0.05
		wroot.add_child(s)
		w_sprites.append(s)

func _go_world() -> void:
	bgm("world")
	in_world = true; busy = false
	broot.visible = false; wroot.visible = true
	for u in party: u.node.visible = false
	for e in foes: e.node.visible = false
	wcam.current = true
	_set_mood(false)
	var e := env.environment
	e.ambient_light_energy = 0.3; e.ambient_light_color = Color("a8b8d0")
	sun.light_energy = 1.0; sun.rotation_degrees = Vector3(-48, -35, 0)
	e.fog_density = 0.0025; e.fog_light_color = Color("b8cfe0")
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 0.9
	w_target = null; w_cool = 1.0
	if stage >= GameData.STAGES.size(): return
	var st: Dictionary = GameData.STAGES[stage]
	for k in w_markers:
		var mk: Dictionary = w_markers[k]
		var idx := -1
		for i in GameData.STAGES.size():
			if GameData.STAGES[i].site == k: idx = i
		var cur := idx == stage
		mk.pillar.visible = cur
		mk.label.modulate = Color("ffe08a") if cur else (Color("9aa8a0") if idx < stage else Color("f4efe0"))
	toast("%s — 목표: %s" % [st.sub, st.goal])

func _world_pick(sp: Vector2):
	var o := wcam.project_ray_origin(sp)
	var d := wcam.project_ray_normal(sp)
	var t := 0.0
	while t < 300.0:
		var p := o + d * t
		if absf(p.x) > w_size / 2 or absf(p.z) > w_size / 2: break
		if p.y <= w_height(p.x, p.z):
			return p
		t += 0.5
	return null

func _world_input(ev: InputEvent) -> void:
	if w_dialog.visible: return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			w_hold = ev.pressed
			if ev.pressed:
				var p = _world_pick(ev.position)
				if p != null: w_target = p
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP: w_zoom = clampf(w_zoom - 0.1, 0.5, 2.0)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: w_zoom = clampf(w_zoom + 0.1, 0.5, 2.0)
	elif ev is InputEventMouseMotion and w_hold:
		var p = _world_pick(ev.position)
		if p != null: w_target = p
	elif ev is InputEventMagnifyGesture:
		w_zoom = clampf(w_zoom / ev.factor, 0.5, 2.0)
	elif ev is InputEventKey and ev.pressed:
		if ev.keycode == KEY_Q: w_yaw -= 45.0
		elif ev.keycode == KEY_E: w_yaw += 45.0

func _world_process(dt: float) -> void:
	var yaw := deg_to_rad(w_yaw)
	# 키보드 이동 (카메라 기준)
	var kv := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A): kv.x -= 1
	if Input.is_physical_key_pressed(KEY_D): kv.x += 1
	if Input.is_physical_key_pressed(KEY_W): kv.y -= 1
	if Input.is_physical_key_pressed(KEY_S): kv.y += 1
	var mv := Vector3.ZERO
	if kv.length() > 0.1 and not w_dialog.visible:
		kv = kv.normalized()
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw)); var rgt := Vector3(cos(yaw), 0, -sin(yaw))
		mv = (rgt * kv.x - fwd * kv.y)
		w_target = null
	elif w_target != null and not w_dialog.visible:
		var d: Vector3 = w_target - w_pos; d.y = 0
		if d.length() < 0.3: w_target = null
		else: mv = d.normalized()
	var moving := mv.length() > 0.01
	if moving:
		var np := w_pos + mv * 9.0 * dt
		np.x = clampf(np.x, -95, 95); np.z = clampf(np.z, -95, 95)
		var nh := w_height(np.x, np.z)
		if false:
			w_target = null; moving = false   # 너무 가파른 절벽/설봉
		else:
			np.y = nh; w_pos = np
			if w_trail.is_empty() or w_trail[0].distance_to(w_pos) > 0.25: w_trail.push_front(w_pos)
			if w_trail.size() > 80: w_trail.pop_back()
	# 동료 따라오기
	for i in w_sprites.size():
		var s: Sprite3D = w_sprites[i]
		var idx := i * 5
		var p: Vector3 = w_pos if i == 0 or w_trail.size() <= idx else w_trail[idx]
		if i > 0 and w_trail.size() <= idx: p = w_pos + Vector3(0.6 * i, 0, 0.6 * i)
		if s.position.distance_to(p) > 0.02:
			var dx := (wcam.global_transform.basis.inverse() * (p - s.position)).x
			if absf(dx) > 0.01: face(s, dx < 0)
		s.position = p
		set_anim(s, "walk" if moving else "idle")
		_anim_step(s)
	# 카메라
	var pitch := deg_to_rad(32.0)
	var dist := 20.0 * w_zoom
	var center := w_pos + Vector3(0, 1.0, 0)
	var want := center + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	wcam.position = wcam.position.lerp(want, minf(1.0, dt * 6.0)) if wcam.position != Vector3.ZERO else want
	wcam.look_at(center, Vector3.UP)
	# 목적지 도착
	w_cool = maxf(0.0, w_cool - dt)
	if w_cool == 0.0 and not w_dialog.visible and stage < GameData.STAGES.size():
		var st: Dictionary = GameData.STAGES[stage]
		var sd: Dictionary = wdata.sites[st.site]
		if Vector2(w_pos.x - sd.x, w_pos.z - sd.z).length() < float(sd.r) * 0.6:
			w_target = null
			_stage_intro()
		else:
			for k in wdata.sites:
				var o: Dictionary = wdata.sites[k]
				if k != st.site and Vector2(w_pos.x - o.x, w_pos.z - o.z).length() < float(o.r) * 0.5:
					var idx := -1
					for i in GameData.STAGES.size():
						if GameData.STAGES[i].site == k: idx = i
					toast(GameData.SITES[k].name + " — " + (GameData.SITES[k].done if idx < stage else "아직 갈 때가 아니다. 금빛 기둥을 따라가라."))
					w_cool = 4.0

func _draw_world_overlay() -> void:
	var vs := get_viewport().get_visible_rect().size
	# 목표
	if stage < GameData.STAGES.size():
		var st: Dictionary = GameData.STAGES[stage]
		var txt := "%s · %s" % [st.sub, st.title]
		overlay.draw_rect(Rect2(12, 12, 360, 58), Color(0.04, 0.09, 0.1, 0.85))
		overlay.draw_rect(Rect2(12, 12, 360, 2), Color("d9c58a"))
		overlay.draw_string(font_b, Vector2(22, 36), txt, HORIZONTAL_ALIGNMENT_LEFT, 340, 17, Color("f4e6b0"))
		overlay.draw_string(font, Vector2(22, 58), "목표: " + st.goal, HORIZONTAL_ALIGNMENT_LEFT, 340, 14, Color("cfe0d8"))
	# 미니맵
	var ms := 170.0
	var mo := Vector2(vs.x - ms - 14, 14)
	overlay.draw_rect(Rect2(mo - Vector2(3, 3), Vector2(ms + 6, ms + 6)), Color(0.04, 0.09, 0.1, 0.85))
	overlay.draw_rect(Rect2(mo, Vector2(ms, ms)), Color("3a5a44"))
	var n := 24
	var cell := ms / n
	for j in n:
		for i in n:
			var x := -w_size / 2 + (i + 0.5) * w_size / n
			var z := -w_size / 2 + (j + 0.5) * w_size / n
			var h := w_height(x, z)
			var c := Color("2f6a86") if h < 0.0 else (Color("cdbf94") if h < 0.8 else (Color("5f8a48") if h < 10 else (Color("7a7668") if h < 22 else Color("e8eef0"))))
			overlay.draw_rect(Rect2(mo + Vector2(i, j) * cell, Vector2(cell + 0.5, cell + 0.5)), c)
	for k in wdata.sites:
		var o: Dictionary = wdata.sites[k]
		var mp := mo + Vector2((o.x + w_size / 2) / w_size, (o.z + w_size / 2) / w_size) * ms
		var cur: bool = stage < GameData.STAGES.size() and GameData.STAGES[stage].site == k
		overlay.draw_circle(mp, 5.0 if cur else 3.5, Color("ffd04a") if cur else Color("e8e0c8"))
	var pp := mo + Vector2((w_pos.x + w_size / 2) / w_size, (w_pos.z + w_size / 2) / w_size) * ms
	overlay.draw_circle(pp, 4.0, Color("ff5a4a"))
	overlay.draw_arc(pp, 6.0 + sin(anim_t * 5) * 1.5, 0, TAU, 16, Color.WHITE, 1.0)

func _auto_go() -> void:
	if stage >= GameData.STAGES.size(): return
	var sd: Dictionary = wdata.sites[GameData.STAGES[stage].site]
	w_target = Vector3(sd.x, sd.y, sd.z)

func _party_info() -> void:
	var t := ""
	for u in party:
		t += "%s — %s   체력 %d/%d · 내력 %d/%d\n" % [u.name, u.title, u.hp, u.mhp, u.qi, u.mqi]
	show_dialog([["narr", "", t]], [["닫기", func(): busy = false]])

# ================= 궁극기 컷인 · 픽셀 VFX =================
const ULT := {"fin": "jin", "rain": "ye", "roar": "baek", "snipe": "yeon", "mercy": "hye"}
const SKILL_FX := {"slash": "slash", "dash": "ice", "fin": "slash", "dagger": "hit", "acu": "hit", "pill": "heal",
	"rain": "petal", "palm": "hit", "roar": "gold", "arrow": "hit", "snipe": "fire", "volley": "fire",
	"hawk": "gold", "staff": "hit", "mantra": "gold", "mercy": "heal", "bell": "gold", "breath": "ice", "iron": "gold"}
var cut_layer: CanvasLayer

func cutin(id: String, title: String, color := Color("d23a2a")) -> void:
	sfx("ult")
	if cut_layer == null:
		cut_layer = CanvasLayer.new(); cut_layer.layer = 5; add_child(cut_layer)
	var vs := get_viewport().get_visible_rect().size
	var root := Control.new(); root.size = vs; root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cut_layer.add_child(root)
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.0); dim.size = vs
	root.add_child(dim)
	var bh := vs.y * 0.38
	var band := Control.new(); band.position = Vector2(vs.x, vs.y / 2 - bh / 2); band.size = Vector2(vs.x, bh); band.clip_contents = true
	root.add_child(band)
	var bgc := ColorRect.new(); bgc.color = color.darkened(0.55); bgc.size = band.size
	band.add_child(bgc)
	var cp := "res://assets/cutins/%s.jpg" % id
	if ResourceLoader.exists(cp):
		var tr := TextureRect.new(); tr.texture = load(cp); tr.size = band.size
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		band.add_child(tr)
	else:
		var pt := _portrait_for(id, "angry")
		if pt:
			var tr2 := TextureRect.new(); tr2.texture = pt
			tr2.position = Vector2(vs.x * 0.45, -bh * 0.1); tr2.size = Vector2(bh * 1.3, bh * 1.3)
			tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
			band.add_child(tr2)
	for yy in [0.0, bh - 4]:
		var ln := ColorRect.new(); ln.color = Color("e8c070"); ln.position = Vector2(0, yy); ln.size = Vector2(vs.x, 4)
		band.add_child(ln)
	var lb := Label.new(); lb.text = title
	lb.add_theme_font_override("font", font_b); lb.add_theme_font_size_override("font_size", 72)
	lb.add_theme_color_override("font_color", Color("fff4e0"))
	lb.add_theme_color_override("font_outline_color", color.darkened(0.3)); lb.add_theme_constant_override("outline_size", 18)
	lb.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); lb.add_theme_constant_override("shadow_offset_x", 5); lb.add_theme_constant_override("shadow_offset_y", 5)
	lb.position = Vector2(60, vs.y / 2 + bh / 2 - 110); lb.modulate.a = 0.0
	root.add_child(lb)
	var tw := create_tween()
	tw.tween_property(dim, "color:a", 0.55, 0.1)
	tw.parallel().tween_property(band, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(lb, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(lb, "position:x", 90.0, 0.7)
	tw.tween_property(band, "position:x", -vs.x, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(lb, "modulate:a", 0.0, 0.12)
	tw.parallel().tween_property(dim, "color:a", 0.0, 0.16)
	shake = 0.15
	await tw.finished
	root.queue_free()

func spawn_fx(name: String, pos: Vector3, size := 1.8) -> void:
	sfx("heal" if name == "heal" else ("hit" if name in ["hit", "blood"] else "slash"))
	var tp := "res://assets/vfx/%s.png" % name
	if not ResourceLoader.exists(tp): return
	var meta: Dictionary = JSON.parse_string(FileAccess.open("res://assets/vfx/%s.json" % name, FileAccess.READ).get_as_text())
	var sp := Sprite3D.new()
	sp.texture = load(tp)
	sp.hframes = int(meta.frames)
	sp.pixel_size = size * 1.8 / float(meta.w)
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false; sp.no_depth_test = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.modulate = Color(1.3, 1.3, 1.3)
	sp.position = pos + Vector3(0, 0.8, 0)
	(broot if broot.visible else self).add_child(sp)
	# 24fps, 프레임당 2틱 → 띠띠띠띠
	for i in sp.hframes:
		sp.frame = i
		await get_tree().create_timer(2.0 / 24.0).timeout
	sp.queue_free()
