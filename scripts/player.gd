extends CharacterBody2D
## The Shadeborn Vessel — razor-sharp Metroidvania movement & combat controller.

signal health_changed(hp: int, max_hp: int)
signal soul_changed(soul: int, max_soul: int)
signal slash_performed(hitbox: Rect2, dir: Vector2, damage: int, charged: bool)
signal soul_bolt_fired(origin: Vector2, dir: int, damage: int)
signal dive_impacted(origin: Vector2, damage: int)
signal parry_triggered(pos: Vector2)
signal thorns_erupted(pos: Vector2)
signal player_died

const CHARMS := preload("res://scripts/charm_catalog.gd")

const TEX_IDLE := preload("res://assets/shadeborn/hero_idle.png")
const TEX_RUN := preload("res://assets/shadeborn/hero_run.png")
const TEX_JUMP := preload("res://assets/shadeborn/hero_jump.png")
const TEX_SLASH := preload("res://assets/shadeborn/hero_slash.png")

const MAX_SOUL := 100
const HEAL_COST := 30
const DIVE_COST := 30

var max_hp := 5
var hp := 5
var soul := 40
var facing := 1
var equipped_charms: Array[String] = []
var touch_input: Node = null
var vfx: Node = null

var move_speed := 360.0
var acceleration := 2600.0
var friction := 3200.0
var jump_power := 780.0
var jump_release_speed := 280.0
var gravity_force := 1900.0
var coyote_limit := 0.12
var jump_buffer_limit := 0.13

var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _wall_slide_dir := 0
var _wall_jump_lock := 0.0
var _was_on_floor := false

var _dash_timer := 0.0
var _dash_cooldown := 0.0
var _air_dash_ready := true
var _dash_dir := 1
var _ghost_accum := 0.0

var _attack_cooldown := 0.0
var _slash_anim_timer := 0.0
var _charge_hold_time := 0.0
var _charge_ready := false

var _parry_active_timer := 0.0
var _parry_cooldown := 0.0

var _diving := false
var _dive_invuln := 0.0
var _healing_timer := 0.0
var _invuln_timer := 0.0
var _hurt_flash := 0.0

var _touch_jump_queued := false
var _touch_slash_queued := false
var _touch_dash_queued := false
var _touch_parry_queued := false
var _touch_spell_queued := false
var _touch_heal_queued := false

var sprite: Sprite2D
var aura_node: Node2D
var _anim_t := 0.0
var input_locked := false


func _ready() -> void:
	z_index = 15
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 8.0

	var shape := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 15.0
	cap.height = 54.0
	shape.shape = cap
	shape.position = Vector2(0, -27)
	add_child(shape)

	sprite = Sprite2D.new()
	sprite.texture = TEX_IDLE
	sprite.scale = Vector2(0.195, 0.195)
	sprite.position = Vector2(0, -37)
	add_child(sprite)

	aura_node = Node2D.new()
	aura_node.draw.connect(_draw_aura)
	add_child(aura_node)

	apply_tuning()


func apply_tuning() -> void:
	var store := get_node_or_null("/root/TuningStore")
	if store == null:
		return
	move_speed = store.get_value("move_speed")
	acceleration = store.get_value("acceleration")
	friction = store.get_value("friction")
	jump_power = store.get_value("jump_power")
	jump_release_speed = store.get_value("jump_release_speed")
	gravity_force = store.get_value("gravity")
	coyote_limit = store.get_value("coyote_time")
	jump_buffer_limit = store.get_value("jump_buffer")


