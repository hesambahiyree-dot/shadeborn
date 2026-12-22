extends Node2D
## THE SOVEREIGN OF ASH — Multi-Phase Gothic Cathedral Boss.
## Phase 1 (100%..50% HP): Ashen Dash Cleave (parryable -> Stagger!), Cathedral Leap Slam, Soul Blade Volley.
## Phase 2 (50%..0% HP — AWAKENED): Transforms sprite, faster combo cadences, + Rising Abyssal Spires!

signal boss_activated
signal boss_hp_changed(hp: int, max_hp: int, phase: int)
signal boss_defeated(pos: Vector2)
signal projectile_spawned(pos: Vector2, vel: Vector2, color: Color)

const TEX_PHASE1 := preload("res://assets/shadeborn/boss_warden.png")
const TEX_PHASE2 := preload("res://assets/shadeborn/boss_warden_phase2.png")

const MAX_HP := 36
const PHASE2_THRESHOLD := 18
const FLOOR_Y := 620.0
const ARENA_MIN_X := 4290.0
const ARENA_MAX_X := 5660.0

var hp := MAX_HP
var phase := 1
var active := false
var defeated := false
var facing := -1
var home_pos := Vector2(5220, FLOOR_Y)

var _state := "dormant" # dormant, intro, idle, dash_windup, dash_strike, leap_up, leap_slam, volley_windup, spires_windup, stagger, phase_shift
var _timer := 0.0
var _vel := Vector2.ZERO
var _hurt_flash := 0.0
var _anim_t := 0.0
var _stagger_damage_accum := 0
var _pattern_idx := 0
var _struck_player := false
var _spire_xs: Array[float] = []

var sprite: Sprite2D
var fx_node: Node2D
var vfx: Node = null


func setup(pos: Vector2, effects: Node) -> void:
	home_pos = pos
	global_position = pos
	vfx = effects


func _ready() -> void:
	z_index = 14
	sprite = Sprite2D.new()
	sprite.texture = TEX_PHASE1
	# 512px tall boss scaled to ~138px imposing gothic silhouette, feet on y=0
	sprite.scale = Vector2(0.275, 0.275)
	sprite.position = Vector2(0, -68)
	add_child(sprite)

	fx_node = Node2D.new()
	fx_node.draw.connect(_draw_fx)
	add_child(fx_node)


func reset_boss() -> void:
	hp = MAX_HP
	phase = 1
	active = false
	defeated = false
	facing = -1
	global_position = home_pos
	_vel = Vector2.ZERO
	_state = "dormant"
	_timer = 0.0
	_stagger_damage_accum = 0
	_pattern_idx = 0
	_spire_xs.clear()
	visible = true
	if sprite != null:
		sprite.texture = TEX_PHASE1
		sprite.modulate = Color.WHITE
	boss_hp_changed.emit(hp, MAX_HP, phase)


func activate() -> void:
	if active or defeated:
		return
	active = true
	_state = "intro"
	_timer = 0.95
	GameAudio.play(&"boss_roar")
	if vfx != null:
		vfx.trigger_shake(12.0)
		vfx.spawn_ring(global_position + Vector2(0, -66), 24.0, 210.0, Color("#b8d4ff"), 6.0, 0.55)
	boss_activated.emit()
	boss_hp_changed.emit(hp, MAX_HP, phase)


func get_hurtbox() -> Rect2:
	return Rect2(global_position.x - 42.0, global_position.y - 126.0, 84.0, 126.0)


func trigger_parry_stagger() -> void:
	if defeated or _state == "phase_shift":
		return
	_state = "stagger"
	_timer = 1.85
	_vel = Vector2(-float(facing) * 140.0, 0.0)
	_stagger_damage_accum = 0
	if vfx != null:
		vfx.spawn_callout(global_position + Vector2(0, -148), I18n.t("hud.stagger_callout"), Color("#f4d078"))
		vfx.spawn_ring(global_position + Vector2(0, -64), 22.0, 128.0, Color("#f4d078"), 6.0, 0.34)


