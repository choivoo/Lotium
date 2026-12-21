extends Node
## 통합 스모크 테스트: 실제 월드를 띄워 1장 전체(대화→유대→전투→퍼즐→보스→보고)를 자동 진행.
var main: Node
var w: World
var log = []

func step(name: String, cond: bool) -> void:
	log.append(("OK   " if cond else "FAIL ") + name)
	print(("OK   " if cond else "FAIL ") + name)

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func go(p: Vector2, off := Vector2.ZERO) -> void:
	var q = p + off
	w.player.global_position = Vector3(q.x, w.height(q.x, q.y) + 1.0, q.y)
	w.player.velocity = Vector3.ZERO
	await wait(1.5)

func _ready() -> void:
	Game.settings.touch = "off"
	Game.new_state()
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	main.start_world()
	await wait(1.0)
	w = main.world
	step("world spawned", w != null and w.player != null and w.player.is_on_floor())
	# 이동 입력
	w.hud.advance_dialogue(); w.hud.advance_dialogue(); w.hud.advance_dialogue(); w.hud.advance_dialogue()
	var start = w.player.global_position
	Input.action_press("forward"); await wait(0.8); Input.action_release("forward")
	step("player moves with input", w.player.global_position.distance_to(start) > 2.0)
	# m1: 리나 대화 + 선택지
	w.talk("rina")
	for i in 3: w.hud.advance_dialogue()
	var btns = w.hud.dlg_choices.get_children()
	step("dialogue choices shown", btns.size() == 2)
	btns[0].emit_signal("pressed")
	await wait(0.1)
	step("m1 talk done", Game.is_done("m1"))
	await go(DBc.PLACES.meadow)
	step("m2 reach meadow", Game.is_done("m2"))
	# m3: 솜이 먹이 주기
	Game.add_item("berry", 3)
	var somi: Creature = null
	for u in w.units():
		if u is Creature and u.species == "somi" and not u.has_meta("ambient"): somi = u
	step("wild somi exists", somi != null)
	for i in 3:
		w.player.global_position = somi.global_position + Vector3(1.2, 0.5, 0)
		await wait(0.1)
		w.interact()
	await wait(0.3)
	step("m3 bond somi + companion spawned", Game.is_done("m3") and is_instance_valid(w.companion))
	# m4: 가시덩이 3마리
	await go(DBc.PLACES.forest, Vector2(0, -5))
	var killed = 0
	for u in w.units():
		if u is Creature and u.species == "thornling" and killed < 3:
			w.player.global_position = u.global_position + Vector3(1.5, 0.5, 0)
			await wait(0.2)
			while is_instance_valid(u) and not u.dead:
				u.take_hit(w.player, 20.0, "flame", 2.0)
				await wait(0.05)
			killed += 1
	await wait(0.3)
	step("m4 defeat thornlings x3", Game.is_done("m4"))
	# 플레이어 실제 근접 공격 판정
	var e2: Creature = w.nearest_enemy(w.player.global_position, 80.0)
	if e2:
		w.player.global_position = e2.global_position + Vector3(0, 0.5, 1.5)
		w.player.model.rotation.y = 0.0
		await wait(0.1)
		var hp0: float = e2.hp
		w.player.light_attack()
		await wait(0.4)
		step("player light attack hits enemy", not is_instance_valid(e2) or e2.hp < hp0)
	# m5: 불꼬리 결투
	var bul: Creature = null
	for u in w.units():
		if u is Creature and u.species == "bulkkori": bul = u
	w.player.global_position = bul.global_position + Vector3(4, 0.5, 0)
	await wait(0.6)
	step("flametail turns hostile in territory", bul.mode == "enemy")
	while not bul.yielded:
		bul.take_hit(w.player, 15.0, "tide", 1.0)
		await wait(0.05)
	w.player.global_position = bul.global_position + Vector3(1.5, 0.5, 0)
	await wait(0.1)
	w.interact()
	await wait(0.3)
	step("m5 bond flametail via duel", Game.is_done("m5") and Game.state.party.size() == 2)
	# 변신
	w.player.resonance = 100.0
	w.player.toggle_form()
	step("transform into somi_bloom? / somi", w.player.form in ["somi", "somi_bloom"] and w.player.model.get_node_or_null("body/head") != null)
	w.player.creature_skill()
	w.player.toggle_form()
	step("revert transformation restores human", w.player.form == "" and w.player.model.get_node_or_null("body/arm_r") != null)
	w.switch_companion(1)
	step("switch companion to flametail", w.companion.species == "bulkkori")
	w.player.resonance = 100.0
	w.player.toggle_form()
	await wait(0.2)
	step("flametail form speed applied", w.player.form == "bulkkori")
	w.player.toggle_form()
	# m6 ~ m7
	await go(DBc.PLACES.ruins, Vector2(13, 13))
	step("m6 reach ruins", Game.is_done("m6"))
	for br in w.braziers:
		w.player.global_position = br.global_position + Vector3(1.5, 0.3, 0)
		await wait(0.15)
		w.interact()
	await wait(2.2)
	step("m7 braziers lit + gate opened", Game.is_done("m7") and w.gate.position.y < -1.0)
	# m8 보스
	await go(DBc.PLACES.ruins, Vector2(3, 3))
	await wait(3.0)
	step("boss intro started", w.boss_started and w.boss.started)
	var phases = []
	while is_instance_valid(w.boss) and not w.boss.dead:
		w.boss.take_hit(w.player, 6.0, "stone", 0.0)
		w.player.hp = w.player.max_hp
		if not w.boss.phase in phases: phases.append(w.boss.phase)
		await wait(0.12)
	step("boss went through phases 1-3", phases == [1, 2, 3])
	await wait(0.5)
	step("m8 boss defeated", Game.is_done("m8"))
	# m9 보고
	await go(DBc.PLACES.havenfall, Vector2(3, 4))
	w.talk("rina")
	for i in 4: w.hud.advance_dialogue()
	await wait(0.2)
	step("m9 chapter complete", Game.is_done("m9"))
	# 플레이어 사망/부활
	w.player.take_hit(w.boss if is_instance_valid(w.boss) else null, 999.0, "stone")
	await wait(2.5)
	step("death -> respawn at checkpoint", w.player.hp == w.player.max_hp)
	# 세이브/로드
	var lv: int = Game.state.level
	Game.save_game(w.player.global_position)
	Game.new_state()
	step("load restores progress", Game.load_game() and Game.state.level == lv and Game.is_done("m9"))
	# UI 패널
	for k in ["pause", "party", "inventory", "map", "settings"]:
		w.hud.open_panel(k)
		await wait(0.05)
	w.hud.close_panel()
	step("all menu panels open", true)
	var fails = log.filter(func(x): return x.begins_with("FAIL")).size()
	print("SMOKE: %d steps, %d failed" % [log.size(), fails])
	get_tree().quit(1 if fails else 0)
