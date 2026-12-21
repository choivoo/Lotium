class_name Player
extends Unit
## 3인칭 플레이어: 이동/질주/점프/구르기/활공/등반/수영, 콤보·강공·패링·완벽회피·락온, 크리처 변신.

var cam_yaw = 0.0
var cam_pitch = -0.25
var pivot: Node3D
var arm: SpringArm3D
var cam: Camera3D
var stamina = 100.0
var resonance = 40.0
var form = ""  # 변신 중인 종 ("" = 인간)
var touch_move = Vector2.ZERO
var touch_look = Vector2.ZERO
var lock: Unit = null

var roll_t = 0.0
var roll_dir = Vector3.ZERO
var atk_t = 0.0
var combo = 0
var buffered = false
var charge = -1.0
var parry_t = 0.0
var counter = 0.0
var gliding = false
var climbing = false
var swimming = false
var anim_t = 0.0
var speed_now = 0.0
var sprint = false
var hit_done = false
var skill_cd = 0.0
var air_jumps = 0
var fall_start = 0.0
var shake_amt = 0.0
var checkpoint = Vector3(2, 2, 8)

const WATER_Y := -1.2

func _ready() -> void:
	team = "player"
	species = "player"
	element = "astral"
	max_hp = 100.0 + (Game.state.level - 1) * 12
	hp = clampf(float(Game.state.hp), 1.0, max_hp)
	atk = 12.0 + Game.state.level * 2 + (DBc.ITEMS.charm.atk if Game.state.equip == "charm" else 0)
	def = 6.0 + Game.state.level
	floor_max_angle = deg_to_rad(50)
	var col = CollisionShape3D.new()
	var cs = CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.8
	col.shape = cs
	col.position.y = 0.9
	add_child(col)
	build_model()
	pivot = Node3D.new()
	pivot.position.y = 1.5
	add_child(pivot)
	pivot.top_level = true
	arm = SpringArm3D.new()
	arm.spring_length = 5.0
	arm.margin = 0.3
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 400
	arm.add_child(cam)
	cam.current = true

func build_model() -> void:
	if model:
		model.queue_free()
	model = Models.human(Game.state.custom) if form == "" else Models.creature(form)
	add_child(model)

func stat_refresh() -> void:
	max_hp = 100.0 + (Game.state.level - 1) * 12
	atk = 12.0 + Game.state.level * 2 + (DBc.ITEMS.charm.atk if Game.state.equip == "charm" else 0)
	def = 6.0 + Game.state.level

# ---------------- 입력 ----------------
func _unhandled_input(e: InputEvent) -> void:
	if world == null or world.ui_blocking():
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= e.relative.x * 0.003 * float(Game.settings.sens)
		cam_pitch = clampf(cam_pitch - e.relative.y * 0.003 * float(Game.settings.sens), -1.2, 0.6)
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Game.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("attack"): light_attack()
	if e.is_action_pressed("heavy"): charge = 0.0
	if e.is_action_released("heavy") and charge >= 0.0: heavy_attack()
	if e.is_action_pressed("dodge"): dodge()
	if e.is_action_pressed("parry"): parry()
	if e.is_action_pressed("lock"): toggle_lock()
	if e.is_action_pressed("transform"): toggle_form()
	if e.is_action_pressed("companion"): world.companion_skill()
	if e.is_action_pressed("interact"): world.interact()
	if e.is_action_pressed("jump"): jump()
	for i in 3:
		if e.is_action_pressed("party%d" % (i + 1)): world.switch_companion(i)

func action(name: String, pressed := true) -> void:
	## 터치 UI가 호출하는 동일 액션 경로 (입력 장치 독립)
	match name:
		"attack": light_attack()
		"heavy":
			if pressed: charge = 0.0
			elif charge >= 0.0: heavy_attack()
		"dodge": dodge()
		"parry": parry()
		"lock": toggle_lock()
		"transform": toggle_form()
		"companion": world.companion_skill()
		"interact": world.interact()
		"jump": jump()
		"switch": world.switch_companion((int(Game.state.active) + 1) % maxi(1, Game.state.party.size()))

