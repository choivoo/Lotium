class_name Creature
extends Unit
## 크리처 AI: 야생(배회/도망/영역방어/유대), 적(근접·원거리·중장 + 예고 동작), 동료(추적/공격/명령 기술).

var mode = "wild"  # wild / enemy / companion
var home = Vector3.ZERO
var ai_state = "wander"
var ai_t = 0.0
var wander_to = Vector3.ZERO
var target: Unit = null
var windup = 0.0
var atk_cd = 1.0
var speed = 4.0
var anim_t = 0.0
var bond_progress = 0
var yielded = false
var level = 1
var skill_cd = 0.0
var data: Dictionary
var flee_t = 0.0
var label: Label3D
var telegraph: MeshInstance3D
var aggro_range = 11.0
var territory = 22.0

func init(sp: String, m: String, pos: Vector3, lv := 1) -> Creature:
	species = sp
	mode = m
	level = lv
	home = pos
	position = pos
	data = DBc.CREATURES[sp]
	team = "enemy" if m == "enemy" else ("ally" if m == "companion" else "wild")
	element = data.element
	var g = 1.0 + (lv - 1) * 0.12
	max_hp = data.hp * g
	hp = max_hp
	atk = data.atk * g
	def = data.def * g
	speed = data.spd
	if sp == "brute":
		guard_front = true
	return self

func _ready() -> void:
	var col = CollisionShape3D.new()
	var cs = CapsuleShape3D.new()
	var big = species in ["brute"]
	cs.radius = 0.5 if not big else 0.9
	cs.height = 1.1 if not big else 2.2
	col.shape = cs
	col.position.y = cs.height / 2.0
	add_child(col)
	model = Models.creature(species)
	add_child(model)
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.01
	label.no_depth_test = true
	label.position.y = 2.0 if not big else 2.8
	add_child(label)
	telegraph = MeshInstance3D.new()
	var tm = CylinderMesh.new()
	tm.top_radius = 1.0
	tm.bottom_radius = 1.0
	tm.height = 0.05
	telegraph.mesh = tm
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.2, 0.2, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph.material_override = m
	telegraph.visible = false
	telegraph.top_level = true
	add_child(telegraph)
	wander_to = home
	if mode == "enemy":
		atk_cd = randf_range(1.0, 2.0)

func display_name() -> String:
	return tr(data.name) + (" Lv.%d" % level)

func update_label() -> void:
	var pl: Player = world.player
	var near = global_position.distance_to(pl.global_position) < 18.0
	label.visible = near or mode == "companion"
	if not label.visible:
		return
	var txt = display_name()
	if mode != "companion" and hp < max_hp:
		txt += "\n" + "■".repeat(int(ceil(hp / max_hp * 8.0))) + "□".repeat(8 - int(ceil(hp / max_hp * 8.0)))
	if yielded:
		txt += "\n" + tr("P_BOND")
	elif mode == "wild" and species == "somi" and bond_progress > 0:
		txt += "\n♥ %d/3" % bond_progress
	for s in statuses.keys():
		txt += " [" + tr("S_" + s) + "]"
	label.text = txt
	label.modulate = Color(1, 0.6, 0.6) if mode == "enemy" else (Color(0.7, 1, 0.8) if mode == "companion" else Color.WHITE)