func reset_state(spawn_pos: Vector2, keep_max_hp: bool = true) -> void:
	global_position = spawn_pos
	velocity = Vector2.ZERO
	if not keep_max_hp:
		max_hp = 5
	hp = max_hp
	soul = maxi(soul, 40)
	_dash_timer = 0.0
	_dash_cooldown = 0.0
	_air_dash_ready = true
	_attack_cooldown = 0.0
	_slash_anim_timer = 0.0
	_charge_hold_time = 0.0
	_charge_ready = false
	_parry_active_timer = 0.0
	_parry_cooldown = 0.0
	_diving = false
	_dive_invuln = 0.0
	_healing_timer = 0.0
	_invuln_timer = 0.6
	_hurt_flash = 0.0
	health_changed.emit(hp, max_hp)
	soul_changed.emit(soul, MAX_SOUL)


func full_restore() -> void:
	hp = max_hp
	soul = MAX_SOUL
	health_changed.emit(hp, max_hp)
	soul_changed.emit(soul, MAX_SOUL)


func gain_max_hp(amount: int = 1) -> void:
	max_hp += amount
	hp = max_hp
	health_changed.emit(hp, max_hp)


func gain_soul(base_amount: int) -> void:
	var mult := 1.5 if CHARMS.has_charm(equipped_charms, "soul_siphon") else 1.0
	var added := roundi(float(base_amount) * mult)
	soul = clampi(soul + added, 0, MAX_SOUL)
	soul_changed.emit(soul, MAX_SOUL)


func spend_soul(amount: int) -> bool:
	if soul < amount:
		return false
	soul -= amount
	soul_changed.emit(soul, MAX_SOUL)
	return true


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0 or _dash_timer > 0.0 or _dive_invuln > 0.0


func is_parrying() -> bool:
	return _parry_active_timer > 0.0


func pogo_bounce(boost_mult: float = 1.0) -> void:
	var store := get_node_or_null("/root/TuningStore")
	var bounce: float = float(store.get_value("pogo_bounce")) if store != null else 660.0
	velocity.y = -bounce * boost_mult
	_air_dash_ready = true
	_coyote_timer = 0.0
	_diving = false


func trigger_jump() -> void:
	_touch_jump_queued = true


func trigger_slash() -> void:
	_touch_slash_queued = true


func trigger_dash() -> void:
	_touch_dash_queued = true


func trigger_parry() -> void:
	_touch_parry_queued = true


func trigger_spell() -> void:
	_touch_spell_queued = true


func trigger_heal() -> void:
	_touch_heal_queued = true


func try_receive_hit(damage: int, source_pos: Vector2, parryable: bool = true) -> StringName:
	if parryable and _parry_active_timer > 0.0:
		_parry_active_timer = 0.0
		_invuln_timer = maxf(_invuln_timer, 0.42)
		_air_dash_ready = true
		gain_soul(35)
		GameAudio.play(&"parry")
		if vfx != null:
			vfx.trigger_hitstop(0.095)
			vfx.trigger_shake(9.0)
			vfx.trigger_flash(Color("#a8eeff"), 0.34)
			vfx.spawn_ring(global_position + Vector2(0, -30), 14.0, 128.0 if CHARMS.has_charm(equipped_charms, "parry_crest") else 84.0, Color("#c8f6ff"), 7.0, 0.28)
			vfx.spawn_burst(global_position + Vector2(facing * 20, -30), Color("#dcf7ff"), 22, 340.0, 180.0)
			vfx.spawn_callout(global_position + Vector2(0, -76), I18n.t("hud.parry_callout"), Color("#b8f4ff"))
		parry_triggered.emit(global_position)
		return &"parried"

	if is_invulnerable():
		return &"dodged"

	hp = maxi(0, hp - damage)
	_invuln_timer = 1.15
	_hurt_flash = 0.32
	_healing_timer = 0.0
	_diving = false
	var knock_dir := 1.0 if global_position.x >= source_pos.x else -1.0
	velocity = Vector2(knock_dir * 320.0, -360.0)
	GameAudio.play(&"death")
	if vfx != null:
		vfx.trigger_hitstop(0.065)
		vfx.trigger_shake(10.0)
		vfx.trigger_flash(Color("#e84a5f"), 0.28)
		vfx.spawn_burst(global_position + Vector2(0, -28), Color("#ff8a9a"), 16, 260.0, 420.0)
	if CHARMS.has_charm(equipped_charms, "thorns_of_ash") and hp > 0:
		if vfx != null:
			vfx.spawn_ring(global_position + Vector2(0, -28), 18.0, 130.0, Color("#f26d85"), 6.0, 0.26)
		thorns_erupted.emit(global_position)
	health_changed.emit(hp, max_hp)
	if hp <= 0:
		player_died.emit()
	return &"hit"


