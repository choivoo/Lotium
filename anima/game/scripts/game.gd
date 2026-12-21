extends Node
## 게임 진행 상태 + 세이브/로드 + 퀘스트 + 인벤토리 + 파티.

signal changed
signal toast(text: String)
signal quest_done(id: String)

const SAVE_PATH := "user://anima_save.json"
const SETTINGS_PATH := "user://anima_settings.json"

var state: Dictionary = {}
var settings: Dictionary = {
	"lang": "ko", "shake": 1.0, "sens": 1.0, "quality": "medium", "touch": "auto",
	"difficulty": "normal", "fps": 60, "sfx": 0.8, "music": 0.5, "subtitle": 1.0,
	"fullscreen": false, "touch_scale": 1.0, "touch_alpha": 0.55,
}

func _ready() -> void:
	load_settings()
	new_state()

static func fresh_state() -> Dictionary:
	return {
		"version": DBc.SAVE_VERSION, "pos": [2.0, 0.0, 8.0], "hp": 100, "level": 1, "xp": 0, "gold": 30,
		"custom": {"hair": 0, "hair_color": 0, "skin": 1, "eyes": 0, "outfit": 0},
		"inv": {"berry": 0, "herb": 0, "crystal": 0, "potion": 1},
		"equip": "", "party": [], "active": 0, "bonds": {}, "progress": {},
		"quests": {"m1": 0}, "done": [], "found": [], "flags": {}, "time": 0.3, "playtime": 0.0,
	}

func new_state() -> void:
	state = fresh_state()

# ---------------- 세이브 ----------------
static func validate(d: Variant) -> Dictionary:
	## 손상/구버전 세이브를 안전하게 정규화. 실패 시 빈 사전.
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var base = fresh_state()
	var v = int(d.get("version", 0))
	if v < 1 or v > DBc.SAVE_VERSION:
		return {}
	for k in base.keys():
		if not d.has(k):
			continue
		if typeof(base[k]) == TYPE_INT and typeof(d[k]) in [TYPE_INT, TYPE_FLOAT]:
			base[k] = int(d[k])  # JSON 숫자는 float로 읽힌다
		elif typeof(base[k]) == TYPE_FLOAT and typeof(d[k]) in [TYPE_INT, TYPE_FLOAT]:
			base[k] = float(d[k])
		elif typeof(d[k]) == typeof(base[k]):
			base[k] = d[k]
	if v == 1 and d.has("party_ids"):
		base.party = d.party_ids  # v1 -> v2 마이그레이션
	base.version = DBc.SAVE_VERSION
	for b in base.bonds.values():
		if typeof(b) == TYPE_DICTIONARY:
			for f in ["level", "xp", "bond"]:
				b[f] = int(b.get(f, 1))
	base.party = base.party.filter(func(x): return DBc.CREATURES.has(x))
	return base

func save_game(pos: Vector3) -> bool:
	state.pos = [pos.x, pos.y, pos.z]
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not f:
		toast.emit(tr("ERR_SAVE"))
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	toast.emit(tr("T_SAVED"))
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save():
		return false
	var txt = FileAccess.get_file_as_string(SAVE_PATH)
	var d = validate(JSON.parse_string(txt))
	if d.is_empty():
		toast.emit(tr("ERR_LOAD"))
		DirAccess.rename_absolute(SAVE_PATH, SAVE_PATH + ".bad")
		return false
	state = d
	changed.emit()
	return true

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			for k in d.keys():
				if settings.has(k):
					settings[k] = d[k]
	apply_settings()

func save_settings() -> void:
	var f = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))
	apply_settings()

func apply_settings() -> void:
	TranslationServer.set_locale(settings.lang)
	Engine.max_fps = int(settings.fps)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func is_touch() -> bool:
	if settings.touch == "on":
		return true
	if settings.touch == "off":
		return false
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

func diff_mult() -> float:
	return {"easy": 0.6, "normal": 1.0, "hard": 1.35}.get(settings.difficulty, 1.0)

# ---------------- 인벤토리 ----------------
func add_item(id: String, n := 1) -> void:
	state.inv[id] = int(state.inv.get(id, 0)) + n
	if n > 0:
		toast.emit("+%d %s" % [n, tr(DBc.ITEMS[id].name)])
		progress("collect", id, n)
	changed.emit()

func has_item(id: String, n := 1) -> bool:
	return int(state.inv.get(id, 0)) >= n

func use_item(id: String, n := 1) -> bool:
	if not has_item(id, n):
		return false
	state.inv[id] = int(state.inv[id]) - n
	changed.emit()
	return true