func take_damage(amount: int, from_pos: Vector2) -> StringName:
	if defeated or not active or _state == "phase_shift":
		return &"ignored"
	var dmg := roundi(float(amount) * 1.5) if _state == "stagger" else amount
	hp = maxi(0, hp - dmg)
	_hurt_flash = 0.16
	_stagger_damage_accum += dmg
	GameAudio.play(&"hit")
	if vfx != null:
		vfx.trigger_hitstop(0.042 if dmg == 1 else 0.07)
		vfx.trigger_shake(5.0 if dmg == 1 else 8.5)
		vfx.spawn_burst(global_position + Vector2(0, -66), Color("#b4ecff") if phase == 2 else Color("#e6d8c0"), 14, 280.0, 320.0)
	boss_hp_changed.emit(hp, MAX_HP, phase)

	if hp <= 0:
		defeated = true
		active = false
		visible = false
		GameAudio.play(&"boss_roar")
		GameAudio.play(&"stage_clear")
		if vfx != null:
			vfx.trigger_hitstop(0.14)
			vfx.trigger_shake(16.0)
			vfx.trigger_flash(Color("#d8f6ff"), 0.5)
			vfx.spawn_ring(global_position + Vector2(0, -64), 20.0, 290.0, Color("#a4ecff"), 9.0, 0.65)
			vfx.spawn_burst(global_position + Vector2(0, -64), Color("#c2f4ff"), 44, 420.0, 240.0)
		boss_defeated.emit(global_position)
		return &"killed"

	if phase == 1 and hp <= PHASE2_THRESHOLD:
		phase = 2
		_state = "phase_shift"
		_timer = 1.15
		_vel = Vector2.ZERO
		_spire_xs.clear()
		sprite.texture = TEX_PHASE2
		GameAudio.play(&"boss_roar")
		if vfx != null:
			vfx.trigger_hitstop(0.10)
			vfx.trigger_shake(14.0)
			vfx.trigger_flash(Color("#9ae6ff"), 0.42)
			vfx.spawn_ring(global_position + Vector2(0, -64), 16.0, 240.0, Color("#7ae2ff"), 8.0, 0.55)
			vfx.spawn_callout(global_position + Vector2(0, -155), "AWAKENED!", Color("#98eeff"))
		boss_hp_changed.emit(hp, MAX_HP, phase)
		return &"phase2"

	if _stagger_damage_accum >= 10 and _state != "stagger":
		trigger_parry_stagger()
	return &"hit"


