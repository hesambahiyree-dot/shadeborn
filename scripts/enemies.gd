extends Node2D
## Shadeborn Enemy Archetypes:
## - crawler (Ashen Husk): patrol + telegraph lunge
## - mantis (Spire Mantis): agile gleaming slash-dash (parry to stagger!)
## - wisp (Soul Wisp): hovering spirit firing parryable Soul Orbs
## - sentinel (Obsidian Sentinel): frontal shield (dash behind, pogo over, or parry heavy cleave!)

signal enemy_killed(enemy: Node2D, reward: int, pos: Vector2)
signal projectile_spawned(pos: Vector2, vel: Vector2, color: Color)

const TEX_CRAWLER := preload("res://assets/shadeborn/enemy_crawler.png")
const TEX_MANTIS := preload("res://assets/shadeborn/enemy_mantis.png")
const TEX_WISP := preload("res://assets/shadeborn/enemy_wisp.png")
const TEX_SENTINEL := preload("res://assets/shadeborn/enemy_sentinel.png")

var enemy_id := ""
var kind := "crawler"
var home_pos := Vector2.ZERO
var patrol_min := 0.0
var patrol_max := 200.0

var max_hp := 3
var hp := 3
var reward := 20
var alive := true
var facing := -1
var vel := Vector2.ZERO
var body_size := Vector2(44, 58)

var _state := "patrol" # patrol, windup, strike, recover, stagger
var _state_timer := 0.0
var _cooldown := 0.0
var _hurt_flash := 0.0
var _anim_t := 0.0
var _struck_player_this_swing := false

var sprite: Sprite2D
var fx_node: Node2D
var vfx: Node = null


func setup(data: Dictionary, effects: Node) -> void:
	enemy_id = str(data.get("id", "enemy"))
	kind = str(data.get("kind", "crawler"))
	home_pos = data.get("pos", Vector2.ZERO)
	global_position = home_pos
	patrol_min = float(data.get("patrol_min", home_pos.x - 140.0))
	patrol_max = float(data.get("patrol_max", home_pos.x + 140.0))
	vfx = effects
	_configure_kind()


func _configure_kind() -> void:
	match kind:
		"crawler":
			max_hp = 3
			reward = 20
			body_size = Vector2(48, 52)
		"mantis":
			max_hp = 5
			reward = 40
			body_size = Vector2(46, 68)
		"wisp":
			max_hp = 3
			reward = 30
			body_size = Vector2(46, 52)
		"sentinel":
			max_hp = 8
			reward = 75
			body_size = Vector2(58, 80)
	hp = max_hp


func _ready() -> void:
	z_index = 12
	sprite = Sprite2D.new()
	match kind:
		"crawler":
			sprite.texture = TEX_CRAWLER
			sprite.scale = Vector2(0.165, 0.165)
			sprite.position = Vector2(0, -30)
		"mantis":
			sprite.texture = TEX_MANTIS
			sprite.scale = Vector2(0.205, 0.205)
			sprite.position = Vector2(0, -38)
		"wisp":
			sprite.texture = TEX_WISP
			sprite.scale = Vector2(0.175, 0.175)
			sprite.position = Vector2(0, -28)
		"sentinel":
			sprite.texture = TEX_SENTINEL
			sprite.scale = Vector2(0.235, 0.235)
			sprite.position = Vector2(0, -44)
	add_child(sprite)

	fx_node = Node2D.new()
	fx_node.draw.connect(_draw_fx)
	add_child(fx_node)


func get_hurtbox() -> Rect2:
	return Rect2(global_position.x - body_size.x * 0.5, global_position.y - body_size.y, body_size.x, body_size.y)


func get_strike_hitbox() -> Rect2:
	if _state != "strike":
		return Rect2()
	var w := 64.0 if kind == "sentinel" else 52.0
	var sx := global_position.x + (4.0 if facing > 0 else -w - 4.0)
	return Rect2(sx, global_position.y - body_size.y, w, body_size.y)


func respawn() -> void:
	alive = true
	visible = true
	hp = max_hp
	global_position = home_pos
	vel = Vector2.ZERO
	_state = "patrol"
	_state_timer = 0.0
	_cooldown = 0.5
	_hurt_flash = 0.0


func trigger_parry_stagger() -> void:
	if not alive:
		return
	_state = "stagger"
	_state_timer = 1.65
	vel.x = -float(facing) * 160.0
	if vfx != null:
		vfx.spawn_callout(global_position + Vector2(0, -body_size.y - 20.0), I18n.t("hud.stagger_callout"), Color("#f2d084"))
		vfx.spawn_ring(global_position + Vector2(0, -body_size.y * 0.5), 16.0, 74.0, Color("#f2d084"), 4.0, 0.30)