func _physics_process(delta: float) -> void:
	if world == null or dead:
		return
	tick_common(delta)
	if world.ui_blocking():
		return
	ai_t -= delta
	atk_cd -= delta
	skill_cd = maxf(0.0, skill_cd - delta)
	var pl: Player = world.player
	var want = Vector3.ZERO
	var spd = speed * slow_factor()
	if stagger > 0.0 or rooted():
		spd = 0.0
	match mode:
		"wild": want = wild_ai(pl, delta)
		"enemy": want = enemy_ai(pl, delta)
		"companion": want = companion_ai(pl, delta)
	if yielded:
		want = Vector3.ZERO
	var flat = want
	flat.y = 0
	var hv = flat.normalized() * spd if flat.length() > 0.3 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, hv.x, 25 * delta)
	velocity.z = move_toward(velocity.z, hv.z, 25 * delta)
	if species == "baramgit" and mode != "enemy":
		var gy: float = world.height(global_position.x, global_position.z) + (2.5 if flat.length() > 0.3 and mode == "companion" else 0.0)
		velocity.y = (gy - global_position.y) * 3.0 if global_position.y > gy - 0.5 else 4.0
		if is_on_floor() and velocity.y < 0: velocity.y = 0
	else:
		velocity.y = velocity.y - GRAV * delta if not is_on_floor() else -1.0
	if is_on_wall() and is_on_floor() and hv.length() > 0.1:
		velocity.y = 6.0  # 작은 장애물 넘기
	move_and_slide()
	if hv.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(hv.x, hv.z), 8 * delta)
	elif is_instance_valid(target) and (windup > 0.0 or mode == "enemy"):
		var d = target.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(d.x, d.z), 6 * delta)
	if global_position.y < -25:
		global_position = home + Vector3.UP * 3
	anim_t += delta * (2.0 + velocity.length() * 1.5)
	animate_species(model, species, anim_t, clampf(Vector2(velocity.x, velocity.z).length() / 5.0, 0, 1), windup > 0.0, not is_on_floor())
	if yielded and model.get_node_or_null("body"):
		model.get_node("body").rotation.x = 0.3
	update_label()

# ---------------- 야생 ----------------
func wild_ai(pl: Player, _delta: float) -> Vector3:
	var dp = global_position.distance_to(pl.global_position)
	ai_state = "wander"
	if species == "somi" and dp < 7.0 and pl.sprint:
		flee_t = 2.0  # 소심: 뛰어오면 도망
	if species == "baramgit" and dp < 9.0 and pl.sprint:
		flee_t = 1.5
	if species == "bulkkori" and not yielded and dp < 9.0:
		mode = "enemy"
		team = "enemy"
		target = pl
		world.toast(tr("T_BUL_ANGRY"))
		return Vector3.ZERO
	flee_t -= _delta
	if flee_t > 0.0:
		ai_state = "flee"
		var away = global_position - pl.global_position
		return away
	if ai_t <= 0.0:
		ai_t = randf_range(2.0, 5.0)
		wander_to = home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	var d = wander_to - global_position
	return d if d.length() > 0.5 else Vector3.ZERO

# ---------------- 적 ----------------
func enemy_ai(pl: Player, delta: float) -> Vector3:
	if not is_instance_valid(target) or not target.alive():
		target = pl
	var tgt: Unit = target
	# 위협 평가: 동료가 더 가까우면 동료를 노림
	var comp: Unit = world.companion
	if is_instance_valid(comp) and comp.alive() and comp.global_position.distance_to(global_position) + 3.0 < pl.global_position.distance_to(global_position):
		tgt = comp
	var d = tgt.global_position - global_position
	var dist = d.length()
	var from_home = global_position.distance_to(home)
	var kind: String = data.get("enemy", "melee")
	if windup > 0.0:
		windup -= delta
		telegraph.global_position = global_position + Vector3.UP * 0.05 if kind != "melee" else global_position + model.global_transform.basis.z * 1.4 + Vector3.UP * 0.05
		if windup <= 0.0:
			telegraph.visible = false
			release_attack(tgt, kind)
		return Vector3.ZERO
	if ai_state == "return":
		if from_home < 3.0:
			ai_state = "idle"
			hp = max_hp
		return home - global_position
	if from_home > territory:
		ai_state = "return"
		return home - global_position
	if dist > aggro_range and ai_state != "chase":
		ai_state = "idle"
		if ai_t <= 0.0:
			ai_t = randf_range(2, 4)
			wander_to = home + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		var w = wander_to - global_position
		return w if w.length() > 0.5 else Vector3.ZERO
	if ai_state != "chase":
		ai_state = "chase"
		world.alert(self)
	if hp < max_hp * 0.2 and kind == "ranged":
		return -d  # 후퇴
	match kind:
		"ranged":
			if atk_cd <= 0.0 and dist < 14.0:
				start_windup(0.7, 0.8)
			if dist < 7.0:
				return -d
			if dist > 11.0:
				return d
			return d.cross(Vector3.UP) * (1 if int(home.x) % 2 else -1)  # 측면 이동
		"heavy":
			if atk_cd <= 0.0 and dist < 3.5:
				start_windup(1.1, 3.2)
				return Vector3.ZERO
			return d if dist > 2.5 else Vector3.ZERO
		_:
			if atk_cd <= 0.0 and dist < 2.6:
				start_windup(0.55, 1.2)
				return Vector3.ZERO
			if dist < 2.0:
				return Vector3.ZERO
			# 포위: 다른 적과 겹치지 않게 약간 옆으로
			return d + d.cross(Vector3.UP).normalized() * (1.5 if get_instance_id() % 2 else -1.5)

