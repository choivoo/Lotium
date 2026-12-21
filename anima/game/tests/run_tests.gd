extends Node
## 자동 테스트: godot --headless res://tests/tests.tscn
var fails = 0
var passes = 0

func ok(cond: bool, name: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		print("  FAIL: ", name)

func _ready() -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 1
	# 피해 계산
	var a: Dictionary = Combat.calc(20, 0, 1.0, "stone", "stone", 0.0, 1.5, 0.0, r, false)
	ok(a.amount == 20, "base damage 20 vs def0 (got %d)" % a.amount)
	var b: Dictionary = Combat.calc(20, 20, 1.0, "stone", "stone", 0.0, 1.5, 0.0, r, false)
	ok(b.amount == 10, "def 20 halves damage (got %d)" % b.amount)
	var c: Dictionary = Combat.calc(20, 0, 1.0, "flame", "bloom", 0.0, 1.5, 0.0, r, false)
	ok(c.amount == 30 and c.eff == 1.5, "flame>bloom x1.5")
	var d: Dictionary = Combat.calc(20, 0, 1.0, "flame", "tide", 0.0, 1.5, 0.0, r, false)
	ok(d.amount == 15, "flame<tide x0.75")
	var e: Dictionary = Combat.calc(20, 0, 1.0, "stone", "stone", 1.0, 2.0, 0.0, r, false)
	ok(e.crit and e.amount == 40, "guaranteed crit x2")
	var f: Dictionary = Combat.calc(20, 0, 1.0, "stone", "stone", 0.0, 1.5, 0.5, r, false)
	ok(f.amount == 10, "50% resist")
	ok(Combat.calc(1, 999, 0.1, "stone", "stone", 0.0, 1.5, 0.0, r, false).amount == 1, "min damage 1")
	# 원소 표: 모든 원소 조합이 정의 범위 안
	for x in DBc.ELEMENTS:
		for y in DBc.ELEMENTS:
			var m = DBc.elem_mult(x, y)
			ok(m >= 0.5 and m <= 2.0, "elem range %s>%s" % [x, y])
	# 상태이상 / 반응
	var st = {}
	ok(Combat.apply_status(st, "burn"), "apply burn")
	Combat.apply_status(st, "burn"); Combat.apply_status(st, "burn"); Combat.apply_status(st, "burn")
	ok(st.burn.stack == 3, "burn stack cap 3")
	ok(not Combat.apply_status(st, "root", ["root"]), "immunity")
	ok(Combat.reaction(st, "gale").get("name", "") == "R_FIRESTORM", "burn+gale reaction")
	var frac = Combat.tick_status(st, 5.0)
	ok(frac > 0.0 and st.is_empty(), "status expires")
	# 크리처 데이터 검증
	for id in DBc.CREATURES.keys():
		var cr: Dictionary = DBc.CREATURES[id]
		for k in ["name", "desc", "element", "rarity", "habitat", "hp", "atk", "def", "spd"]:
			ok(cr.has(k), "%s has %s" % [id, k])
		ok(cr.element in DBc.ELEMENTS, "%s element valid" % id)
		if cr.has("evolve"):
			ok(DBc.CREATURES.has(cr.evolve.to), "%s evolve target exists" % id)
		if id in DBc.BONDABLE:
			ok(cr.has("form") and cr.has("skill"), "%s transformable" % id)
	# 세이브 직렬화 / 무결성
	var s = Game.fresh_state()
	s.party = ["somi", "nonexistent"]
	s.inv.berry = 7
	var round = Game.validate(JSON.parse_string(JSON.stringify(s)))
	ok(round.inv.berry == 7, "save roundtrip inventory")
	ok(round.party == ["somi"], "invalid creature removed from party")
	ok(Game.validate("garbage").is_empty(), "corrupt save rejected")
	ok(Game.validate({"version": 99}).is_empty(), "future version rejected")
	var old = {"version": 1, "party_ids": ["bulkkori"], "level": 3}
	var mig = Game.validate(old)
	ok(mig.version == DBc.SAVE_VERSION and mig.party == ["bulkkori"] and mig.level == 3, "v1 -> v2 migration")
	ok(Game.validate({"version": 2, "level": "x"}).level == 1, "wrong-typed field falls back")
	ok(typeof(Game.validate({"version": 2.0, "level": 7.0}).level) == TYPE_INT and Game.validate({"version": 2, "level": 7.0}).level == 7, "json float -> int")
	# 인벤토리 / 퀘스트 진행
	Game.new_state()
	Game.add_item("herb", 2); Game.add_item("berry", 1)
	ok(Game.craft(0) and Game.has_item("potion", 2) and not Game.has_item("herb"), "craft potion")
	ok(not Game.craft(1), "craft without materials fails")
	Game.progress("talk", "rina")
	ok(Game.is_done("m1") and Game.state.quests.has("m2"), "quest chain m1 -> m2")
	Game.progress("reach", "meadow")
	ok(Game.state.quests.has("m3") and Game.state.quests.has("s1"), "m2 opens m3 + side quests")
	Game.bond_creature("somi")
	ok(Game.is_done("m3") and Game.state.party == ["somi"], "bond completes m3 and joins party")
	for i in 3: Game.progress("defeat", "thornling")
	ok(Game.is_done("m4") and Game.state.quests.has("m5"), "defeat x3 completes m4")
	# 진화
	Game.creature_xp("somi", 5000)
	ok(Game.state.bonds.somi.species == "somi_bloom", "level evolution somi -> somi_bloom")
	ok(Game.species("somi") == "somi_bloom", "transformation uses evolved species")
	# 번역 키 누락 검사
	var missing = 0
	TranslationServer.set_locale("ko")
	for q in DBc.QUESTS:
		if tr("Q_" + q.id) == "Q_" + q.id: missing += 1
	for id in DBc.CREATURES.keys():
		if tr(DBc.CREATURES[id].name) == DBc.CREATURES[id].name: missing += 1
	ok(missing == 0, "translations present (%d missing)" % missing)
	TranslationServer.set_locale("en")
	ok(tr("CR_SOMI") == "Somi", "english locale")
	print("TESTS: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