func take_damage(amount: int, from_pos: Vector2, is_spell: bool = false, is_pogo: bool = false) -> StringName:
	if not alive:
		return &"dead"
	# Obsidian Sentinel blocks non-spell frontal nail hits unless staggered or hit from above/behind!
	if kind == "sentinel" and not is_spell and not is_pogo and _state != "stagger":
		var attack_from_front := (from_pos.x - global_position.x) * float(facing) > 0.0
		if attack_from_front:
			GameAudio.play(&"parry")
			if vfx != null:
				vfx.spawn_burst(global_position + Vector2(facing * 26, -38), Color("#d6e8ff"), 10, 220.0, 220.0)
				vfx.spawn_callout(global_position + Vector2(0, -94), "SHIELDED", Color("#a2b8d0"))
			return &"blocked"

	var final_dmg := amount * 2 if _state == "stagger" else amount
	hp -= final_dmg
	_hurt_flash = 0.18
	var push := 1.0 if global_position.x >= from_pos.x else -1.0
	vel.x = push * (130.0 if kind == "sentinel" else 220.0)
	GameAudio.play(&"hit")
	if vfx != null:
		vfx.trigger_hitstop(0.038 if final_dmg == 1 else 0.06)
		vfx.trigger_shake(4.0 if final_dmg == 1 else 7.0)
		vfx.spawn_burst(global_position + Vector2(0, -body_size.y * 0.5), Color("#bceeff"), 12, 240.0, 320.0)
	if hp <= 0:
		alive = false
		visible = false
		if vfx != null:
			vfx.spawn_burst(global_position + Vector2(0, -body_size.y * 0.5), Color("#90d8f8"), 20, 290.0, 360.0)
			vfx.spawn_ring(global_position + Vector2(0, -body_size.y * 0.5), 10.0, 72.0, Color("#a2e6ff"), 4.0, 0.28)
		enemy_killed.emit(self, reward, global_position + Vector2(0, -30))
		return &"killed"
	return &"hit"


func step_ai(delta: float, player: Node2D) -> void:
	if not alive or player == null:
		return
	if vfx != null and vfx.hitstop_timer > 0.0:
		return

	_anim_t += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)

	var store := get_node_or_null("/root/TuningStore")
	var spd_scale: float = float(store.get_value("enemy_speed")) if store != null else 1.0
	var to_player := player.global_position - global_position
	var dist := to_player.length()

	# Skip heavy AI if far off-screen
	if dist > 1250.0:
		return

	match _state:
		"stagger":
			_state_timer -= delta
			vel.x = move_toward(vel.x, 0.0, 520.0 * delta)
			global_position.x = clampf(global_position.x + vel.x * delta, patrol_min, patrol_max)
			if _state_timer <= 0.0:
				_state = "patrol"
				_cooldown = 0.6

		"patrol":
			if kind == "wisp":
				var patrol_spd := 95.0 * spd_scale
				global_position.x += float(facing) * patrol_spd * delta
				global_position.y = home_pos.y + sin(_anim_t * 2.4) * 28.0
				if global_position.x <= patrol_min:
					facing = 1
				elif global_position.x >= patrol_max:
					facing = -1
				if dist < 440.0 and _cooldown <= 0.0:
					facing = 1 if to_player.x >= 0.0 else -1
					_state = "windup"
					_state_timer = 0.52
			else:
				var base_spd := 88.0 if kind == "crawler" else (140.0 if kind == "mantis" else 68.0)
				vel.x = move_toward(vel.x, float(facing) * base_spd * spd_scale, 460.0 * delta)
				global_position.x += vel.x * delta
				if global_position.x <= patrol_min:
					global_position.x = patrol_min
					facing = 1
				elif global_position.x >= patrol_max:
					global_position.x = patrol_max
					facing = -1

				var aggro_range := 210.0 if kind == "crawler" else (310.0 if kind == "mantis" else 240.0)
				if absf(to_player.x) < aggro_range and absf(to_player.y) < 110.0 and _cooldown <= 0.0:
					facing = 1 if to_player.x >= 0.0 else -1
					_state = "windup"
					_state_timer = 0.42 if kind == "crawler" else (0.38 if kind == "mantis" else 0.55)
					_struck_player_this_swing = false

		"windup":
			vel.x = move_toward(vel.x, 0.0, 900.0 * delta)
			global_position.x = clampf(global_position.x + vel.x * delta, patrol_min, patrol_max)
			_state_timer -= delta
			if _state_timer <= 0.0:
				if kind == "wisp":
					var aim := (player.global_position + Vector2(0, -28) - (global_position + Vector2(0, -28))).normalized()
					projectile_spawned.emit(global_position + Vector2(0, -28), aim * 320.0 * spd_scale, Color("#8ce8ff"))
					GameAudio.play(&"spell")
					_state = "recover"
					_state_timer = 0.55
					_cooldown = 1.85
				else:
					_state = "strike"
					_state_timer = 0.24 if kind != "mantis" else 0.28
					var lunge := 290.0 if kind == "crawler" else (510.0 if kind == "mantis" else 220.0)
					vel.x = float(facing) * lunge * spd_scale
					GameAudio.play(&"slash")
					if vfx != null:
						vfx.spawn_slash_arc(
							global_position + Vector2(facing * 26.0, -body_size.y * 0.5),
							0.0 if facing > 0 else PI,
							54.0 if kind == "sentinel" else 42.0,
							Color("#ff8e9e"),
							kind == "sentinel"
						)

		"strike":
			global_position.x = clampf(global_position.x + vel.x * delta, patrol_min, patrol_max)
			vel.x = move_toward(vel.x, 0.0, 900.0 * delta)
			# Check strike hit against player (parryable!)
			if not _struck_player_this_swing and player.has_method("try_receive_hit"):
				var p_rect := Rect2(player.global_position.x - 16, player.global_position.y - 54, 32, 54)
				if get_strike_hitbox().intersects(p_rect):
					_struck_player_this_swing = true
					var res: StringName = player.try_receive_hit(1, global_position, true)
					if res == &"parried":
						trigger_parry_stagger()
						return
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = "recover"
				_state_timer = 0.45
				_cooldown = 1.15 if kind == "mantis" else 1.45

		"recover":
			vel.x = move_toward(vel.x, 0.0, 620.0 * delta)
			global_position.x = clampf(global_position.x + vel.x * delta, patrol_min, patrol_max)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = "patrol"

	# Passive body contact damage (also parryable if player timed Parry!)
	if _state != "stagger" and player.has_method("try_receive_hit"):
		var p_rect := Rect2(player.global_position.x - 14, player.global_position.y - 50, 28, 50)
		if get_hurtbox().grow(-6.0).intersects(p_rect):
			var res: StringName = player.try_receive_hit(1, global_position, true)
			if res == &"parried":
				trigger_parry_stagger()

	_update_visuals()