func start_windup(t: float, radius: float) -> void:
	windup = t * (0.8 if Game.settings.difficulty == "hard" else 1.0)
	telegraph.visible = true
	telegraph.scale = Vector3(radius, 1, radius)
	telegraph.global_position = global_position

func release_attack(tgt: Unit, kind: String) -> void:
	atk_cd = randf_range(1.6, 2.8)
	match kind:
		"ranged":
			world.projectile(self, global_position + Vector3.UP * 1.0, tgt.global_position + Vector3.UP, element, 1.0)
		"heavy":
			for u in world.units():
				if u.team in ["player", "ally"] and u.global_position.distance_to(global_position) < 3.4:
					u.take_hit(self, 1.6, element, 9.0)
			world.player.shake(0.3)
			Models.burst(world, global_position, Color(0.6, 0.5, 0.4), 24, 0.2, 5.0, 0.5)
		_:
			velocity += model.global_transform.basis.z * 8.0
			for u in world.units():
				if u.team in ["player", "ally"] and u.global_position.distance_to(global_position + model.global_transform.basis.z * 1.2) < 1.8:
					u.take_hit(self, 1.0, element, 5.0)

# ---------------- 동료 ----------------
func companion_ai(pl: Player, _delta: float) -> Vector3:
	if pl.form != "":
		visible = false
		global_position = pl.global_position + Vector3(0, 0.2, 0)
		return Vector3.ZERO
	visible = true
	var foe: Unit = world.nearest_enemy(pl.global_position, 12.0)
	if is_instance_valid(pl.lock):
		foe = pl.lock
	if foe:
		ai_state = "attack"
		var d = foe.global_position - global_position
		if d.length() < 2.4 and atk_cd <= 0.0:
			atk_cd = 1.4
			foe.take_hit(self, 0.8, element, 3.0)
			Game.add_bond(species_key(), 0)
		return d if d.length() > 2.0 else Vector3.ZERO
	ai_state = "follow"
	var back = pl.global_position + pl.model.global_transform.basis.z * 2.0 + pl.model.global_transform.basis.x * 1.5
	var dd = back - global_position
	if dd.length() > 25.0:
		global_position = back + Vector3.UP
	return dd if dd.length() > 1.2 else Vector3.ZERO

func species_key() -> String:
	return get_meta("bond_id", species)

func use_skill() -> bool:
	if skill_cd > 0.0:
		return false
	skill_cd = 6.0
	var pl: Player = world.player
	var foe: Unit = pl.lock if is_instance_valid(pl.lock) else world.nearest_enemy(pl.global_position, 14.0)
	match data.skill:
		"heal":
			pl.heal(25 + level * 3)
			Combat.apply_status(pl.statuses, "regen")
			Sfx.play("heal")
			Models.burst(world, pl.global_position + Vector3.UP, Color(0.5, 1, 0.5), 24, 0.1, 3.0, 0.8)
			if foe:
				Combat.apply_status(foe.statuses, "root")
		"firebite":
			if foe:
				global_position = foe.global_position - (foe.global_position - global_position).normalized() * 1.5
				foe.take_hit(self, 2.2, "flame", 7.0)
			Sfx.play("fire")
			Models.burst(world, global_position + Vector3.UP, Color(1, 0.5, 0.1), 30, 0.14, 6.0, 0.5)
			world.ignite_near(global_position, 4.0)
		"gust":
			for u in world.units():
				if u.team == "enemy" and u.global_position.distance_to(pl.global_position) < 6.0:
					u.take_hit(self, 1.3, "gale", 12.0)
			Sfx.play("gust")
			Models.burst(world, pl.global_position + Vector3.UP, Color(0.7, 1, 0.9), 30, 0.12, 8.0, 0.5)
	Game.add_bond(species_key(), 0)
	return true

