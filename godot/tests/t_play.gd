extends SceneTree
## 전 장 자동 플레이: 탐욕 AI로 전투를 실제 진행해 완주 가능성·밸런스 확인
var m
func _initialize() -> void:
	Engine.time_scale = 30.0
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	for st in GameData.STAGES.size():
		m.stage = st
		var d: Dictionary = GameData.STAGES[st]
		if d.has("join"): m._join(d.join)
		m.w_dialog.visible = false
		m._enter_battle()
		await process_frame
		var turns := 0
		while true:
			turns += 1
			if turns > 40: print("STAGE ", st, " TIMEOUT"); break
			for h in m.heroes:
				if h.hp <= 0 or m.busy: continue
				await act(h)
				if m.foes.all(func(e): return e.hp <= 0): break
			if m.foes.all(func(e): return e.hp <= 0) or m.heroes.all(func(h): return h.hp <= 0): break
			m.end_turn()
			while m.busy and not m.w_dialog.visible: await create_timer(0.1).timeout
			if m.heroes.all(func(h): return h.hp <= 0): break
		var alive = m.heroes.filter(func(h): return h.hp > 0).map(func(h): return "%s:%d/%d" % [h.name, h.hp, h.mhp])
		print("STAGE %d %s turns=%d %s" % [st, "WIN" if m.foes.all(func(e): return e.hp <= 0) else "LOSE", turns, alive])
		await create_timer(2.0).timeout
		for h in m.heroes:
			h.hp = mini(h.mhp, maxi(1, h.hp) + roundi(h.mhp * 0.4)); h.qi = mini(h.mqi, h.qi + 30)
		m._apply_up(["hp", "jin_qi", "move", "ye_atk", "baek", "mom", "hp"][st])
	quit()

func act(h) -> void:
	m.sel = h
	# 치유 우선
	for k in ["mercy", "pill"]:
		if k in h.skills and h.qi >= GameData.SKILLS[k].c:
			var hurt_ally = m.heroes.filter(func(a): return a.hp > 0 and a.hp < a.mhp * 0.5)
			if not hurt_ally.is_empty():
				var t = m.targets(h, k)
				for a in hurt_ally:
					if a.pos in t: await use(h, k, a.pos); return
	var best = null; var bv := -1.0
	for k in h.skills:
		var s = GameData.SKILLS[k]
		if h.qi < s.c or (s.get("mom", false) and h.mom == 0): continue
		for t in m.targets(h, k):
			var o = m.unit_at(t)
			var v := 0.0
			if s.k == "area":
				for e in m.foes: if e.hp > 0 and absi(e.pos.x - t.x) <= 1 and absi(e.pos.y - t.y) <= 1: v += s.get("dmg", 0)
			elif o and not o.hero: v = float(m.estimate(h, k, o) if m.estimate(h, k, o) != null else 15)
			if v > bv: bv = v; best = [k, t]
	if best == null or bv <= 0:
		# 이동: 가장 가까운 적 쪽으로
		var foes = m.foes.filter(func(e): return e.hp > 0)
		if foes.is_empty(): return
		var r = m.reach(h, h.mv)
		r.sort_custom(func(a, b): return mind(a, foes) < mind(b, foes))
		if not r.is_empty() and not h.moved:
			m.click_tile(r[0])
			while m.busy and not m.w_dialog.visible: await create_timer(0.05).timeout
			await act2(h)
		else:
			await use_self(h)
		return
	await use(h, best[0], best[1])

func act2(h) -> void:
	var best = null; var bv := -1.0
	for k in h.skills:
		var s = GameData.SKILLS[k]
		if h.qi < s.c or (s.get("mom", false) and h.mom == 0) or s.k == "ally": continue
		for t in m.targets(h, k):
			var o = m.unit_at(t)
			if o and not o.hero:
				var e = m.estimate(h, k, o); var v := float(e if e != null else 15)
				if v > bv: bv = v; best = [k, t]
	if best: await use(h, best[0], best[1])
	else: await use_self(h)

func use_self(h) -> void:
	for k in h.skills:
		if GameData.SKILLS[k].k == "self" and h.qi >= GameData.SKILLS[k].c and k != "roar":
			await use(h, k, h.pos); return
	h.acted = true

func mind(p, foes) -> int:
	var d := 99
	for e in foes: d = mini(d, absi(p.x - e.pos.x) + absi(p.y - e.pos.y))
	return d

func use(h, k, t) -> void:
	m.sel = h
	m.mode = k
	m.click_tile(t)
	while m.busy and not m.w_dialog.visible: await create_timer(0.05).timeout