func _physics_process(delta: float) -> void:
	if vfx != null and vfx.hitstop_timer > 0.0:
		return

	_anim_t += delta
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_slash_anim_timer = maxf(0.0, _slash_anim_timer - delta)
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	_parry_active_timer = maxf(0.0, _parry_active_timer - delta)
	_parry_cooldown = maxf(0.0, _parry_cooldown - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_dive_invuln = maxf(0.0, _dive_invuln - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_wall_jump_lock = maxf(0.0, _wall_jump_lock - delta)

	if input_locked:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.y = minf(velocity.y + gravity_force * delta, 1100.0)
		move_and_slide()
		_update_visuals()
		return

	var move_x := Input.get_axis("move_left", "move_right")
	var move_y := Input.get_axis("move_up", "move_down")
	if touch_input != null and touch_input.vector.length() > 0.12:
		move_x = clampf(move_x + touch_input.vector.x, -1.0, 1.0)
		move_y = clampf(move_y + touch_input.vector.y, -1.0, 1.0)

	if absf(move_x) > 0.15 and _dash_timer <= 0.0 and _wall_jump_lock <= 0.0:
		facing = 1 if move_x > 0.0 else -1

	var heal_pressed := Input.is_action_just_pressed("heal") or _touch_heal_queued
	_touch_heal_queued = false
	if heal_pressed and is_on_floor() and hp < max_hp and soul >= HEAL_COST and _healing_timer <= 0.0 and _dash_timer <= 0.0:
		_healing_timer = 0.58
		GameAudio.play(&"heal")
		if vfx != null:
			vfx.spawn_ring(global_position + Vector2(0, -30), 46.0, 10.0, Color("#a2ecff"), 4.0, 0.45)

	if _healing_timer > 0.0:
		if absf(move_x) > 0.45 or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("dash"):
			_healing_timer = 0.0
		else:
			velocity.x = move_toward(velocity.x, 0.0, friction * delta)
			velocity.y = minf(velocity.y + gravity_force * delta, 900.0)
			move_and_slide()
			_healing_timer -= delta
			if _healing_timer <= 0.0 and hp < max_hp and spend_soul(HEAL_COST):
				hp = mini(max_hp, hp + 1)
				health_changed.emit(hp, max_hp)
				if vfx != null:
					vfx.spawn_ring(global_position + Vector2(0, -32), 10.0, 74.0, Color("#d4f7ff"), 6.0, 0.30)
					vfx.spawn_burst(global_position + Vector2(0, -32), Color("#b4f0ff"), 16, 170.0, -90.0)
					vfx.spawn_callout(global_position + Vector2(0, -72), "+1 MASK", Color("#b8f4ff"))
			_update_visuals()
			return

	var parry_pressed := Input.is_action_just_pressed("parry") or _touch_parry_queued
	_touch_parry_queued = false
	if parry_pressed and _parry_cooldown <= 0.0 and _dash_timer <= 0.0 and not _diving:
		var store := get_node_or_null("/root/TuningStore")
		var base_win: float = float(store.get_value("parry_window")) if store != null else 0.24
		var mult := 1.4 if CHARMS.has_charm(equipped_charms, "parry_crest") else 1.0
		_parry_active_timer = base_win * mult
		_parry_cooldown = 0.52
		GameAudio.play(&"slash")
		if vfx != null:
			vfx.spawn_ring(global_position + Vector2(facing * 12, -30), 26.0, 44.0, Color("#cceeff"), 3.0, _parry_active_timer)

	var dash_pressed := Input.is_action_just_pressed("dash") or _touch_dash_queued
	_touch_dash_queued = false
	if dash_pressed and _dash_cooldown <= 0.0 and (is_on_floor() or _air_dash_ready or _wall_slide_dir != 0):
		var store := get_node_or_null("/root/TuningStore")
		var d_speed: float = float(store.get_value("dash_speed")) if store != null else 860.0
		var d_cd: float = float(store.get_value("dash_cooldown")) if store != null else 0.55
		var shadow := CHARMS.has_charm(equipped_charms, "shadowstep")
		if shadow:
			d_cd *= 0.65
		_dash_dir = -_wall_slide_dir if (_wall_slide_dir != 0 and not is_on_floor()) else facing
		facing = _dash_dir
		_dash_timer = 0.24 if shadow else 0.19
		_dash_cooldown = d_cd
		if not is_on_floor():
			_air_dash_ready = false
		_diving = false
		velocity = Vector2(_dash_dir * d_speed, 0.0)
		GameAudio.play(&"dash")
		if vfx != null:
			vfx.spawn_burst(global_position + Vector2(0, -28), Color("#7cc4f5"), 10, 180.0, 40.0)

	if _diving:
		velocity.x = move_toward(velocity.x, 0.0, 2200.0 * delta)
		velocity.y = 1150.0
		_ghost_accum += delta
		if _ghost_accum >= 0.035:
			_ghost_accum = 0.0
			if vfx != null:
				vfx.spawn_ghost(TEX_JUMP, global_position, sprite.scale, facing < 0, Color(0.55, 0.88, 1.0, 0.6))
		move_and_slide()
		if is_on_floor():
			_diving = false
			_dive_invuln = 0.28
			GameAudio.play(&"break_wall")
			if vfx != null:
				vfx.trigger_hitstop(0.07)
				vfx.trigger_shake(12.0)
				vfx.trigger_flash(Color("#9eeeff"), 0.25)
				vfx.spawn_soul_pillar(global_position + Vector2(-46, 0), 54.0, 170.0)
				vfx.spawn_soul_pillar(global_position + Vector2(46, 0), 54.0, 170.0)
				vfx.spawn_ring(global_position + Vector2(0, -10), 20.0, 155.0, Color("#a6efff"), 7.0, 0.32)
				vfx.spawn_burst(global_position, Color("#b8f4ff"), 24, 340.0, 520.0)
			dive_impacted.emit(global_position, 4)
		_update_visuals()
		return

	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		velocity.y = 0.0
		_ghost_accum += delta
		if _ghost_accum >= 0.04:
			_ghost_accum = 0.0
			if vfx != null:
				vfx.spawn_ghost(TEX_RUN, global_position, sprite.scale, facing < 0, Color(0.28, 0.56, 0.90, 0.55))
		move_and_slide()
		if _dash_timer <= 0.0:
			velocity.x = clampf(velocity.x, -move_speed, move_speed)
		_update_visuals()
		return

	var on_floor := is_on_floor()
	if on_floor:
		if not _was_on_floor and velocity.y >= 0.0:
			GameAudio.play(&"land")
			if vfx != null:
				vfx.spawn_burst(global_position, Color("#8aa4be"), 5, 110.0, 260.0)
		_coyote_timer = coyote_limit
		_air_dash_ready = true
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_was_on_floor = on_floor

	_wall_slide_dir = 0
	if not on_floor and is_on_wall():
		var wn := get_wall_normal()
		if absf(wn.x) > 0.7:
			var wall_side := -1 if wn.x > 0.0 else 1
			if move_x * float(wall_side) > 0.1 or velocity.y > 0.0:
				_wall_slide_dir = wall_side
				_air_dash_ready = true

	var jump_just := Input.is_action_just_pressed("jump") or _touch_jump_queued
	_touch_jump_queued = false
	if jump_just:
		_jump_buffer_timer = jump_buffer_limit
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	if _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			velocity.y = -jump_power
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			GameAudio.play(&"jump")
			if vfx != null:
				vfx.spawn_burst(global_position, Color("#98b2cc"), 6, 130.0, 320.0)
		elif _wall_slide_dir != 0:
			velocity.y = -jump_power * 0.94
			velocity.x = -float(_wall_slide_dir) * move_speed * 1.12
			facing = -_wall_slide_dir
			_wall_jump_lock = 0.13
			_jump_buffer_timer = 0.0
			GameAudio.play(&"jump")
			if vfx != null:
				vfx.spawn_burst(global_position + Vector2(float(_wall_slide_dir) * 14.0, -28), Color("#b4d0eb"), 8, 160.0, 260.0)

	if Input.is_action_just_released("jump") and velocity.y < -jump_release_speed:
		velocity.y = -jump_release_speed

	if _wall_jump_lock <= 0.0:
		if absf(move_x) > 0.08:
			var accel := acceleration if on_floor else acceleration * 0.78
			velocity.x = move_toward(velocity.x, move_x * move_speed, accel * delta)
		else:
			var fric := friction if on_floor else friction * 0.52
			velocity.x = move_toward(velocity.x, 0.0, fric * delta)

	var max_fall := 185.0 if (_wall_slide_dir != 0 and velocity.y > 0.0) else 980.0
	velocity.y = minf(velocity.y + gravity_force * delta, max_fall)

	var spell_pressed := Input.is_action_just_pressed("spell") or _touch_spell_queued
	_touch_spell_queued = false
	if spell_pressed:
		var store := get_node_or_null("/root/TuningStore")
		var bolt_cost := int(store.get_value("spell_cost")) if store != null else 25
		if not on_floor and move_y > 0.45 and spend_soul(DIVE_COST):
			_diving = true
			_dive_invuln = 0.55
			velocity = Vector2(0.0, 960.0)
			GameAudio.play(&"spell")
		elif spend_soul(bolt_cost):
			GameAudio.play(&"spell")
			if vfx != null:
				vfx.trigger_shake(4.0)
				vfx.spawn_burst(global_position + Vector2(facing * 26, -32), Color("#92e6ff"), 10, 200.0, 40.0)
			soul_bolt_fired.emit(global_position + Vector2(facing * 28, -32), facing, 3)

	var charge_threshold := 0.46 if CHARMS.has_charm(equipped_charms, "quick_slash") else 0.65
	if Input.is_action_pressed("attack"):
		_charge_hold_time += delta
		if _charge_hold_time >= charge_threshold and not _charge_ready:
			_charge_ready = true
			GameAudio.play(&"heal")
			if vfx != null:
				vfx.spawn_ring(global_position + Vector2(0, -30), 38.0, 12.0, Color("#a2f0ff"), 4.0, 0.22)
	elif Input.is_action_just_released("attack") and _charge_ready:
		_perform_slash(move_y, true)
		_charge_hold_time = 0.0
		_charge_ready = false
	else:
		_charge_hold_time = 0.0
		_charge_ready = false

	var slash_pressed := Input.is_action_just_pressed("attack") or _touch_slash_queued
	_touch_slash_queued = false
	if slash_pressed and _attack_cooldown <= 0.0:
		_perform_slash(move_y, false)

	move_and_slide()
	_update_visuals()


func _perform_slash(move_y: float, charged: bool) -> void:
	var store := get_node_or_null("/root/TuningStore")
	var base_cd: float = float(store.get_value("attack_cooldown")) if store != null else 0.24
	if CHARMS.has_charm(equipped_charms, "quick_slash"):
		base_cd *= 0.65
	_attack_cooldown = base_cd
	_slash_anim_timer = 0.16 if not charged else 0.24

	var dir := Vector2(float(facing), 0.0)
	if move_y < -0.45:
		dir = Vector2(0.0, -1.0)
	elif move_y > 0.45 and not is_on_floor():
		dir = Vector2(0.0, 1.0)

	var reach_mult := 1.35 if CHARMS.has_charm(equipped_charms, "longblade") else 1.0
	if charged:
		reach_mult *= 1.35
	var dmg := 3 if charged else 1

	var center := global_position + Vector2(0, -30)
	var hitbox := Rect2()
	var arc_angle := 0.0 if facing > 0 else PI
	var arc_radius := 64.0 * reach_mult
	if dir.y < -0.5:
		arc_angle = -PI * 0.5
		hitbox = Rect2(center.x - 46.0 * reach_mult, center.y - 86.0 * reach_mult, 92.0 * reach_mult, 84.0 * reach_mult)
	elif dir.y > 0.5:
		arc_angle = PI * 0.5
		hitbox = Rect2(center.x - 46.0 * reach_mult, center.y + 4.0, 92.0 * reach_mult, 88.0 * reach_mult)
	else:
		var hw := 88.0 * reach_mult
		var hh := 70.0 * reach_mult
		var sx := center.x + (4.0 if facing > 0 else -hw - 4.0)
		hitbox = Rect2(sx, center.y - hh * 0.55, hw, hh)

	GameAudio.play(&"spell" if charged else &"slash")
	if vfx != null:
		vfx.spawn_slash_arc(center + dir * 16.0, arc_angle, arc_radius, Color("#8eeeff") if charged else Color("#eef7ff"), charged)
		if charged:
			vfx.trigger_shake(5.5)
	slash_performed.emit(hitbox, dir, dmg, charged)


func _update_visuals() -> void:
	sprite.flip_h = facing < 0
	var bob := 0.0
	if _slash_anim_timer > 0.0:
		sprite.texture = TEX_SLASH
	elif not is_on_floor():
		sprite.texture = TEX_JUMP
	elif absf(velocity.x) > 35.0:
		sprite.texture = TEX_RUN
		bob = absf(sin(_anim_t * 14.0)) * -4.0
	else:
		sprite.texture = TEX_IDLE
		bob = sin(_anim_t * 3.0) * -2.0

	sprite.position = Vector2(0, -37.0 + bob)
	var col := Color.WHITE
	if _hurt_flash > 0.0:
		col = Color(1.0, 0.45, 0.52, 1.0)
	elif _invuln_timer > 0.0 and int(floor(_anim_t * 18.0)) % 2 == 0:
		col = Color(0.75, 0.90, 1.0, 0.55)
	elif _parry_active_timer > 0.0:
		col = Color(0.85, 0.98, 1.0, 1.0)
	sprite.modulate = col
	aura_node.queue_redraw()


func _draw_aura() -> void:
	var c := Vector2(0, -32)
	if _parry_active_timer > 0.0:
		aura_node.draw_arc(c, 36.0, 0.0, TAU, 32, Color(0.76, 0.96, 1.0, 0.85), 3.5, true)
		aura_node.draw_circle(c, 34.0, Color(0.55, 0.88, 1.0, 0.16))
	if _charge_ready:
		var pulse := 28.0 + sin(_anim_t * 16.0) * 4.0
		aura_node.draw_arc(c, pulse, 0.0, TAU, 28, Color(0.48, 0.92, 1.0, 0.9), 3.0, true)
	elif _charge_hold_time > 0.16:
		var pct := clampf(_charge_hold_time / 0.65, 0.0, 1.0)
		aura_node.draw_arc(c, 30.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 24, Color(0.55, 0.85, 1.0, 0.65), 2.5, true)
	if _healing_timer > 0.0:
		aura_node.draw_circle(c, 34.0, Color(0.65, 0.95, 1.0, 0.24))
		aura_node.draw_arc(c, 36.0, 0.0, TAU, 28, Color(0.85, 0.98, 1.0, 0.85), 2.5, true)