func move_input() -> Vector2:
	var v = Input.get_vector("left", "right", "forward", "back")
	if touch_move.length() > 0.05:
		v = touch_move
	return v

func jump() -> void:
	if roll_t > 0.0 or stagger > 0.0:
		return
	if swimming:
		velocity.y = 6.0
		return
	if climbing:
		climbing = false
		velocity = -wall_normal() * -6.0 + Vector3.UP * 6.0
		return
	var jv = 9.0 if form == "" else float(DBc.CREATURES[form].form.jump)
	if is_on_floor():
		velocity.y = jv
		Sfx.play("jump")
	elif form == "baramgit":
		velocity.y = 6.0  # 비행: 날갯짓 상승
	elif form == "" and stamina > 10.0:
		gliding = not gliding

func wall_normal() -> Vector3:
	return get_wall_normal() if is_on_wall() else Vector3.ZERO

# ---------------- 전투 ----------------
func light_attack() -> void:
	if roll_t > 0.0 or stagger > 0.0 or climbing:
		return
	if atk_t > 0.12:
		buffered = true
		return
	combo = (combo + 1) % 3 if atk_t > 0.0 else 0
	atk_t = 0.42 if form == "" else 0.35
	hit_done = false
	Sfx.play("swing", 1.0 + combo * 0.1)
	face_target()
	velocity += -model.global_transform.basis.z * 3.0

func heavy_attack() -> void:
	var c = clampf(charge, 0.0, 1.0)
	charge = -1.0
	if roll_t > 0.0 or stagger > 0.0 or stamina < 15.0:
		return
	stamina -= 15.0
	face_target()
	var mult = 1.8 + c * 1.4
	var el = "astral" if form == "" else DBc.CREATURES[form].element
	strike(3.0 if form == "" else 3.4, mult, el, 9.0, true)
	Sfx.play("heavy")
	atk_t = 0.6
	hit_done = true
	if c > 0.9:
		shake(0.4)
		Models.burst(world, global_position + Vector3.UP * 0.3, DBc.ELEMENT_COLOR[el], 30, 0.15, 7.0, 0.5)

func strike(radius: float, mult: float, el: String, knock: float, guard_break := false) -> int:
	var fwd = -model.global_transform.basis.z
	var hits = 0
	for u in world.units():
		if u == self or u.team == "player" or u.team == "ally" or not u.alive():
			continue
		var d: Vector3 = u.global_position - global_position
		if d.length() < radius + 0.6 and (d.length() < 1.2 or fwd.dot(d.normalized()) > 0.2):
			var crit = 1.0 if counter > 0.0 else 0.0
			var dmg = u.take_hit(self, mult * (1.5 if counter > 0.0 else 1.0), el, knock, guard_break, crit)
			if dmg > 0:
				hits += 1
				resonance = minf(100.0, resonance + 3.0)
				world.hitstop(0.05 if mult < 1.6 else 0.1)
				if lock == null and u.team == "enemy":
					world.last_target = u
	if hits > 0:
		shake(0.12 * mult)
		counter = 0.0
	return hits

func face_target() -> void:
	var t: Unit = lock if is_instance_valid(lock) else world.nearest_enemy(global_position, 6.0)
	if t:
		var d = t.global_position - global_position
		d.y = 0
		if d.length() > 0.1:
			model.rotation.y = atan2(-d.x, -d.z)

func dodge() -> void:
	if roll_t > 0.0 or stamina < 18.0 or climbing:
		return
	stamina -= 18.0
	var mv = move_input()
	var basis = Basis(Vector3.UP, cam_yaw)
	roll_dir = (basis * Vector3(mv.x, 0, mv.y)).normalized()
	if roll_dir == Vector3.ZERO:
		roll_dir = model.global_transform.basis.z
	roll_t = 0.45
	invuln = 0.35
	atk_t = 0.0
	Sfx.play("dodge")