func craft(i: int) -> bool:
	var r: Dictionary = DBc.RECIPES[i]
	for k in r.in.keys():
		if not has_item(k, r.in[k]):
			toast.emit(tr("T_NOMAT"))
			return false
	for k in r.in.keys():
		use_item(k, r.in[k])
	add_item(r.out)
	return true

# ---------------- 크리처/파티 ----------------
func bond_creature(id: String) -> void:
	if state.bonds.has(id):
		return
	state.bonds[id] = {"species": id, "level": 1, "xp": 0, "bond": 1, "pers": DBc.CREATURES[id].personality}
	if state.party.size() < 3:
		state.party.append(id)
	if not id in state.found:
		state.found.append(id)
	toast.emit(tr("T_BONDED") % tr(DBc.CREATURES[id].name))
	progress("bond", id)
	changed.emit()

func discover(id: String) -> void:
	if not id in state.found:
		state.found.append(id)
		changed.emit()

func active_id() -> String:
	if state.party.is_empty():
		return ""
	state.active = clampi(int(state.active), 0, state.party.size() - 1)
	return state.party[state.active]

func species(id: String) -> String:
	return state.bonds[id].species if state.bonds.has(id) else id

func creature_xp(id: String, n: int) -> void:
	if not state.bonds.has(id):
		return
	var b: Dictionary = state.bonds[id]
	b.xp += n
	while b.xp >= Combat.xp_to_next(b.level):
		b.xp -= Combat.xp_to_next(b.level)
		b.level += 1
		b.bond = mini(10, b.bond + 1)
		toast.emit(tr("T_CLEVEL") % [tr(DBc.CREATURES[b.species].name), b.level])
	var evo: Dictionary = DBc.CREATURES[b.species].get("evolve", {})
	if not evo.is_empty() and b.level >= evo.level:
		var old: String = b.species
		b.species = evo.to
		discover(evo.to)
		toast.emit(tr("T_EVOLVE") % [tr(DBc.CREATURES[old].name), tr(DBc.CREATURES[evo.to].name)])
		Sfx.play("evolve")
	changed.emit()

func add_bond(id: String, n: int) -> void:
	if state.bonds.has(id):
		state.bonds[id].bond = mini(10, state.bonds[id].bond + n)
		changed.emit()

func gain_xp(n: int) -> void:
	state.xp += n
	while state.xp >= Combat.xp_to_next(state.level):
		state.xp -= Combat.xp_to_next(state.level)
		state.level += 1
		toast.emit(tr("T_LEVEL") % state.level)
		Sfx.play("level")
	var a = active_id()
	if a != "":
		creature_xp(a, n)
	changed.emit()

# ---------------- 퀘스트 ----------------
func active_quests() -> Array:
	var out = []
	for q in DBc.QUESTS:
		if state.quests.has(q.id):
			out.append(q)
	return out

func main_quest() -> Dictionary:
	for q in active_quests():
		if q.main:
			return q
	return {}

func progress(type: String, target: String, n := 1) -> void:
	for q in active_quests():
		if q.type == type and q.target == target:
			state.quests[q.id] = int(state.quests[q.id]) + n
			if state.quests[q.id] >= q.count:
				complete(q.id)
	changed.emit()

func complete(id: String) -> void:
	state.quests.erase(id)
	if OS.has_environment("QDEBUG"): print("COMPLETE ", id, " done=", state.done)
	if id in state.done:
		return
	state.done.append(id)
	quest_done.emit(id)
	toast.emit(tr("T_QDONE") % tr("Q_" + id))
	Sfx.play("quest")
	gain_xp(60)
	state.gold += 25
	# 다음 메인 퀘스트 개방
	var ids = DBc.QUESTS.map(func(q): return q.id)
	var i = ids.find(id)
	if DBc.QUESTS[i].main and i + 1 < ids.size() and DBc.QUESTS[i + 1].main:
		var nxt: String = ids[i + 1]
		state.quests[nxt] = 0
		if OS.has_environment("QDEBUG"): print("OPEN ", nxt)
		# 이미 조건을 만족한 경우 즉시 처리
		var q: Dictionary = DBc.QUESTS[i + 1]
		if q.type == "bond" and state.bonds.has(q.target):
			complete(nxt)
	if id == "m2":
		state.quests["s1"] = int(state.inv.get("berry", 0))
		if state.quests.s1 >= 6:
			complete("s1")
		state.quests["s3"] = 0
	if id == "m4":
		state.quests["s2"] = 0
	changed.emit()

func is_done(id: String) -> bool:
	return id in state.done