func step_boss(delta: float, player: Node2D) -> void:
	if defeated or player == null:
		return
	if vfx != null and vfx.hitstop_timer > 0.0:
		return

	_anim_t += delta
	_hurt_flash = maxf(0.0, _hurt_flash - delta)

	if not active:
		_update_visuals()
		return

	var to_p := player.global_position - global_position

	match _state:
		"intro", "phase_shift":
			_timer -= delta
			global_position.y = move_toward(global_position.y, FLOOR_Y, 600.0 * delta)
			if _timer <= 0.0:
				_state = "idle"
				_timer = 0.55 if phase == 1 else 0.35

		"stagger":
			_timer -= delta
			global_position.x = clampf(global_position.x + _vel.x * delta, ARENA_MIN_X, ARENA_MAX_X)
			_vel.x = move_toward(_vel.x, 0.0, 480.0 * delta)
			global_position.y = move_toward(global_position.y, FLOOR_Y, 900.0 * delta)
			if _timer <= 0.0:
				_state = "idle"
				_timer = 0.35

		"idle":
			facing = 1 if to_p.x >= 0.0 else -1
			# Stalking gothic glide toward comfortable combat spacing
			var walk_spd := 145.0 if phase == 1 else 195.0
			if absf(to_p.x) > 190.0:
				global_position.x = clampf(global_position.x + float(facing) * walk_spd * delta, ARENA_MIN_X, ARENA_MAX_X)
			_timer -= delta
			if _timer <= 0.0:
				_pick_next_attack(player)

		"dash_windup":
			_timer -= delta
			if _timer <= 0.0:
				_state = "dash_strike"
				_timer = 0.36
				_struck_player = false
				_vel.x = float(facing) * (820.0 if phase == 1 else 980.0)
				GameAudio.play(&"dash")
				GameAudio.play(&"slash")
				if vfx != null:
					vfx.spawn_slash_arc(global_position + Vector2(facing * 44, -64), 0.0 if facing > 0 else PI, 96.0, Color("#98eeff") if phase == 2 else Color("#ff98a8"), true)

		"dash_strike":
			global_position.x = clampf(global_position.x + _vel.x * delta, ARENA_MIN_X, ARENA_MAX_X)
			_vel.x = move_toward(_vel.x, 0.0, 900.0 * delta)
			if vfx != null and int(floor(_anim_t * 30.0)) % 2 == 0:
				vfx.spawn_ghost(sprite.texture, global_position, sprite.scale, facing < 0, Color(0.45, 0.78, 1.0, 0.35) if phase == 2 else Color(0.85, 0.45, 0.55, 0.32))
			if not _struck_player:
				var strike_rect := Rect2(global_position.x + (0.0 if facing > 0 else -118.0), global_position.y - 110.0, 118.0, 110.0)
				var p_rect := Rect2(player.global_position.x - 16, player.global_position.y - 54, 32, 54)
				if strike_rect.intersects(p_rect):
					_struck_player = true
					var res: StringName = player.try_receive_hit(1, global_position, true)
					if res == &"parried":
						trigger_parry_stagger()
						return
			_timer -= delta
			if _timer <= 0.0:
				_state = "idle"
				_timer = 0.72 if phase == 1 else 0.48

		"leap_up":
			_vel.y += 1750.0 * delta
			global_position += _vel * delta
			global_position.x = clampf(global_position.x, ARENA_MIN_X, ARENA_MAX_X)
			if _vel.y > 0.0 and global_position.y < FLOOR_Y - 120.0:
				_state = "leap_slam"
				_vel = Vector2(0.0, 1080.0)
				_struck_player = false

		"leap_slam":
			global_position += _vel * delta
			if global_position.y >= FLOOR_Y:
				global_position.y = FLOOR_Y
				_vel = Vector2.ZERO
				GameAudio.play(&"break_wall")
				if vfx != null:
					vfx.trigger_shake(12.0)
					vfx.spawn_ring(global_position + Vector2(0, -10), 22.0, 195.0, Color("#8ce8ff") if phase == 2 else Color("#e6be7e"), 7.0, 0.34)
					vfx.spawn_burst(global_position, Color("#d4e4f7"), 22, 320.0, 480.0)
				# Twin ground shockwave projectiles (jump or dash over, or parry!)
				var wave_spd := 430.0 if phase == 1 else 540.0
				var wave_col := Color("#88ebff") if phase == 2 else Color("#f2bc7c")
				projectile_spawned.emit(global_position + Vector2(-32, -22), Vector2(-wave_spd, 0.0), wave_col)
				projectile_spawned.emit(global_position + Vector2(32, -22), Vector2(wave_spd, 0.0), wave_col)
				_state = "idle"
				_timer = 0.85 if phase == 1 else 0.56

		"volley_windup":
			_timer -= delta
			if _timer <= 0.0:
				var count := 3 if phase == 1 else 5
				var spread := 0.24
				var base_ang := (player.global_position + Vector2(0, -32) - (global_position + Vector2(0, -76))).angle()
				var col := Color("#96f0ff") if phase == 2 else Color("#ff98a8")
				for i in count:
					var offset := (float(i) - float(count - 1) * 0.5) * spread
					var ang := base_ang + offset
					projectile_spawned.emit(global_position + Vector2(facing * 32, -76), Vector2(cos(ang), sin(ang)) * (370.0 if phase == 1 else 440.0), col)
				GameAudio.play(&"spell")
				_state = "idle"
				_timer = 0.90 if phase == 1 else 0.62

		"spires_windup":
			_timer -= delta
			if _timer <= 0.0:
				GameAudio.play(&"break_wall")
				if vfx != null:
					vfx.trigger_shake(11.0)
				for sx in _spire_xs:
					if vfx != null:
						vfx.spawn_soul_pillar(Vector2(sx, FLOOR_Y), 68.0, 560.0, Color("#7ee8ff"), 0.42)
					if absf(player.global_position.x - sx) < 38.0:
						player.try_receive_hit(1, Vector2(sx, FLOOR_Y), true)
				_spire_xs.clear()
				_state = "idle"
				_timer = 0.68

	# Passive body touch check
	if _state not in ["stagger", "intro", "phase_shift"] and player.has_method("try_receive_hit"):
		var p_rect := Rect2(player.global_position.x - 14, player.global_position.y - 50, 28, 50)
		if get_hurtbox().grow(-12.0).intersects(p_rect):
			var res: StringName = player.try_receive_hit(1, global_position, true)
			if res == &"parried":
				trigger_parry_stagger()

	_update_visuals()


