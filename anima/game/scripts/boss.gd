class_name Boss
extends Creature
## 공허의 수호자: 3페이즈 보스 (근접/광역 → 환경 위험 → 강화·빠른 회복).

var phase = 1
var pattern = 0
var hazards: Array = []
var arena_center = Vector3.ZERO
var started = false
var move_t = 0.0

func _ready() -> void:
	super._ready()
	label.position.y = 6.0
	label.font_size = 56
	immune = ["root"]
	resist = 0.1
	var col: CollisionShape3D = get_child(0)
	(col.shape as CapsuleShape3D).radius = 1.5
	(col.shape as CapsuleShape3D).height = 4.5
	col.position.y = 2.25

func update_label() -> void:
	label.visible = false  # 보스는 HUD 상단 바로 표시

func _physics_process(delta: float) -> void:
	if world == null or dead or not started or world.ui_blocking():
		if model: Creature.animate_species(model, "hollow", anim_t, 0.0, false, false)
		return
	tick_common(delta)
	var pl: Player = world.player
	var np = 1 if hp > max_hp * 0.66 else (2 if hp > max_hp * 0.33 else 3)
	if np != phase:
		phase = np
		world.boss_phase(phase)
		stagger = 1.5
		windup = 0.0
		telegraph.visible = false
		atk_cd = 1.5
	atk_cd -= delta
	var d = pl.global_position - global_position
	d.y = 0
	var spd = speed * (1.35 if phase == 3 else 1.0) * slow_factor()
	var hv = Vector3.ZERO
	if windup > 0.0:
		windup -= delta
		if windup <= 0.0:
			telegraph.visible = false
			release_boss()
	elif stagger <= 0.0:
		if d.length() > 4.0:
			hv = d.normalized() * spd
		if atk_cd <= 0.0:
			choose_attack(d.length())
	velocity.x = move_toward(velocity.x, hv.x, 20 * delta)
	velocity.z = move_toward(velocity.z, hv.z, 20 * delta)
	velocity.y = velocity.y - GRAV * delta if not is_on_floor() else -1.0
	move_and_slide()
	model.rotation.y = lerp_angle(model.rotation.y, atan2(d.x, d.z), (2.0 if windup > 0 else 4.0) * delta)
	anim_t += delta * (1.5 + hv.length())
	Creature.animate_species(model, "hollow", anim_t, clampf(hv.length() / 4.0, 0, 1), windup > 0.0, false)
	# 페이즈 2+: 환경 위험 (떨어지는 수정)
	for h in hazards.duplicate():
		h.t -= delta
		h.node.scale = Vector3.ONE * (1.0 + (1.2 - h.t) * 0.3)
		if h.t <= 0.0:
			if pl.global_position.distance_to(h.pos) < 2.2:
				pl.take_hit(self, 1.3, "astral", 6.0)
			Models.burst(world, h.pos + Vector3.UP * 0.5, Color(0.8, 0.6, 1.0), 20, 0.15, 6.0, 0.5)
			h.node.queue_free()
			hazards.erase(h)

func choose_attack(dist: float) -> void:
	pattern += 1
	var rec = {1: 2.4, 2: 2.0, 3: 1.3}[phase]  # 회복(딜 타이밍) 창
	atk_cd = rec
	if phase >= 2 and pattern % 3 == 0:
		ai_state = "hazard"
		for i in (3 if phase == 2 else 5):
			var p = world.player.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			if i == 0:
				p = world.player.global_position
			p.y = world.height(p.x, p.z) + 0.05
			var n = MeshInstance3D.new()
			n.mesh = telegraph.mesh
			n.material_override = telegraph.material_override
			n.scale = Vector3(2.2, 1, 2.2)
			world.add_child(n)
			n.global_position = p
			hazards.append({"pos": p, "t": 1.2, "node": n})
		return
	if dist < 5.5:
		ai_state = "slam"
		windup = 0.9 if phase < 3 else 0.6
		telegraph.visible = true
		telegraph.scale = Vector3(5.0, 1, 5.0)
		telegraph.global_position = global_position + Vector3.UP * 0.05
	else:
		ai_state = "orbs"
		windup = 0.7
		telegraph.visible = true
		telegraph.scale = Vector3(1.5, 1, 1.5)
		telegraph.global_position = global_position + Vector3.UP * 0.05

func release_boss() -> void:
	var pl: Player = world.player
	match ai_state:
		"slam":
			for u in world.units():
				if u.team in ["player", "ally"] and u.global_position.distance_to(global_position) < 5.0:
					u.take_hit(self, 1.7 if phase < 3 else 2.0, "astral", 10.0)
			pl.shake(0.6)
			Sfx.play("boss")
			Models.burst(world, global_position, Color(0.7, 0.6, 0.5), 40, 0.25, 8.0, 0.6)
			if phase == 3:  # 2연타
				windup = 0.5
				ai_state = "slam2"
				telegraph.visible = true
		"slam2":
			for u in world.units():
				if u.team in ["player", "ally"] and u.global_position.distance_to(global_position) < 6.5:
					u.take_hit(self, 1.5, "astral", 10.0)
			pl.shake(0.5)
			Models.burst(world, global_position, Color(0.8, 0.5, 1.0), 40, 0.25, 9.0, 0.6)
		"orbs":
			var n = 3 if phase == 1 else 5
			for i in n:
				var off = (i - (n - 1) / 2.0) * 0.25
				var dir = (pl.global_position - global_position).rotated(Vector3.UP, off)
				world.projectile(self, global_position + Vector3.UP * 3.5, global_position + dir + Vector3.UP, "astral", 1.1, 11.0)
			Sfx.play("gust", 0.6)

func on_hurt(_src: Unit, _amount: int) -> void:
	pass

func on_zero_hp(_src: Unit) -> void:
	for h in hazards:
		h.node.queue_free()
	hazards.clear()
	Game.progress("boss", "hollow")
	Game.discover("hollow")
	Game.gain_xp(250)
	Game.add_item("crystal", 5)
	world.boss_defeated()
	die()
