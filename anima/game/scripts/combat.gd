class_name Combat
extends RefCounted
## 데이터 기반 피해 계산. 결정적 테스트를 위해 rng/variance를 주입할 수 있다.

static func calc(atk: float, def: float, skill_mult: float, att_el: String, def_el: String,
		crit_rate := 0.1, crit_dmg := 1.5, resist := 0.0, rng: RandomNumberGenerator = null, variance := true) -> Dictionary:
	var base = atk * skill_mult * (100.0 / (100.0 + def * 5.0))
	var em = DBc.elem_mult(att_el, def_el)
	var r = rng if rng else RandomNumberGenerator.new()
	var crit = r.randf() < crit_rate
	var v = base * em * (crit_dmg if crit else 1.0) * (1.0 - clampf(resist, 0.0, 0.9))
	if variance:
		v *= r.randf_range(0.93, 1.07)
	return {"amount": maxi(1, roundi(v)), "crit": crit, "eff": em}

## 상태 목록(Dictionary name->{t,stack})과 들어오는 원소로 반응 계산
static func reaction(statuses: Dictionary, element: String) -> Dictionary:
	for s in statuses.keys():
		var key = "%s+%s" % [s, element]
		if DBc.REACTIONS.has(key):
			return DBc.REACTIONS[key]
	return {}

static func apply_status(statuses: Dictionary, name: String, immune: Array = []) -> bool:
	if name == "" or name in immune or not DBc.STATUS.has(name):
		return false
	var d: Dictionary = DBc.STATUS[name]
	if statuses.has(name):
		statuses[name].t = d.dur
		statuses[name].stack = mini(statuses[name].stack + 1, d.stack)
	else:
		statuses[name] = {"t": d.dur, "stack": 1}
	return true

## 상태 진행. 반환: 이번 틱에 받은 피해(음수=회복) 비율 합
static func tick_status(statuses: Dictionary, dt: float) -> float:
	var frac = 0.0
	for s in statuses.keys():
		var st: Dictionary = statuses[s]
		frac += DBc.STATUS[s].tick * st.stack * dt
		st.t -= dt
		if st.t <= 0.0:
			statuses.erase(s)
	return frac

static func xp_to_next(level: int) -> int:
	return 40 + level * level * 15