func on_evade(src: Unit) -> void:
	if roll_t > 0.25 and src:  # 회피 초반 프레임 = 완벽 회피
		resonance = minf(100.0, resonance + 20.0)
		counter = 1.5
		world.slowmo(0.6)
		world.float_text(global_position + Vector3.UP * 2.4, tr("T_PERFECT"), Color(0.6, 0.9, 1.0), 1.3)
		Sfx.play("perfect")

func parry() -> void:
	if parry_t > -0.4 or stamina < 10.0:
		return
	stamina -= 10.0
	parry_t = 0.25

func on_parry_check(src: Unit) -> bool:
	if parry_t > 0.0 and src:
		src.stagger = 1.6
		parry_t = 0.0
		counter = 1.5
		resonance = minf(100.0, resonance + 12.0)
		Sfx.play("parry")
		world.float_text(global_position + Vector3.UP * 2.4, tr("T_PARRY"), Color(1, 0.9, 0.4), 1.3)
		world.hitstop(0.12)
		return true
	return false

func toggle_lock() -> void:
	if is_instance_valid(lock):
		lock = null
		return
	lock = world.nearest_enemy(global_position, 22.0)

func toggle_form() -> void:
	if form != "":
		revert_form()
		return
	var a = Game.active_id()
	if a == "":
		world.toast(tr("T_NOCOMP"))
		return
	if resonance < 30.0:
		world.toast(tr("T_NORES"))
		return
	form = Game.species(a)
	resonance -= 15.0
	world.on_transform(true)
	build_model()
	element = DBc.CREATURES[form].element
	Models.burst(world, global_position + Vector3.UP, DBc.ELEMENT_COLOR[element], 40, 0.14, 6.0, 0.7)
	Sfx.play("transform")
	invuln = 0.4
	shake(0.3)

func revert_form() -> void:
	if form == "":
		return
	Models.burst(world, global_position + Vector3.UP, Color.WHITE, 24, 0.1, 4.0, 0.5)
	form = ""
	element = "astral"
	gliding = false
	build_model()
	world.on_transform(false)
	Sfx.play("transform", 0.7)

func creature_skill() -> void:
	## 변신 중 동료 키(Q) = 변신체 고유 기술
	if skill_cd > 0.0:
		return
	var f: Dictionary = DBc.CREATURES[form]
	skill_cd = 4.0
	match f.skill:
		"heal":
			heal(30)
			Combat.apply_status(statuses, "regen")
			strike(4.0, 1.2, "bloom", 6.0)
			Sfx.play("heal")
		"firebite":
			velocity += -model.global_transform.basis.z * 18.0
			strike(3.2, 2.4, "flame", 8.0, true)
			Sfx.play("fire")
		"gust":
			strike(5.0, 1.5, "gale", 14.0)
			velocity.y = 10.0
			Sfx.play("gust")
	Models.burst(world, global_position + Vector3.UP, DBc.ELEMENT_COLOR[f.element], 30, 0.14, 7.0, 0.5)

func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a * float(Game.settings.shake))

func on_hurt(_src: Unit, _amount: int) -> void:
	shake(0.35)
	Sfx.play("hurt")
	gliding = false
	climbing = false

func on_zero_hp(_src: Unit) -> void:
	world.player_down()