func _update_visuals() -> void:
	sprite.flip_h = facing < 0
	var bob := sin(_anim_t * (8.0 if _state == "patrol" else 14.0)) * 2.5
	var base_y := -30.0 if kind == "crawler" else (-38.0 if kind == "mantis" else (-28.0 if kind == "wisp" else -44.0))
	sprite.position = Vector2(0, base_y + bob)
	if _hurt_flash > 0.0:
		sprite.modulate = Color(1.6, 1.6, 1.8, 1.0)
	elif _state == "stagger":
		sprite.modulate = Color(1.0, 0.85, 0.50, 0.92)
	elif _state == "windup":
		sprite.modulate = Color(1.25, 0.85, 0.88, 1.0)
	else:
		sprite.modulate = Color.WHITE
	fx_node.queue_redraw()


func _draw_fx() -> void:
	if not alive:
		return
	var top_y := -body_size.y - 10.0
	# Crisp mini health bar once damaged
	if hp < max_hp:
		var bw := 44.0
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		fx_node.draw_rect(Rect2(-bw * 0.5, top_y, bw, 5.0), Color(0.06, 0.08, 0.14, 0.85))
		fx_node.draw_rect(Rect2(-bw * 0.5, top_y, bw * ratio, 5.0), Color("#e66478"))

	# Clear parryable gleaming telegraph indicator during windup!
	if _state == "windup":
		var gleam_pos := Vector2(facing * 24.0, -body_size.y * 0.58)
		var pulse := 10.0 + sin(_anim_t * 32.0) * 4.0
		fx_node.draw_circle(gleam_pos, pulse * 1.4, Color(1.0, 0.45, 0.55, 0.25))
		fx_node.draw_line(gleam_pos + Vector2(-pulse, 0), gleam_pos + Vector2(pulse, 0), Color("#ffd8df"), 2.5)
		fx_node.draw_line(gleam_pos + Vector2(0, -pulse), gleam_pos + Vector2(0, pulse), Color("#ffd8df"), 2.5)
	elif _state == "stagger":
		# Spinning golden stars showing vulnerable stagger window!
		for k in 3:
			var ang := _anim_t * 5.0 + float(k) * (TAU / 3.0)
			var sp := Vector2(cos(ang) * 20.0, top_y - 12.0 + sin(ang) * 6.0)
			fx_node.draw_circle(sp, 3.5, Color("#f4d078"))
	elif kind == "sentinel":
		# Subtle silver sheen along the Sentinel's frontal shield edge
		var sx := float(facing) * 24.0
		fx_node.draw_line(Vector2(sx, -68), Vector2(sx, -14), Color(0.70, 0.85, 1.0, 0.45), 3.0)