func _pick_next_attack(player: Node2D) -> void:
	facing = 1 if player.global_position.x >= global_position.x else -1
	var choices := ["dash", "leap", "volley"]
	if phase == 2:
		choices.append("spires")
	var pick: String = choices[_pattern_idx % choices.size()]
	_pattern_idx += 1

	match pick:
		"dash":
			_state = "dash_windup"
			_timer = 0.50 if phase == 1 else 0.36
		"leap":
			_state = "leap_up"
			var target_x := clampf(player.global_position.x, ARENA_MIN_X + 60.0, ARENA_MAX_X - 60.0)
			_vel = Vector2((target_x - global_position.x) * 1.45, -860.0)
			GameAudio.play(&"jump")
		"volley":
			_state = "volley_windup"
			_timer = 0.48 if phase == 1 else 0.36
		"spires":
			_state = "spires_windup"
			_timer = 0.72
			_spire_xs.clear()
			var px := clampf(player.global_position.x, ARENA_MIN_X + 80.0, ARENA_MAX_X - 80.0)
			_spire_xs.append(px)
			_spire_xs.append(clampf(px - 240.0, ARENA_MIN_X + 40.0, ARENA_MAX_X - 40.0))
			_spire_xs.append(clampf(px + 240.0, ARENA_MIN_X + 40.0, ARENA_MAX_X - 40.0))
			_spire_xs.append(clampf(px + (480.0 if px < 4950.0 else -480.0), ARENA_MIN_X + 40.0, ARENA_MAX_X - 40.0))


func _update_visuals() -> void:
	sprite.flip_h = facing < 0
	var bob := sin(_anim_t * 3.5) * 3.0 if _state in ["dormant", "idle"] else 0.0
	sprite.position = Vector2(0, -68.0 + bob)
	if _hurt_flash > 0.0:
		sprite.modulate = Color(1.7, 1.7, 1.9, 1.0)
	elif _state == "stagger":
		sprite.modulate = Color(1.0, 0.86, 0.54, 0.92)
	elif _state == "dash_windup":
		sprite.modulate = Color(1.3, 0.85, 0.92, 1.0)
	else:
		sprite.modulate = Color.WHITE
	fx_node.queue_redraw()


func _draw_fx() -> void:
	if defeated:
		return
	if _state == "dash_windup":
		var g := Vector2(facing * 38.0, -76.0)
		var pulse := 16.0 + sin(_anim_t * 34.0) * 5.0
		fx_node.draw_circle(g, pulse * 1.5, Color(1.0, 0.48, 0.60, 0.28))
		fx_node.draw_line(g + Vector2(-pulse, 0), g + Vector2(pulse, 0), Color("#ffe4ea"), 3.5)
		fx_node.draw_line(g + Vector2(0, -pulse), g + Vector2(0, pulse), Color("#ffe4ea"), 3.5)
	elif _state == "stagger":
		for k in 4:
			var ang := _anim_t * 5.5 + float(k) * (PI * 0.5)
			fx_node.draw_circle(Vector2(cos(ang) * 34.0, -138.0 + sin(ang) * 8.0), 4.5, Color("#f4d078"))
	elif _state == "spires_windup":
		# Clear vertical warning beams on the arena floor before Soul Spires erupt!
		for sx in _spire_xs:
			var lx := sx - global_position.x
			var ly := FLOOR_Y - global_position.y
			fx_node.draw_rect(Rect2(lx - 32.0, ly - 560.0, 64.0, 560.0), Color(0.45, 0.90, 1.0, 0.14 + 0.08 * sin(_anim_t * 28.0)))
			fx_node.draw_line(Vector2(lx - 32.0, ly), Vector2(lx + 32.0, ly), Color("#98f2ff"), 4.0)