func on_hurt(src: Unit, _amount: int) -> void:
	if mode == "wild" and species != "bulkkori":
		flee_t = 3.0
	if mode == "enemy":
		target = src if src else target
		ai_state = "chase"

func on_zero_hp(src: Unit) -> void:
	if species == "bulkkori" and mode != "companion" and not Game.state.bonds.has("bulkkori"):
		# 결투형 유대: 쓰러지지 않고 인정한다
		hp = 1
		yielded = true
		mode = "wild"
		team = "wild"
		windup = 0.0
		telegraph.visible = false
		world.toast(tr("T_BUL_YIELD"))
		return
	if mode == "companion":
		hp = 1
		stagger = 3.0
		return
	if mode == "enemy":
		Game.progress("defeat", species)
		Game.gain_xp(15 + level * 5)
		Game.state.gold += 4 + level
		if randf() < 0.5:
			Game.add_item("crystal" if species != "thornling" else "herb")
		Game.discover(species)
	die()

func interact(pl: Player) -> bool:
	if mode == "companion":
		Game.add_bond(species_key(), 1)
		world.toast(tr("T_PET") % tr(data.name))
		Sfx.play("bond")
		return true
	match species:
		"somi":
			if not Game.use_item("berry"):
				world.toast(tr("T_NEED_BERRY"))
				return true
			bond_progress += 1
			Sfx.play("pick")
			Models.burst(world, global_position + Vector3.UP, Color(1, 0.6, 0.8), 12, 0.08, 3.0, 0.6)
			if bond_progress >= 3:
				world.bond_wild(self)
			return true
		"bulkkori":
			if yielded:
				world.bond_wild(self)
			return true
		"baramgit":
			if flee_t > 0.0:
				world.toast(tr("T_BAR_SCARED"))
				return true
			world.bond_wild(self)
			return true
	return false

## 종별 절차 애니메이션 (플레이어 변신체와 공유)
static func animate_species(m: Node3D, sp: String, t: float, mv: float, attacking: bool, air: bool) -> void:
	var body: Node3D = m.get_node_or_null("body")
	if body == null:
		return
	var s = sin(t)
	match sp:
		"somi", "somi_bloom":
			var base = 0.45 if sp == "somi" else 0.6
			body.position.y = base + absf(s) * 0.25 * mv + sin(Time.get_ticks_msec() * 0.004) * 0.03
			body.scale = Vector3(1.0 + 0.08 * absf(s) * mv, 1.0 - 0.08 * absf(s) * mv, 1.0)
		"bulkkori":
			for i in 4:
				var leg: Node3D = body.get_node("leg_%d" % i)
				leg.rotation.x = s * 0.9 * mv * (1 if i in [0, 3] else -1)
			body.get_node("tail").rotation.y = sin(Time.get_ticks_msec() * 0.008) * 0.5
			body.get_node("head").rotation.x = -0.5 if attacking else 0.0
		"baramgit":
			var flap = sin(Time.get_ticks_msec() * (0.02 if air or mv > 0.1 else 0.004))
			body.get_node("wing_l").rotation.z = flap * 0.7
			body.get_node("wing_r").rotation.z = -flap * 0.7
			body.position.y = 0.7 + flap * 0.05
		"thornling", "spitter":
			body.rotation.z = s * 0.15 * mv
			body.scale = Vector3.ONE * (1.25 if attacking else 1.0)
		"brute", "hollow":
			if body.has_node("arm_l"):
				body.get_node("arm_l").rotation.x = s * 0.4 * mv + (-1.8 if attacking else 0.0)
				body.get_node("arm_r").rotation.x = -s * 0.4 * mv + (-1.8 if attacking else 0.0)
			if body.has_node("leg_l"):
				body.get_node("leg_l").rotation.x = s * 0.5 * mv
				body.get_node("leg_r").rotation.x = -s * 0.5 * mv