# ---------------- 물리 ----------------
func _physics_process(delta: float) -> void:
	if world == null:
		return
	tick_common(delta)
	if world.ui_blocking():
		velocity.x = move_toward(velocity.x, 0, 30 * delta)
		velocity.z = move_toward(velocity.z, 0, 30 * delta)
		velocity.y -= GRAV * delta
		move_and_slide()
		return
	var mv = move_input()
	var basis = Basis(Vector3.UP, cam_yaw)
	var dir = (basis * Vector3(mv.x, 0, mv.y))
	if dir.length() > 1.0:
		dir = dir.normalized()
	sprint = Input.is_action_pressed("sprint") or (touch_move.length() > 0.92)
	var fdata: Dictionary = DBc.CREATURES[form].form if form != "" else {}
	var base_speed = 5.5 if form == "" else float(fdata.speed)
	if sprint and stamina > 1.0 and dir.length() > 0.1:
		base_speed *= 1.6
		stamina -= 14.0 * delta
	else:
		stamina = minf(100.0, stamina + (22.0 if is_on_floor() else 6.0) * delta)
	if charge >= 0.0:
		charge += delta
		base_speed *= 0.4
	if atk_t > 0.0:
		base_speed *= 0.25
	base_speed *= slow_factor()
	if rooted() or stagger > 0.3:
		base_speed = 0.0
	parry_t -= delta
	counter = maxf(0.0, counter - delta)
	skill_cd = maxf(0.0, skill_cd - delta)
	# 공격 타이밍 (예비동작 → 타격 → 후딜)
	if atk_t > 0.0:
		atk_t -= delta
		if not hit_done and atk_t < 0.3:
			hit_done = true
			var el = "astral" if form == "" else str(DBc.CREATURES[form].element)
			var mult = [1.0, 1.1, 1.5][combo] if form == "" else [1.2, 1.2, 1.6][combo]
			strike(2.4, mult, el, 3.0 + combo * 2.0)
		if atk_t <= 0.0 and buffered:
			buffered = false
			atk_t = 0.0
			light_attack()
	# 수영
	swimming = global_position.y < WATER_Y - 0.6 and form != "baramgit"
	# 등반: 벽에 붙어 전진 입력
	if form == "" and is_on_wall() and mv.y < -0.5 and stamina > 0.0 and not is_on_floor() or (climbing and is_on_wall()):
		climbing = stamina > 0.0 and mv.y < -0.3
	else:
		climbing = false
	if roll_t > 0.0:
		roll_t -= delta
		velocity.x = roll_dir.x * 11.0
		velocity.z = roll_dir.z * 11.0
	elif climbing:
		stamina -= 16.0 * delta
		velocity = -wall_normal() * 1.5 + Vector3.UP * 3.2
		gliding = false
	else:
		var target = dir * base_speed
		var accel = 40.0 if is_on_floor() else 10.0
		velocity.x = move_toward(velocity.x, target.x, accel * delta)
		velocity.z = move_toward(velocity.z, target.z, accel * delta)
		if dir.length() > 0.1 and atk_t <= 0.0:
			var want = atan2(-dir.x, -dir.z)
			model.rotation.y = lerp_angle(model.rotation.y, want, 12.0 * delta)
	# 중력/활공/비행/수영
	if swimming:
		velocity.y = move_toward(velocity.y, (WATER_Y - 0.7 - global_position.y) * 4.0, 30 * delta)
		stamina = minf(100.0, stamina + 5 * delta)
	elif climbing:
		pass
	elif not is_on_floor():
		if form == "baramgit":
			velocity.y = maxf(velocity.y - GRAV * 0.35 * delta, -3.0)
			if Input.is_action_pressed("jump"):
				velocity.y = minf(velocity.y + 20 * delta, 6.0)
		elif gliding and stamina > 0.0 and velocity.y < 0.0:
			velocity.y = maxf(velocity.y - GRAV * 0.2 * delta, -2.2)
			stamina -= 8.0 * delta
			velocity.x = move_toward(velocity.x, dir.x * 9.0, 8 * delta)
			velocity.z = move_toward(velocity.z, dir.z * 9.0, 8 * delta)
		else:
			velocity.y -= GRAV * delta
	else:
		gliding = false
	if stamina <= 0.0:
		gliding = false
	var was_air = not is_on_floor()
	move_and_slide()
	if was_air and is_on_floor() and velocity.y <= 0.0:
		gliding = false
	# 변신 자원 소모
	if form != "":
		resonance -= 3.5 * delta
		if resonance <= 0.0:
			resonance = 0.0
			revert_form()
	else:
		resonance = minf(100.0, resonance + 0.6 * delta)
	if global_position.y < -30.0:
		global_position = checkpoint
		velocity = Vector3.ZERO
	speed_now = Vector2(velocity.x, velocity.z).length()
	update_camera(delta)
	animate(delta)

