class_name Unit
extends CharacterBody3D
## 체력·원소·상태이상·피격 처리를 공유하는 전투 유닛 기반 클래스.

signal died(u: Unit)

var team = "enemy"
var species = ""
var max_hp = 100.0
var hp = 100.0
var atk = 10.0
var def = 5.0
var element = "stone"
var statuses = {}
var immune: Array = []
var invuln = 0.0
var stagger = 0.0
var dead = false
var model: Node3D
var world: Node
var guard_front = false
var resist = 0.0
var hurt_flash = 0.0
const GRAV := 24.0

func setup_world(w: Node) -> void:
	world = w

func alive() -> bool:
	return not dead and is_inside_tree()

func slow_factor() -> float:
	return 0.5 if statuses.has("slow") or statuses.has("soak") else 1.0

func rooted() -> bool:
	return statuses.has("root")

## 피해 적용. 반환값: 실제 피해량 (회피·패링 시 0)
func take_hit(src: Unit, mult: float, el: String, knock := 4.0, guard_break := false, crit_bonus := 0.0) -> int:
	if dead:
		return 0
	if invuln > 0.0:
		on_evade(src)
		return 0
	if on_parry_check(src):
		return 0
	var m = mult
	var react = Combat.reaction(statuses, el)
	if not react.is_empty():
		m *= react.mult
		if world:
			world.float_text(global_position + Vector3.UP * 2.6, tr(react.name), DBc.ELEMENT_COLOR.get(el, Color.WHITE), 1.3)
		statuses.clear()
	var r = resist
	if guard_front and src and not guard_break:
		var to_src = (src.global_position - global_position).normalized()
		if to_src.dot(-global_transform.basis.z) > 0.3:
			r = 0.7
	if statuses.has("shield"):
		r = maxf(r, 0.5)
	var res = Combat.calc(src.atk if src else 10.0, def, m, el, element, 0.1 + crit_bonus, 1.6, r)
	var amount: int = res.amount
	if team == "player":
		amount = int(ceil(amount * Game.diff_mult()))
	hp -= amount
	hurt_flash = 0.15
	Combat.apply_status(statuses, DBc.ELEMENT_STATUS.get(el, ""), immune)
	if world:
		var col = Color(1, 0.95, 0.5) if res.crit else (Color(1, 0.4, 0.4) if team == "player" else Color.WHITE)
		if res.eff > 1.01:
			col = DBc.ELEMENT_COLOR.get(el, col)
		world.float_text(global_position + Vector3.UP * 2.0, str(amount) + ("!" if res.crit else ""), col, 1.4 if res.crit else 1.0)
		Models.burst(world, global_position + Vector3.UP, DBc.ELEMENT_COLOR.get(el, Color.WHITE), 10, 0.08, 5.0, 0.35)
	if src and knock > 0.0:
		var d = global_position - src.global_position
		d.y = 0
		velocity += d.normalized() * knock + Vector3.UP * knock * 0.3
	stagger = maxf(stagger, 0.25 if not guard_break else 0.9)
	Sfx.play("crit" if res.crit else "hit")
	on_hurt(src, amount)
	if hp <= 0.0:
		hp = 0.0
		on_zero_hp(src)
	return amount

func heal(n: float) -> void:
	hp = minf(max_hp, hp + n)
	if world:
		world.float_text(global_position + Vector3.UP * 2.0, "+%d" % int(n), Color(0.5, 1, 0.5))

func tick_common(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	stagger = maxf(0.0, stagger - delta)
	var frac = Combat.tick_status(statuses, delta)
	if frac != 0.0:
		hp = clampf(hp - frac * max_hp, 1.0 if frac > 0 else 0.0, max_hp)
	if hurt_flash > 0.0 and model:
		hurt_flash -= delta
		model.scale = Vector3.ONE * (1.0 + hurt_flash * 0.6)

# 하위 클래스에서 재정의
func on_evade(_src: Unit) -> void: pass
func on_parry_check(_src: Unit) -> bool: return false
func on_hurt(_src: Unit, _amount: int) -> void: pass
func on_zero_hp(_src: Unit) -> void:
	die()

func die() -> void:
	if dead:
		return
	dead = true
	died.emit(self)
	if world:
		Models.burst(world, global_position + Vector3.UP, Color(0.8, 0.5, 1.0), 30, 0.12, 6.0, 0.8)
	queue_free()
