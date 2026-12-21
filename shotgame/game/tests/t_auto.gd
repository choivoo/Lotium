extends SceneTree
# 자동 플레이: 플레이어도 간단한 확률 전략으로 3 테이블 완주 시도
func _init() -> void:
	Engine.time_scale = 40
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.2).timeout
	m._save(0); m._start_stage(); m.dlg.visible = false; m.busy = false
	m._new_round(); m.turn = "me"; m._next_turn()
	var wins := 0; var guard := 0
	while guard < 4000:
		guard += 1
		await create_timer(0.1).timeout
		if m.dlg.visible:
			var t: String = m.dlg_tx.text
			if "엔딩" in t: print("ENDING reached, stage wins=", wins + 1); break
			if "엎어졌다" in t: print("LOSE at stage ", m.stage, " — retry"); m.dlg.visible = false; m.busy = false; m._start_stage(); m.dlg.visible = false; m.busy = false; m._new_round(); m.turn = "me"; m._next_turn(); continue
			wins += 1; print("WIN stage ", m.stage - 1, " me_d=", m.me_d)
			m.dlg.visible = false; m.busy = false; m._start_stage(); m.dlg.visible = false; m.busy = false; m._new_round(); m.turn = "me"; m._next_turn(); continue
		if m.turn == "me" and not m.busy and not m.glasses.is_empty():
			if "sniff" in m.items.me and not m.known.has("me"): m._use("me", "sniff")
			var p: float = float(m.glasses.count(true)) / m.glasses.size()
			var k = m.known.get("me", null)
			if k == true or (k == null and p >= 0.5): m._choose("me", "op")
			else: m._choose("me", "me")
	quit()