func update_camera(delta: float) -> void:
	cam_yaw -= touch_look.x * 0.006 * float(Game.settings.sens)
	cam_pitch = clampf(cam_pitch - touch_look.y * 0.006 * float(Game.settings.sens), -1.2, 0.6)
	touch_look = Vector2.ZERO
	var jy = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	cam_yaw -= jy.x * 2.5 * delta * float(Game.settings.sens)
	cam_pitch = clampf(cam_pitch - jy.y * 2.0 * delta, -1.2, 0.6)
	if is_instance_valid(lock) and lock.alive():
		var d = lock.global_position - global_position
		cam_yaw = lerp_angle(cam_yaw, atan2(-d.x, -d.z), 6.0 * delta)
		if d.length() > 30.0:
			lock = null
	else:
		lock = null
	pivot.global_position = pivot.global_position.lerp(global_position + Vector3.UP * (1.6 if form != "hollow" else 3.0), 14.0 * delta)
	pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	var want_len = 5.0 + (1.5 if world.in_combat else 0.0) + (1.0 if sprint else 0.0)
	arm.spring_length = lerpf(arm.spring_length, want_len, 3.0 * delta)
	cam.fov = lerpf(cam.fov, 78.0 if sprint or gliding else 70.0, 4.0 * delta)
	if shake_amt > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake_amt * 0.3
		cam.v_offset = randf_range(-1, 1) * shake_amt * 0.3
		shake_amt = maxf(0.0, shake_amt - delta * 2.0)
	else:
		cam.h_offset = 0
		cam.v_offset = 0

func animate(delta: float) -> void:
	anim_t += delta * (2.0 + speed_now * 1.4)
	var body: Node3D = model.get_node_or_null("body")
	if body == null:
		return
	var s = sin(anim_t)
	var mvamt = clampf(speed_now / 6.0, 0.0, 1.0)
	if form == "":
		var ll: Node3D = body.get_node("leg_l"); var lr: Node3D = body.get_node("leg_r")
		var al: Node3D = body.get_node("arm_l"); var ar: Node3D = body.get_node("arm_r")
		var head: Node3D = body.get_node("head")
		ll.rotation.x = s * 0.8 * mvamt
		lr.rotation.x = -s * 0.8 * mvamt
		al.rotation.x = -s * 0.6 * mvamt
		ar.rotation = Vector3(s * 0.6 * mvamt, 0, 0)
		body.position.y = 0.95 + absf(s) * 0.06 * mvamt + sin(Time.get_ticks_msec() * 0.003) * 0.01
		body.rotation.x = 0.0
		head.rotation.y = sin(Time.get_ticks_msec() * 0.0007) * 0.15 * (1.0 - mvamt)
		if atk_t > 0.0:
			var p = 1.0 - atk_t / 0.42
			ar.rotation = Vector3(-2.2 + p * 3.0, 0, [0.6, -0.6, 0.0][combo])
		if charge >= 0.0:
			ar.rotation = Vector3(-2.6, 0, 0.3)
		if parry_t > 0.0:
			ar.rotation = Vector3(-1.4, 0.8, 0.9)
		if roll_t > 0.0:
			body.rotation.x = -(0.45 - roll_t) / 0.45 * TAU
			body.position.y = 0.6
		elif gliding:
			al.rotation = Vector3(0, 0, -1.4); ar.rotation = Vector3(0, 0, 1.4)
			body.rotation.x = -0.5
		elif climbing:
			al.rotation.x = -2.6 + s * 0.4; ar.rotation.x = -2.6 - s * 0.4
		elif swimming:
			body.rotation.x = -1.2
			al.rotation.x = -2.5 + s; ar.rotation.x = -2.5 - s
		elif not is_on_floor():
			ll.rotation.x = -0.6; lr.rotation.x = 0.3
		# 눈 깜빡임
		var blink = fmod(Time.get_ticks_msec() * 0.001, 3.7) < 0.12
		for e in head.find_children("eye*", "", false, false):
			e.scale.y = 0.15 if blink else 1.4
	else:
		Creature.animate_species(model, form, anim_t, mvamt, atk_t > 0.0, not is_on_floor())
