extends Node2D
## Shadeborn Main Orchestrator — Seamless 10-room / 3-biome Metroidvania,
## Gothic HUD (Soul Orb, Mask HP, Live Auto-Map, Boss Bar), Lantern Bench Charms,
## Breakable Secrets, Shortcut Gate, Projectiles, Multi-Phase Boss & Chronicles.

const WORLD_BUILDER := preload("res://scripts/world_builder.gd")
const WORLD_ART := preload("res://scripts/world_art.gd")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const ENEMY_SCRIPT := preload("res://scripts/enemies.gd")
const BOSS_SCRIPT := preload("res://scripts/boss_warden.gd")
const VFX_SCRIPT := preload("res://scripts/visual_effects.gd")
const CHARMS := preload("res://scripts/charm_catalog.gd")
const PAUSE_MENU := preload("res://scripts/pause_menu.gd")
const TOUCH_INPUT := preload("res://scripts/touch_input.gd")
const STYLE := preload("res://scripts/menu_style.gd")
const MODAL := preload("res://scripts/menu_modal.gd")

var world_data: Dictionary = {}
var world_art: Node2D
var props_canvas: Node2D
var vfx: Node2D
var player: CharacterBody2D
var camera: Camera2D
var boss: Node2D
var pause_menu: CanvasLayer
var touch_input: Node

var enemies: Array[Node2D] = []
var breakable_bodies: Dictionary = {}
var shortcut_bodies: Dictionary = {}
var boss_seal_body: StaticBody2D = null
var boss_sealed := false
var crown_unlocked := false
var crown_claimed := false

var player_bolts: Array[Dictionary] = []
var enemy_projectiles: Array[Dictionary] = []

# Run & Metroidvania Progression State
var discovered_rooms: Dictionary = {}
var unlocked_charms: Array[String] = ["parry_crest"]
var equipped_charms: Array[String] = ["parry_crest"]
var collected_pickups: Dictionary = {}
var broken_walls: Dictionary = {}
var opened_gates: Dictionary = {}
var active_bench_pos := Vector2(210, 1400)
var current_room: Dictionary = {}
var active_biome := "ruins"

var essence := 0
var kills := 0
var parries := 0
var run_time := 0.0
var respawning := false
var game_won := false
var anim_time := 0.0
var _tutorial_step := 0
var _tutorial_dismissed := false

# HUD references
var hud_layer: CanvasLayer
var hud_root: Control
var vitals_draw: Control
var essence_label: Label
var charm_strip_label: Label
var region_banner: PanelContainer
var region_title: Label
var region_sub: Label
var region_banner_timer := 0.0
var prompt_pill: PanelContainer
var prompt_label: Label
var toast_pill: PanelContainer
var toast_label: Label
var toast_timer := 0.0
var tutorial_pill: PanelContainer
var tutorial_label: Label
var minimap_control: Control
var boss_bar_panel: PanelContainer
var boss_name_label: Label
var boss_hp_fill: ColorRect
var boss_hp_bg: ColorRect
var touch_buttons_holder: Control

# Active Modal (Bench, Full Map, Lore, Victory)
var active_modal: CanvasLayer = null


func _ready() -> void:
	TuningStore.begin_run()
	world_data = WORLD_BUILDER.build_world()
	active_bench_pos = world_data.spawn_pos

	_build_world_geometry()
	_build_vfx()
	_build_player()
	_build_enemies_and_boss()
	_build_hud()
	_build_pause_and_touch()

	TuningStore.value_changed.connect(_on_tuning_changed)
	_on_tuning_changed("hud_opacity", TuningStore.get_value("hud_opacity"))
	_update_current_room(true)
	GameAudio.begin_game()


func _build_world_geometry() -> void:
	world_art = WORLD_ART.new()
	world_art.name = "WorldArt"
	add_child(world_art)
	world_art.configure(world_data.platforms)

	# Solid world platforms
	for p in world_data.platforms:
		_create_static_box(p.rect, "Platform")

	# Breakable Secret Walls
	for w in world_data.breakable_walls:
		var body := _create_static_box(w.rect, "BreakableWall_" + str(w.id))
		breakable_bodies[w.id] = {"data": w, "body": body, "hp": int(w.hp), "flash": 0.0}

	# Unlockable Shortcut Iron Gates
	for g in world_data.shortcut_gates:
		var body := _create_static_box(g.gate_rect, "ShortcutGate_" + str(g.id))
		shortcut_bodies[g.id] = {"data": g, "body": body, "opened": false}

	# World Props & Projectiles Canvas
	props_canvas = Node2D.new()
	props_canvas.name = "PropsCanvas"
	props_canvas.z_index = 6
	props_canvas.draw.connect(_draw_world_props)
	add_child(props_canvas)


func _create_static_box(r: Rect2, node_name: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	body.collision_layer = 1
	body.position = r.position + r.size * 0.5
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.add_child(shape)
	add_child(body)
	return body


func _build_vfx() -> void:
	vfx = VFX_SCRIPT.new()
	vfx.name = "VisualEffects"
	add_child(vfx)


func _build_player() -> void:
	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	player.add_to_group("player")
	player.vfx = vfx
	player.equipped_charms = equipped_charms.duplicate()
	player.reset_state(active_bench_pos, false)
	player.health_changed.connect(_on_player_vitals_changed)
	player.soul_changed.connect(_on_player_vitals_changed)
	player.slash_performed.connect(_on_player_slash)
	player.soul_bolt_fired.connect(_on_soul_bolt_fired)
	player.dive_impacted.connect(_on_dive_impacted)
	player.parry_triggered.connect(_on_player_parry)
	player.thorns_erupted.connect(_on_player_thorns)
	player.player_died.connect(_on_player_died)
	add_child(player)

	camera = Camera2D.new()
	camera.name = "MainCamera"
	camera.position = Vector2(0, -56)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = TuningStore.get_value("camera_smoothing")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(WORLD_BUILDER.WORLD_W)
	camera.limit_bottom = int(WORLD_BUILDER.WORLD_H)
	player.add_child(camera)
	_update_camera_zoom()
	get_viewport().size_changed.connect(_update_camera_zoom)


func _update_camera_zoom() -> void:
	if camera == null:
		return
	var base := TuningStore.get_value("camera_zoom")
	camera.zoom = Vector2.ONE * clampf(base * ViewportPolicy.world_scale(), 0.72, 1.35)


func _build_enemies_and_boss() -> void:
	for ed in world_data.enemies:
		var enemy := ENEMY_SCRIPT.new()
		enemy.name = str(ed.id)
		enemy.add_to_group("enemy")
		enemy.setup(ed, vfx)
		enemy.enemy_killed.connect(_on_enemy_killed)
		enemy.projectile_spawned.connect(_on_enemy_projectile)
		add_child(enemy)
		enemies.append(enemy)

	boss = BOSS_SCRIPT.new()
	boss.name = "SovereignOfAsh"
	boss.add_to_group("boss")
	boss.setup(world_data.boss.pos, vfx)
	boss.boss_activated.connect(_on_boss_activated)
	boss.boss_hp_changed.connect(_on_boss_hp_changed)
	boss.boss_defeated.connect(_on_boss_defeated)
	boss.projectile_spawned.connect(_on_enemy_projectile)
	add_child(boss)


func _build_pause_and_touch() -> void:
	pause_menu = PAUSE_MENU.new()
	pause_menu.name = "PauseMenu"
	pause_menu.main_menu_requested.connect(return_to_main_menu)
	pause_menu.restart_requested.connect(restart_run)
	add_child(pause_menu)

	touch_input = TOUCH_INPUT.new()
	touch_input.name = "TouchInput"
	add_child(touch_input)
	player.touch_input = touch_input
	ViewportPolicy.input_mode_changed.connect(_sync_touch_visibility)
	_sync_touch_visibility()


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HudLayer"
	hud_layer.layer = 20
	add_child(hud_layer)

	hud_root = Control.new()
	hud_root.name = "HudRoot"
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(hud_root)

	# 1. TOP-LEFT: Gothic Soul Orb + Ivory Masks + Essence + Active Charms
	var tl_box := VBoxContainer.new()
	tl_box.name = "TopLeftVitals"
	tl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_box.position = Vector2(18, 14)
	tl_box.add_theme_constant_override("separation", 4)
	hud_root.add_child(tl_box)

	vitals_draw = Control.new()
	vitals_draw.name = "VitalsCanvas"
	vitals_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_draw.custom_minimum_size = Vector2(360, 74)
	vitals_draw.draw.connect(_draw_vitals_hud)
	tl_box.add_child(vitals_draw)

	var sub_row := HBoxContainer.new()
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_theme_constant_override("separation", 14)
	tl_box.add_child(sub_row)

	essence_label = STYLE.label("ESSENCE 0", 14)
	essence_label.add_theme_font_override("font", STYLE.BOLD)
	essence_label.add_theme_color_override("font_color", STYLE.GOLD)
	essence_label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.92))
	essence_label.add_theme_constant_override("outline_size", 4)
	sub_row.add_child(essence_label)

	charm_strip_label = STYLE.label("", 13)
	charm_strip_label.add_theme_color_override("font_color", STYLE.ACCENT)
	charm_strip_label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.92))
	charm_strip_label.add_theme_constant_override("outline_size", 4)
	sub_row.add_child(charm_strip_label)
	_refresh_charm_strip()

	# 2. TOP-RIGHT: Live Auto-Updating Mini-Map + Map/Pause Buttons
	var tr_box := VBoxContainer.new()
	tr_box.name = "TopRightMap"
	tr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -204
	tr_box.offset_top = 14
	tr_box.offset_right = -16
	tr_box.offset_bottom = 186
	tr_box.add_theme_constant_override("separation", 6)
	hud_root.add_child(tr_box)

	var map_frame := PanelContainer.new()
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mf_style := STYLE.plate(Color(0.05, 0.08, 0.13, 0.84), 6)
	mf_style.border_color = Color("#466482")
	mf_style.set_border_width_all(2)
	map_frame.add_theme_stylebox_override("panel", mf_style)
	tr_box.add_child(map_frame)

	minimap_control = Control.new()
	minimap_control.name = "MiniMap"
	minimap_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_control.custom_minimum_size = Vector2(172, 92)
	minimap_control.draw.connect(_draw_minimap)
	map_frame.add_child(minimap_control)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 6)
	tr_box.add_child(btn_row)

	var map_btn := STYLE.button("MAP [Tab]", false)
	map_btn.custom_minimum_size = Vector2(96, 32)
	map_btn.add_theme_font_size_override("font_size", 13)
	map_btn.pressed.connect(open_full_map)
	btn_row.add_child(map_btn)

	var pause_btn := STYLE.button("PAUSE", false)
	pause_btn.custom_minimum_size = Vector2(78, 32)
	pause_btn.add_theme_font_size_override("font_size", 13)
	pause_btn.pressed.connect(toggle_pause)
	btn_row.add_child(pause_btn)

	# 3. TOP-CENTER: Atmospheric Region / Room Discovery Banner
	region_banner = PanelContainer.new()
	region_banner.name = "RegionBanner"
	region_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	region_banner.offset_left = -210
	region_banner.offset_right = 210
	region_banner.offset_top = 18
	region_banner.offset_bottom = 78
	var rb_style := STYLE.pill(Color(0.05, 0.08, 0.14, 0.82), 20, 8)
	rb_style.border_color = Color("#5a82a6")
	rb_style.set_border_width_all(1)
	region_banner.add_theme_stylebox_override("panel", rb_style)
	var rb_v := VBoxContainer.new()
	rb_v.alignment = BoxContainer.ALIGNMENT_CENTER
	rb_v.add_theme_constant_override("separation", 0)
	region_banner.add_child(rb_v)
	region_title = STYLE.label("SANCTUM GATE", 18)
	region_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	region_title.add_theme_font_override("font", STYLE.BOLD)
	region_title.add_theme_color_override("font_color", STYLE.INK)
	rb_v.add_child(region_title)
	region_sub = STYLE.label("WEEPING SANCTUM", 12)
	region_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	region_sub.add_theme_color_override("font_color", STYLE.ACCENT)
	rb_v.add_child(region_sub)
	hud_root.add_child(region_banner)

	# 4. Contextual Interaction Prompt (Bench, Lore, Lever, Crown)
	prompt_pill = PanelContainer.new()
	prompt_pill.name = "InteractPrompt"
	prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_pill.offset_left = -220
	prompt_pill.offset_right = 220
	prompt_pill.offset_top = -126
	prompt_pill.offset_bottom = -86
	var pr_style := STYLE.pill(Color(0.07, 0.11, 0.18, 0.92), 18, 8)
	pr_style.border_color = STYLE.GOLD
	pr_style.set_border_width_all(2)
	prompt_pill.add_theme_stylebox_override("panel", pr_style)
	prompt_label = STYLE.label("", 15)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_color_override("font_color", STYLE.GOLD)
	prompt_pill.add_child(prompt_label)
	prompt_pill.visible = false
	hud_root.add_child(prompt_pill)

	# 5. Discovery Toast Notification (Charm Found, Secret Broken, Shortcut Opened)
	toast_pill = PanelContainer.new()
	toast_pill.name = "ToastBanner"
	toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_pill.offset_left = -250
	toast_pill.offset_right = 250
	toast_pill.offset_top = 86
	toast_pill.offset_bottom = 128
	var t_style := STYLE.pill(Color(0.08, 0.14, 0.22, 0.95), 22, 8)
	t_style.border_color = STYLE.ACCENT
	t_style.set_border_width_all(2)
	toast_pill.add_theme_stylebox_override("panel", t_style)
	toast_label = STYLE.label("", 16)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_override("font", STYLE.BOLD)
	toast_label.add_theme_color_override("font_color", Color("#dbf6ff"))
	toast_pill.add_child(toast_label)
	toast_pill.visible = false
	hud_root.add_child(toast_pill)

	# 6. Gentle Gothic Tutorial Hint Strip (bottom-left, dismissible with K)
	tutorial_pill = PanelContainer.new()
	tutorial_pill.name = "TutorialHint"
	tutorial_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tutorial_pill.offset_left = 18
	tutorial_pill.offset_right = 640
	tutorial_pill.offset_top = -54
	tutorial_pill.offset_bottom = -14
	var tut_style := STYLE.pill(Color(0.05, 0.08, 0.14, 0.84), 16, 7)
	tut_style.border_color = Color("#3a526c")
	tut_style.set_border_width_all(1)
	tutorial_pill.add_theme_stylebox_override("panel", tut_style)
	tutorial_label = STYLE.label(I18n.t("tutorial.move") + "  [" + I18n.t("tutorial.skip") + "]", 13)
	tutorial_label.add_theme_color_override("font_color", Color("#c6daf0"))
	tutorial_pill.add_child(tutorial_label)
	hud_root.add_child(tutorial_pill)

	# 7. Boss Health Bar (Bottom-Center, hidden until entering Throne of Ash)
	boss_bar_panel = PanelContainer.new()
	boss_bar_panel.name = "BossHealthPanel"
	boss_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_bar_panel.offset_left = -310
	boss_bar_panel.offset_right = 310
	boss_bar_panel.offset_top = -78
	boss_bar_panel.offset_bottom = -18
	boss_bar_panel.add_theme_stylebox_override("panel", STYLE.card(Color(0.05, 0.06, 0.11, 0.92), 10))
	var b_v := VBoxContainer.new()
	b_v.add_theme_constant_override("separation", 5)
	boss_bar_panel.add_child(b_v)
	boss_name_label = STYLE.label(I18n.t("hud.boss_name"), 16)
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_override("font", STYLE.BOLD)
	boss_name_label.add_theme_color_override("font_color", STYLE.GOLD)
	b_v.add_child(boss_name_label)
	boss_hp_bg = ColorRect.new()
	boss_hp_bg.custom_minimum_size = Vector2(580, 14)
	boss_hp_bg.color = Color("#1a1e2e")
	b_v.add_child(boss_hp_bg)
	boss_hp_fill = ColorRect.new()
	boss_hp_fill.color = Color("#d9485f")
	boss_hp_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	boss_hp_fill.offset_right = 580
	boss_hp_bg.add_child(boss_hp_fill)
	boss_bar_panel.visible = false
	hud_root.add_child(boss_bar_panel)

	# 8. Touch Action Cluster (shown automatically in touch mode)
	touch_buttons_holder = Control.new()
	touch_buttons_holder.name = "TouchActions"
	touch_buttons_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_buttons_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	touch_buttons_holder.offset_left = -260
	touch_buttons_holder.offset_top = -180
	touch_buttons_holder.offset_right = -14
	touch_buttons_holder.offset_bottom = -14
	hud_root.add_child(touch_buttons_holder)

	var t_defs := [
		["SLASH", Vector2(160, 88), Vector2(82, 68), true, func(): player.trigger_slash()],
		["JUMP", Vector2(72, 98), Vector2(78, 60), false, func(): player.trigger_jump()],
		["PARRY", Vector2(168, 14), Vector2(74, 58), false, func(): player.trigger_parry()],
		["DASH", Vector2(86, 24), Vector2(72, 54), false, func(): player.trigger_dash()],
		["SPELL", Vector2(6, 24), Vector2(70, 52), false, func(): player.trigger_spell()],
		["HEAL", Vector2(6, 98), Vector2(58, 52), false, func(): player.trigger_heal()],
	]
	for td in t_defs:
		var b := STYLE.button(td[0], td[3])
		b.position = td[1]
		b.size = td[2]
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(td[4])
		touch_buttons_holder.add_child(b)


func _sync_touch_visibility() -> void:
	if is_instance_valid(touch_buttons_holder):
		touch_buttons_holder.visible = ViewportPolicy.touch_mode


func _on_tuning_changed(key: String, value: float) -> void:
	if key == "hud_opacity" and is_instance_valid(hud_root):
		hud_root.modulate.a = clampf(value, 0.3, 1.0)
	elif key == "camera_zoom":
		_update_camera_zoom()
	elif key == "camera_smoothing" and is_instance_valid(camera):
		camera.position_smoothing_speed = value
	elif is_instance_valid(player):
		player.apply_tuning()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	anim_time += delta
	if not game_won:
		run_time += delta

	if toast_timer > 0.0:
		toast_timer -= delta
		toast_pill.visible = toast_timer > 0.0
	if region_banner_timer > 0.0:
		region_banner_timer -= delta
		region_banner.modulate.a = clampf(region_banner_timer, 0.0, 1.0)
		region_banner.visible = region_banner_timer > 0.0

	if is_instance_valid(camera) and is_instance_valid(vfx):
		camera.offset = vfx.shake_offset

	_update_current_room(false)
	if is_instance_valid(world_art) and is_instance_valid(camera):
		world_art.update_view(camera.get_screen_center_position(), active_biome, delta)

	# Decay breakable wall hit flashes
	for wid in breakable_bodies:
		var entry: Dictionary = breakable_bodies[wid]
		if float(entry.flash) > 0.0:
			entry.flash = maxf(0.0, float(entry.flash) - delta)

	# Step Enemies & Sovereign Boss
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.alive:
			enemy.step_ai(delta, player)

	if is_instance_valid(boss):
		if not boss.active and not boss.defeated and player.global_position.x >= float(world_data.boss.trigger_x) and player.global_position.y < WORLD_BUILDER.ROOM_H:
			_seal_boss_arena()
			boss.activate()
		boss.step_boss(delta, player)

	# Step Projectiles & World Interactions
	_step_projectiles(delta)
	_check_hazards_and_pickups()
	_update_interaction_prompt()
	_advance_tutorial()

	if is_instance_valid(props_canvas):
		props_canvas.queue_redraw()
	if is_instance_valid(minimap_control):
		minimap_control.queue_redraw()
	if is_instance_valid(vitals_draw):
		vitals_draw.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if is_instance_valid(active_modal):
			_close_modal()
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("map_toggle"):
		if is_instance_valid(active_modal):
			_close_modal()
		else:
			open_full_map()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("skip_tutorial") and not _tutorial_dismissed:
		_tutorial_dismissed = true
		tutorial_pill.visible = false
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("move_up") and not is_instance_valid(active_modal) and not get_tree().paused:
		if _try_interact():
			get_viewport().set_input_as_handled()


func _update_current_room(force_banner: bool) -> void:
	if not is_instance_valid(player):
		return
	var room := WORLD_BUILDER.room_at(world_data.rooms, player.global_position)
	if room.is_empty():
		return
	var rid := str(room.id)
	var changed := current_room.is_empty() or str(current_room.id) != rid
	if changed:
		current_room = room
		active_biome = str(room.biome)
		discovered_rooms[rid] = true
		if force_banner or true:
			region_title.text = str(room.name).to_upper()
			region_sub.text = str(WORLD_BUILDER.BIOME_NAMES.get(active_biome, ""))
			region_banner_timer = 2.6
			region_banner.visible = true
			region_banner.modulate.a = 1.0


func _advance_tutorial() -> void:
	if _tutorial_dismissed or not is_instance_valid(tutorial_pill):
		return
	if _tutorial_step == 0 and absf(player.global_position.x - active_bench_pos.x) > 130.0:
		_tutorial_step = 1
		tutorial_label.text = I18n.t("tutorial.slash") + "  [" + I18n.t("tutorial.skip") + "]"
	elif _tutorial_step == 1 and Input.is_action_just_pressed("attack"):
		_tutorial_step = 2
		tutorial_label.text = I18n.t("tutorial.parry") + "  [" + I18n.t("tutorial.skip") + "]"
	elif _tutorial_step == 2 and Input.is_action_just_pressed("parry"):
		_tutorial_step = 3
		tutorial_label.text = I18n.t("tutorial.dash") + "  [" + I18n.t("tutorial.skip") + "]"
	elif _tutorial_step == 3 and (Input.is_action_just_pressed("dash") or Input.is_action_just_pressed("map_toggle")):
		_tutorial_dismissed = true
		tutorial_pill.visible = false


# =========================================================================
# COMBAT RESOLUTION: 4-WAY SLASH, POGO, PARRY, SPELLS & DIVE
# =========================================================================
func _on_player_slash(hitbox: Rect2, dir: Vector2, damage: int, _charged: bool) -> void:
	var is_down := dir.y > 0.5
	var pogoed := false

	# 1. Enemies
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		if hitbox.intersects(enemy.get_hurtbox()):
			var res: StringName = enemy.take_damage(damage, player.global_position, false, is_down)
			if res == &"hit" or res == &"killed":
				player.gain_soul(14)
				if is_down and not pogoed:
					player.pogo_bounce(1.0)
					pogoed = true
			elif res == &"blocked" and is_down and not pogoed:
				player.pogo_bounce(0.95)
				pogoed = true

	# 2. Sovereign of Ash Boss
	if is_instance_valid(boss) and boss.active and not boss.defeated:
		if hitbox.intersects(boss.get_hurtbox()):
			var res: StringName = boss.take_damage(damage, player.global_position)
			if res != &"ignored":
				player.gain_soul(14)
				if is_down and not pogoed:
					player.pogo_bounce(1.04)
					pogoed = true

	# 3. Down-Slash Pogo on Hanging Lanterns & Spikes!
	if is_down and not pogoed:
		for lant in world_data.pogo_lanterns:
			var lr := Rect2((lant.pos as Vector2) - Vector2(26, 26), Vector2(52, 52))
			if hitbox.intersects(lr):
				player.pogo_bounce(1.12)
				pogoed = true
				GameAudio.play(&"parry")
				vfx.spawn_ring(lant.pos, 10.0, 48.0, Color("#a4eeff"), 4.0, 0.22)
				vfx.spawn_burst(lant.pos, Color("#ccf7ff"), 10, 170.0, 140.0)
				break
	if is_down and not pogoed:
		for sp in world_data.spikes:
			if hitbox.intersects(sp.rect):
				player.pogo_bounce(1.02)
				pogoed = true
				GameAudio.play(&"parry")
				vfx.spawn_burst(player.global_position + Vector2(0, 10), Color("#d8e8f8"), 10, 180.0, 260.0)
				break

	# 4. Breakable Secret Walls
	for wid in breakable_bodies:
		if broken_walls.has(wid):
			continue
		var entry: Dictionary = breakable_bodies[wid]
		var wrect: Rect2 = entry.data.rect
		if hitbox.intersects(wrect):
			_damage_breakable_wall(wid, damage)

	# 5. Shortcut Lever (can be triggered by Slash OR W/Up!)
	for gid in shortcut_bodies:
		if opened_gates.has(gid):
			continue
		var g_entry: Dictionary = shortcut_bodies[gid]
		var lpos: Vector2 = g_entry.data.lever_pos
		if hitbox.intersects(Rect2(lpos - Vector2(28, 56), Vector2(56, 56))):
			_open_shortcut_gate(gid)


func _on_soul_bolt_fired(origin: Vector2, dir: int, damage: int) -> void:
	player_bolts.append({
		"pos": origin,
		"vel": Vector2(float(dir) * 760.0, 0.0),
		"damage": damage,
		"life": 1.15,
		"hit_ids": {},
	})


func _on_dive_impacted(origin: Vector2, damage: int) -> void:
	var blast := Rect2(origin.x - 145.0, origin.y - 120.0, 290.0, 145.0)
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.alive and blast.intersects(enemy.get_hurtbox()):
			enemy.take_damage(damage, origin, true, false)
	if is_instance_valid(boss) and boss.active and not boss.defeated and blast.intersects(boss.get_hurtbox()):
		boss.take_damage(damage, origin)
	for wid in breakable_bodies:
		if not broken_walls.has(wid) and blast.intersects(breakable_bodies[wid].data.rect):
			_damage_breakable_wall(wid, 5)


func _on_player_parry(pos: Vector2) -> void:
	parries += 1
	# Parry Crest charm emits an offensive counter-shockwave around the vessel!
	if CHARMS.has_charm(equipped_charms, "parry_crest"):
		var wave := Rect2(pos.x - 135.0, pos.y - 105.0, 270.0, 130.0)
		for enemy in enemies:
			if is_instance_valid(enemy) and enemy.alive and wave.intersects(enemy.get_hurtbox()):
				enemy.take_damage(2, pos, true, false)
				enemy.trigger_parry_stagger()
		if is_instance_valid(boss) and boss.active and not boss.defeated and wave.intersects(boss.get_hurtbox()):
			boss.take_damage(2, pos)


func _on_player_thorns(pos: Vector2) -> void:
	var ring_rect := Rect2(pos.x - 135.0, pos.y - 110.0, 270.0, 130.0)
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.alive and ring_rect.intersects(enemy.get_hurtbox()):
			enemy.take_damage(2, pos, true, false)
	if is_instance_valid(boss) and boss.active and not boss.defeated and ring_rect.intersects(boss.get_hurtbox()):
		boss.take_damage(2, pos)


func _on_enemy_projectile(pos: Vector2, vel: Vector2, color: Color) -> void:
	enemy_projectiles.append({"pos": pos, "vel": vel, "color": color, "life": 3.4})


func _step_projectiles(delta: float) -> void:
	if vfx != null and vfx.hitstop_timer > 0.0:
		return

	# Player piercing Soul Bolts
	for i in range(player_bolts.size() - 1, -1, -1):
		var b: Dictionary = player_bolts[i]
		b.life -= delta
		b.pos += b.vel * delta
		if b.life <= 0.0:
			player_bolts.remove_at(i)
			continue
		var brect := Rect2((b.pos as Vector2) - Vector2(24, 16), Vector2(48, 32))
		for enemy in enemies:
			if is_instance_valid(enemy) and enemy.alive and not b.hit_ids.has(enemy.enemy_id):
				if brect.intersects(enemy.get_hurtbox()):
					b.hit_ids[enemy.enemy_id] = true
					enemy.take_damage(int(b.damage), b.pos, true, false)
		if is_instance_valid(boss) and boss.active and not boss.defeated and not b.hit_ids.has("boss"):
			if brect.intersects(boss.get_hurtbox()):
				b.hit_ids["boss"] = true
				boss.take_damage(int(b.damage), b.pos)
		for wid in breakable_bodies:
			if not broken_walls.has(wid) and brect.intersects(breakable_bodies[wid].data.rect):
				_damage_breakable_wall(wid, 3)
				player_bolts.remove_at(i)
				break

	# Enemy & Boss Parryable Projectiles
	var p_rect := Rect2(player.global_position.x - 16, player.global_position.y - 52, 32, 52)
	for i in range(enemy_projectiles.size() - 1, -1, -1):
		var ep: Dictionary = enemy_projectiles[i]
		ep.life -= delta
		ep.pos += ep.vel * delta
		if ep.life <= 0.0:
			enemy_projectiles.remove_at(i)
			continue
		var er := Rect2((ep.pos as Vector2) - Vector2(12, 12), Vector2(24, 24))
		if er.intersects(p_rect):
			var res: StringName = player.try_receive_hit(1, ep.pos, true)
			if res == &"parried":
				# Reflect a silver counter-bolt straight back!
				var rdir := 1 if ep.vel.x < 0.0 else -1
				_on_soul_bolt_fired(ep.pos, rdir, 3)
				enemy_projectiles.remove_at(i)
			elif res == &"hit":
				enemy_projectiles.remove_at(i)


func _damage_breakable_wall(wid: String, amount: int) -> void:
	var entry: Dictionary = breakable_bodies[wid]
	entry.hp = int(entry.hp) - amount
	entry.flash = 0.16
	var r: Rect2 = entry.data.rect
	var c := r.position + r.size * 0.5
	if int(entry.hp) <= 0:
		broken_walls[wid] = true
		if is_instance_valid(entry.body):
			entry.body.queue_free()
		GameAudio.play(&"break_wall")
		vfx.trigger_shake(9.0)
		vfx.spawn_burst(c, Color("#88a4c0"), 26, 300.0, 520.0)
		vfx.spawn_ring(c, 16.0, 110.0, Color("#a6dcff"), 5.0, 0.30)
		_show_toast(I18n.t("hud.wall_broken"))
	else:
		GameAudio.play(&"hit")
		vfx.spawn_burst(c, Color("#7a90a8"), 8, 180.0, 420.0)


func _open_shortcut_gate(gid: String) -> void:
	if opened_gates.has(gid):
		return
	opened_gates[gid] = true
	var entry: Dictionary = shortcut_bodies[gid]
	entry.opened = true
	if is_instance_valid(entry.body):
		entry.body.queue_free()
	var g_rect: Rect2 = entry.data.gate_rect
	GameAudio.play(&"break_wall")
	GameAudio.play(&"success")
	vfx.trigger_shake(7.0)
	vfx.spawn_burst(g_rect.position + g_rect.size * 0.5, STYLE.GOLD, 22, 260.0, 360.0)
	_show_toast(I18n.t("hud.shortcut_opened"))


func _check_hazards_and_pickups() -> void:
	if not is_instance_valid(player) or respawning:
		return
	var p_rect := Rect2(player.global_position.x - 14, player.global_position.y - 50, 28, 50)

	# Spikes hazard
	for sp in world_data.spikes:
		if p_rect.intersects(sp.rect):
			player.try_receive_hit(1, sp.rect.position + sp.rect.size * 0.5, false)
			break

	# Bioluminescent Fungal Bounce Caps
	for cap in world_data.bouncy_caps:
		var cpos: Vector2 = cap.pos
		var cw: float = float(cap.width)
		var crect := Rect2(cpos.x - cw * 0.5, cpos.y - 24.0, cw, 24.0)
		if player.velocity.y >= 0.0 and p_rect.intersects(crect):
			player.pogo_bounce(1.26)
			GameAudio.play(&"jump")
			vfx.spawn_ring(cpos + Vector2(0, -10), 10.0, 56.0, Color("#59f2d8"), 4.0, 0.24)
			vfx.spawn_burst(cpos + Vector2(0, -12), Color("#6efae4"), 12, 190.0, 240.0)

	# Collectibles (Charms, Mask Shard, Relic Chests)
	for pk in world_data.pickups:
		var pid := str(pk.id)
		if collected_pickups.has(pid):
			continue
		var pr := Rect2((pk.pos as Vector2) - Vector2(24, 34), Vector2(48, 48))
		if p_rect.intersects(pr):
			collected_pickups[pid] = true
			GameAudio.play(&"success")
			vfx.spawn_ring(pk.pos, 10.0, 88.0, STYLE.GOLD, 5.0, 0.34)
			vfx.spawn_burst(pk.pos, Color("#b8f2ff"), 20, 240.0, 140.0)
			if pk.type == "charm":
				var cid := str(pk.charm_id)
				if cid not in unlocked_charms:
					unlocked_charms.append(cid)
				var cdata := CHARMS.by_id(cid)
				_show_toast(I18n.t("hud.charm_found", {"name": str(cdata.get("name", cid))}))
			elif pk.type == "mask_shard":
				player.gain_max_hp(1)
				_show_toast(I18n.t("hud.mask_upgrade"))
			elif pk.type == "chest":
				var amt := int(pk.amount)
				essence += amt
				essence_label.text = "ESSENCE %d" % essence
				_show_toast(I18n.t("hud.treasure_found", {"amount": str(amt)}))


# =========================================================================
# INTERACTABLES: LANTERN BENCHES, LORE TABLETS, LEVER & ASHEN CROWN
# =========================================================================
func _nearest_interactable() -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var pp := player.global_position
	for b in world_data.benches:
		if pp.distance_to(b.pos) < 76.0:
			return {"kind": "bench", "data": b, "prompt": I18n.t("hud.prompt_bench")}
	for lt in world_data.lore_tablets:
		if pp.distance_to(lt.pos) < 68.0:
			return {"kind": "lore", "data": lt, "prompt": I18n.t("hud.prompt_lore")}
	for gid in shortcut_bodies:
		if not opened_gates.has(gid):
			var lpos: Vector2 = shortcut_bodies[gid].data.lever_pos
			if pp.distance_to(lpos) < 68.0:
				return {"kind": "lever", "id": gid, "prompt": I18n.t("hud.prompt_lever")}
	if crown_unlocked and not crown_claimed:
		if pp.distance_to(world_data.boss.crown_pos) < 84.0:
			return {"kind": "crown", "prompt": I18n.t("hud.prompt_crown")}
	return {}


func _update_interaction_prompt() -> void:
	var hit := _nearest_interactable()
	if hit.is_empty():
		prompt_pill.visible = false
	else:
		prompt_label.text = str(hit.prompt)
		prompt_pill.visible = true


func _try_interact() -> bool:
	var hit := _nearest_interactable()
	if hit.is_empty():
		return false
	match str(hit.kind):
		"bench":
			_rest_at_bench(hit.data)
			return true
		"lore":
			_open_lore_modal(hit.data)
			return true
		"lever":
			_open_shortcut_gate(str(hit.id))
			return true
		"crown":
			_claim_ashen_crown()
			return true
	return false


func _rest_at_bench(bench_data: Dictionary) -> void:
	bench_data.lit = true
	active_bench_pos = (bench_data.pos as Vector2) + Vector2(0, -10)
	player.full_restore()
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.respawn()
	GameAudio.play(&"heal")
	vfx.spawn_ring(bench_data.pos + Vector2(0, -34), 12.0, 96.0, STYLE.GOLD, 5.0, 0.36)
	_show_toast(I18n.t("hud.bench_rested"))
	_open_bench_modal()


# =========================================================================
# BOSS ARENA SEAL, VICTORY & DEATH RESPAWN
# =========================================================================
func _seal_boss_arena() -> void:
	if boss_sealed:
		return
	boss_sealed = true
	boss_seal_body = _create_static_box(world_data.boss.seal_gate_rect, "BossSealGate")


func _unseal_boss_arena() -> void:
	boss_sealed = false
	if is_instance_valid(boss_seal_body):
		boss_seal_body.queue_free()
		boss_seal_body = null


func _on_boss_activated() -> void:
	boss_bar_panel.visible = true
	if is_instance_valid(tutorial_pill):
		tutorial_pill.visible = false
	boss_name_label.text = I18n.t("hud.boss_name")


func _on_boss_hp_changed(hp: int, max_hp: int, phase: int) -> void:
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	boss_hp_fill.offset_right = 580.0 * ratio
	boss_hp_fill.color = Color("#6be2ff") if phase == 2 else Color("#d9485f")
	boss_name_label.text = I18n.t("hud.boss_phase2" if phase == 2 else "hud.boss_name")


func _on_boss_defeated(pos: Vector2) -> void:
	boss_bar_panel.visible = false
	_unseal_boss_arena()
	crown_unlocked = true
	essence += 500
	essence_label.text = "ESSENCE %d" % essence
	vfx.spawn_callout(pos + Vector2(0, -110), "SOVEREIGN VANQUISHED!", STYLE.GOLD)
	_show_toast("The Ashen Crown awaits at the Spire Altar!")


func _claim_ashen_crown() -> void:
	crown_claimed = true
	game_won = true
	GameAudio.play(&"stage_clear")
	var score := _compute_score()
	SaveStore.record_run({
		"player_name": SaveStore.player_name(),
		"stage": "throne_of_ash",
		"outcome": "victory",
		"score": score,
		"duration": run_time,
		"clean": not TuningStore.is_run_tainted(),
	})
	_open_victory_modal(score)


func _compute_score() -> int:
	var time_bonus := maxi(0, 1800 - int(run_time) * 2)
	return essence + kills * 45 + parries * 120 + discovered_rooms.size() * 80 + unlocked_charms.size() * 150 + 1000 + time_bonus


func _on_enemy_killed(_enemy: Node2D, reward: int, pos: Vector2) -> void:
	kills += 1
	essence += reward
	essence_label.text = "ESSENCE %d" % essence
	vfx.spawn_callout(pos + Vector2(0, -24), "+%d" % reward, STYLE.GOLD)


func _on_player_vitals_changed(_a: int, _b: int) -> void:
	if is_instance_valid(vitals_draw):
		vitals_draw.queue_redraw()


func _on_player_died() -> void:
	if respawning:
		return
	respawning = true
	player.input_locked = true
	enemy_projectiles.clear()
	player_bolts.clear()
	_show_toast("Vessel Shattered — Awakening at Lantern Bench...")
	await get_tree().create_timer(1.05, false).timeout
	if not is_inside_tree():
		return
	_unseal_boss_arena()
	boss_bar_panel.visible = false
	if is_instance_valid(boss) and not boss.defeated:
		boss.reset_boss()
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.respawn()
	player.reset_state(active_bench_pos, true)
	player.input_locked = false
	respawning = false


# =========================================================================
# MODALS: LANTERN BENCH CHARMS, FULL AUTO-MAP, LORE TABLET & VICTORY
# =========================================================================
func _close_modal() -> void:
	if is_instance_valid(active_modal):
		active_modal.queue_free()
		active_modal = null
	get_tree().paused = false


func _make_modal_frame(title_text: String, max_w: float = 680.0) -> VBoxContainer:
	_close_modal()
	get_tree().paused = true
	active_modal = CanvasLayer.new()
	active_modal.layer = 40
	active_modal.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(active_modal)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.02, 0.04, 0.08, 0.78)
	active_modal.add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(max_w, get_viewport_rect().size.x - 32.0), 0)
	panel.add_theme_stylebox_override("panel", STYLE.card(Color(0.07, 0.10, 0.16, 0.98), 22))
	center.add_child(panel)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)

	body.add_child(STYLE.ribbon(title_text, 24, Color("#152033")))
	return body


func _open_bench_modal() -> void:
	var body := _make_modal_frame(I18n.t("bench.title"), 680.0)
	var used := CHARMS.notch_cost(equipped_charms)
	var notch_lbl := STYLE.label(I18n.t("bench.notches", {"used": str(used), "max": str(CHARMS.MAX_NOTCHES)}), 16)
	notch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notch_lbl.add_theme_color_override("font_color", STYLE.GOLD)
	body.add_child(notch_lbl)

	var hint := STYLE.label(I18n.t("bench.hint"), 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", STYLE.MUTED)
	body.add_child(hint)

	for c in CHARMS.CHARMS:
		var cid := str(c.id)
		var owned := cid in unlocked_charms
		var eq := cid in equipped_charms
		var row_panel := PanelContainer.new()
		var pcol := Color(0.11, 0.18, 0.27, 0.95) if eq else Color(0.09, 0.12, 0.19, 0.90)
		var rstyle := STYLE.plate(pcol, 10)
		if eq:
			rstyle.border_color = c.color
			rstyle.set_border_width_all(2)
		row_panel.add_theme_stylebox_override("panel", rstyle)
		body.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row_panel.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var name_str := ("%s  (%s)" % [c.name, I18n.t("bench.cost", {"cost": str(c.cost)})]) if owned else "???  (" + I18n.t("bench.locked") + ")"
		var nl := STYLE.label(name_str, 16)
		nl.add_theme_font_override("font", STYLE.BOLD)
		nl.add_theme_color_override("font_color", c.color if owned else STYLE.MUTED)
		info.add_child(nl)

		var dl := STYLE.label(str(c.desc) if owned else "Explore secret walls and caverns to uncover this Charm.", 13)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_color_override("font_color", STYLE.INK if owned else STYLE.MUTED)
		info.add_child(dl)

		var btn := STYLE.button(I18n.t("bench.unequip") if eq else (I18n.t("bench.equip") if owned else I18n.t("bench.locked")), eq)
		btn.custom_minimum_size = Vector2(124, 40)
		btn.disabled = not owned or (not eq and used + int(c.cost) > CHARMS.MAX_NOTCHES)
		btn.pressed.connect(func():
			if eq:
				equipped_charms.erase(cid)
			else:
				equipped_charms.append(cid)
			player.equipped_charms = equipped_charms.duplicate()
			_refresh_charm_strip()
			GameAudio.play_ui(&"confirm")
			_open_bench_modal()
		)
		hbox.add_child(btn)

	var done_btn := STYLE.button(I18n.t("bench.resume"), true)
	done_btn.custom_minimum_size.y = 46
	done_btn.pressed.connect(_close_modal)
	body.add_child(done_btn)
	done_btn.grab_focus()


func open_full_map() -> void:
	var body := _make_modal_frame(I18n.t("map.title"), 740.0)
	var stats := STYLE.label(I18n.t("map.stats", {
		"rooms": str(discovered_rooms.size()),
		"total_rooms": str(world_data.rooms.size()),
		"charms": str(unlocked_charms.size()),
		"total_charms": str(CHARMS.CHARMS.size()),
		"secrets": str(broken_walls.size()),
		"total_secrets": str(world_data.breakable_walls.size()),
	}), 15)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_color_override("font_color", STYLE.ACCENT)
	body.add_child(stats)

	var map_canvas := Control.new()
	map_canvas.custom_minimum_size = Vector2(660, 320)
	map_canvas.draw.connect(func(): _draw_map_into(map_canvas, true))
	body.add_child(map_canvas)

	var legend := STYLE.label(I18n.t("map.legend"), 13)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_color_override("font_color", STYLE.MUTED)
	body.add_child(legend)

	var close_btn := STYLE.button(I18n.t("menu.close") + " [Tab]", true)
	close_btn.custom_minimum_size.y = 44
	close_btn.pressed.connect(_close_modal)
	body.add_child(close_btn)
	close_btn.grab_focus()


func _open_lore_modal(tablet: Dictionary) -> void:
	var body := _make_modal_frame(str(tablet.title), 580.0)
	var text := STYLE.label(str(tablet.body), 18)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_color_override("font_color", STYLE.INK)
	body.add_child(text)
	var btn := STYLE.button(I18n.t("menu.close"), true)
	btn.custom_minimum_size.y = 44
	btn.pressed.connect(_close_modal)
	body.add_child(btn)
	btn.grab_focus()


func _open_victory_modal(final_score: int) -> void:
	var body := _make_modal_frame(I18n.t("results.victory_title"), 620.0)
	var sub := STYLE.label(I18n.t("results.victory_sub"), 17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", STYLE.GOLD)
	body.add_child(sub)

	var secs := int(roundf(run_time))
	var stats := STYLE.label(I18n.t("results.stats", {
		"time": "%02d:%02d" % [secs / 60, secs % 60],
		"score": str(final_score),
		"parries": str(parries),
		"kills": str(kills),
		"rooms": str(discovered_rooms.size()),
		"total_rooms": str(world_data.rooms.size()),
		"charms": str(unlocked_charms.size()),
		"total_charms": str(CHARMS.CHARMS.size()),
	}), 16)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(stats)

	var cont := STYLE.button(I18n.t("results.continue_exploring"), true)
	cont.custom_minimum_size.y = 48
	cont.pressed.connect(_close_modal)
	body.add_child(cont)

	var again := STYLE.button(I18n.t("results.new_run"), false)
	again.custom_minimum_size.y = 44
	again.pressed.connect(restart_run)
	body.add_child(again)

	var title_btn := STYLE.button(I18n.t("results.title"), false)
	title_btn.custom_minimum_size.y = 44
	title_btn.pressed.connect(return_to_main_menu)
	body.add_child(title_btn)
	cont.grab_focus()


func _refresh_charm_strip() -> void:
	if not is_instance_valid(charm_strip_label):
		return
	var names: PackedStringArray = []
	for cid in equipped_charms:
		var c := CHARMS.by_id(cid)
		if not c.is_empty():
			names.append(str(c.name))
	charm_strip_label.text = ("CRESTS: " + " · ".join(names)) if not names.is_empty() else ""


func _show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_timer = 3.2
	toast_pill.visible = true


func toggle_pause() -> void:
	if is_instance_valid(pause_menu):
		pause_menu.toggle_menu()


func restart_run() -> void:
	_close_modal()
	GameAudio.stop_game()
	get_tree().paused = false
	get_tree().reload_current_scene()


func return_to_main_menu() -> void:
	_close_modal()
	GameAudio.stop_game()
	TuningStore.end_run()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/title_screen.tscn")


# =========================================================================
# DRAWING: DIEGETIC HUD VITALS, LIVE MINI-MAP, FULL MAP & WORLD PROPS
# =========================================================================
func _draw_vitals_hud() -> void:
	if not is_instance_valid(player):
		return
	# 1. Luminous Gothic Soul Vessel Orb (left)
	var orb_c := Vector2(36, 36)
	var orb_r := 30.0
	vitals_draw.draw_circle(orb_c, orb_r + 3.0, Color("#0a0e18"))
	var soul_pct := clampf(float(player.soul) / float(PLAYER_SCRIPT.MAX_SOUL), 0.0, 1.0)
	if soul_pct > 0.01:
		var fill_h := orb_r * 2.0 * soul_pct
		var top_y := orb_c.y + orb_r - fill_h
		var strips := 12
		for i in strips:
			var sy := lerpf(top_y, orb_c.y + orb_r, float(i) / float(strips))
			var dy := sy - orb_c.y
			var hw := sqrt(maxf(0.0, orb_r * orb_r - dy * dy))
			var col := Color("#74e2ff") if player.soul >= 30 else Color("#3c7498")
			vitals_draw.draw_line(Vector2(orb_c.x - hw, sy), Vector2(orb_c.x + hw, sy), col, maxf(2.0, fill_h / float(strips) + 1.5))
	# Ornate pale silver rim + pulse when Spell/Heal ready!
	var rim_col := Color("#ccf6ff") if player.soul >= 30 else Color("#5e7694")
	vitals_draw.draw_arc(orb_c, orb_r, 0.0, TAU, 36, rim_col, 3.0, true)
	vitals_draw.draw_arc(orb_c, orb_r - 5.0, -2.5, -1.2, 12, Color(1, 1, 1, 0.45), 2.5, true)
	var s_txt := str(player.soul)
	var sz := STYLE.BOLD.get_string_size(s_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 15)
	vitals_draw.draw_string_outline(STYLE.BOLD, orb_c - Vector2(sz.x * 0.5, -5), s_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0.03, 0.05, 0.09, 0.95))
	vitals_draw.draw_string(STYLE.BOLD, orb_c - Vector2(sz.x * 0.5, -5), s_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

	# 2. Ivory Vessel Health Masks (row next to orb)
	var p_max_hp: int = int(player.get("max_hp"))
	var p_hp: int = int(player.get("hp"))
	for i in p_max_hp:
		var mc := Vector2(92.0 + float(i) * 38.0, 34.0)
		var intact: bool = i < p_hp
		var poly := PackedVector2Array([
			mc + Vector2(0, -17),
			mc + Vector2(13, -7),
			mc + Vector2(10, 12),
			mc + Vector2(0, 18),
			mc + Vector2(-10, 12),
			mc + Vector2(-13, -7),
		])
		if intact:
			vitals_draw.draw_colored_polygon(poly, Color("#eaf4ff"))
			vitals_draw.draw_polyline(poly + PackedVector2Array([poly[0]]), Color("#78b4d8"), 2.0, true)
			vitals_draw.draw_circle(mc + Vector2(-4.5, -1), 2.6, Color("#0a0e18"))
			vitals_draw.draw_circle(mc + Vector2(4.5, -1), 2.6, Color("#0a0e18"))
		else:
			vitals_draw.draw_colored_polygon(poly, Color(0.08, 0.11, 0.18, 0.78))
			vitals_draw.draw_polyline(poly + PackedVector2Array([poly[0]]), Color("#43546c"), 1.8, true)


func _draw_minimap() -> void:
	_draw_map_into(minimap_control, false)


func _draw_map_into(ctrl: Control, full_mode: bool) -> void:
	var sz := ctrl.size
	var cols := 4.0
	var rows := 3.0
	var pad := 16.0 if full_mode else 6.0
	var cw := (sz.x - pad * 2.0) / cols
	var ch := (sz.y - pad * 2.0) / rows

	if full_mode:
		ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.06, 0.10, 0.92))
		ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color("#364d68"), false, 2.0)

	for room in world_data.rooms:
		var rid := str(room.id)
		var known := discovered_rooms.has(rid)
		if not known:
			continue
		var gx := float(room.gx)
		var gy := float(room.gy)
		var rr := Rect2(pad + gx * cw + 3.0, pad + gy * ch + 3.0, cw - 6.0, ch - 6.0)
		var is_curr := not current_room.is_empty() and str(current_room.id) == rid
		var col := Color("#23344d")
		if room.biome == "fungal":
			col = Color("#184448")
		elif room.biome == "spire":
			col = Color("#2e294d")
		if room.is_boss:
			col = Color("#5a2030")
		elif room.is_secret:
			col = Color("#1d4d3e")
		if is_curr:
			col = col.lightened(0.32)
		ctrl.draw_rect(rr, col)
		ctrl.draw_rect(rr, Color("#96eeff") if is_curr else Color("#6e8fb0"), false, 2.4 if is_curr else 1.2)

		if room.has_bench:
			ctrl.draw_circle(rr.position + Vector2(rr.size.x - (14.0 if full_mode else 7.0), (14.0 if full_mode else 7.0)), 5.0 if full_mode else 3.0, STYLE.GOLD)
		if full_mode:
			var label_txt := str(room.name)
			ctrl.draw_string(STYLE.BOLD, rr.position + Vector2(8, rr.size.y * 0.54), label_txt, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 14.0, 12, Color("#eaf4ff"))

	# Blinking Player Vessel Marker
	if is_instance_valid(player) and not current_room.is_empty():
		var px := pad + (player.global_position.x / WORLD_BUILDER.WORLD_W) * (sz.x - pad * 2.0)
		var py := pad + (player.global_position.y / WORLD_BUILDER.WORLD_H) * (sz.y - pad * 2.0)
		var pulse := (6.0 if full_mode else 3.8) + sin(anim_time * 7.0) * 1.2
		ctrl.draw_circle(Vector2(px, py), pulse, Color("#aef6ff"))


func _draw_world_props() -> void:
	# 1. Spikes (sharp obsidian thorns — pogo-able!)
	for sp in world_data.spikes:
		var r: Rect2 = sp.rect
		var count := maxi(3, int(r.size.x / 18.0))
		var step := r.size.x / float(count)
		for i in count:
			var bx := r.position.x + float(i) * step
			var tri := PackedVector2Array([
				Vector2(bx, r.end.y),
				Vector2(bx + step * 0.5, r.position.y),
				Vector2(bx + step, r.end.y),
			])
			props_canvas.draw_colored_polygon(tri, Color("#3d4a60"))
			props_canvas.draw_polyline(tri, Color("#9bb6d4"), 1.6, true)

	# 2. Pogo Lanterns (suspended luminous soul lanterns!)
	for lant in world_data.pogo_lanterns:
		var p: Vector2 = lant.pos
		var sway := sin(anim_time * 2.2 + p.x * 0.01) * 3.0
		var lp := p + Vector2(sway, 0)
		props_canvas.draw_line(lp + Vector2(0, -140), lp + Vector2(0, -16), Color("#465972"), 2.0)
		props_canvas.draw_circle(lp, 26.0, Color(0.45, 0.88, 1.0, 0.16))
		props_canvas.draw_rect(Rect2(lp.x - 10, lp.y - 14, 20, 24), Color("#1c2838"))
		props_canvas.draw_rect(Rect2(lp.x - 6, lp.y - 10, 12, 16), Color("#aef2ff"))
		props_canvas.draw_rect(Rect2(lp.x - 12, lp.y - 16, 24, 4), Color("#7a95b4"))

	# 3. Bioluminescent Bouncy Fungal Caps
	for cap in world_data.bouncy_caps:
		var cp: Vector2 = cap.pos
		var cw: float = float(cap.width)
		var pulse := 1.0 + sin(anim_time * 4.5 + cp.x) * 0.08
		props_canvas.draw_circle(cp + Vector2(0, -14), cw * 0.65 * pulse, Color(0.24, 0.94, 0.84, 0.15))
		props_canvas.draw_rect(Rect2(cp.x - 12, cp.y - 16, 24, 16), Color("#194b4d"))
		props_canvas.draw_arc(cp + Vector2(0, -8), cw * 0.45, PI, TAU, 20, Color("#49e8d0"), 16.0, true)
		props_canvas.draw_arc(cp + Vector2(0, -8), cw * 0.48, PI, TAU, 20, Color("#c8fff5"), 2.5, true)

	# 4. Lantern Benches (gothic wrought-iron bench + glowing golden lantern!)
	for b in world_data.benches:
		var bp: Vector2 = b.pos
		var lit := bool(b.lit)
		# Lantern post
		props_canvas.draw_line(bp + Vector2(-42, 0), bp + Vector2(-42, -88), Color("#4e6078"), 4.0)
		props_canvas.draw_line(bp + Vector2(-42, -88), bp + Vector2(-24, -88), Color("#4e6078"), 3.0)
		var lpos := bp + Vector2(-24, -76)
		if lit:
			props_canvas.draw_circle(lpos, 42.0 + sin(anim_time * 4.0) * 4.0, Color(0.95, 0.78, 0.36, 0.18))
			props_canvas.draw_circle(lpos, 10.0, Color("#ffe39b"))
		else:
			props_canvas.draw_circle(lpos, 9.0, Color("#566c88"))
		# Iron Bench
		props_canvas.draw_rect(Rect2(bp.x - 28, bp.y - 24, 62, 6), Color("#6d829e"))
		props_canvas.draw_rect(Rect2(bp.x - 24, bp.y - 44, 54, 4), Color("#546884"))
		props_canvas.draw_line(bp + Vector2(-22, 0), bp + Vector2(-22, -44), Color("#4a5d76"), 4.0)
		props_canvas.draw_line(bp + Vector2(28, 0), bp + Vector2(28, -44), Color("#4a5d76"), 4.0)

	# 5. Ancient Lore Tablets
	for lt in world_data.lore_tablets:
		var lp: Vector2 = lt.pos
		var poly := PackedVector2Array([
			lp + Vector2(-18, 0), lp + Vector2(-16, -54), lp + Vector2(0, -68),
			lp + Vector2(16, -54), lp + Vector2(18, 0),
		])
		props_canvas.draw_colored_polygon(poly, Color("#1c2638"))
		props_canvas.draw_polyline(poly + PackedVector2Array([poly[0]]), Color("#6888ab"), 2.0, true)
		var glow := 0.55 + sin(anim_time * 3.2) * 0.25
		props_canvas.draw_circle(lp + Vector2(0, -38), 6.0, Color(0.55, 0.88, 1.0, glow))
		props_canvas.draw_line(lp + Vector2(-8, -24), lp + Vector2(8, -24), Color(0.55, 0.88, 1.0, glow * 0.8), 2.0)
		props_canvas.draw_line(lp + Vector2(-6, -15), lp + Vector2(6, -15), Color(0.55, 0.88, 1.0, glow * 0.7), 2.0)

	# 6. Breakable Secret Walls (visibly cracked masonry!)
	for wid in breakable_bodies:
		if broken_walls.has(wid):
			continue
		var entry: Dictionary = breakable_bodies[wid]
		var r: Rect2 = entry.data.rect
		var col := Color("#3e5068") if float(entry.flash) > 0.0 else Color("#232f42")
		props_canvas.draw_rect(r, col)
		props_canvas.draw_rect(r, Color("#7090b2"), false, 2.0)
		# Jagged luminous fracture lines hinting it's breakable!
		var mid_x := r.position.x + r.size.x * 0.5
		props_canvas.draw_line(Vector2(r.position.x + 4, r.position.y + 20), Vector2(mid_x + 6, r.position.y + r.size.y * 0.4), Color("#8fd8ff"), 2.4)
		props_canvas.draw_line(Vector2(mid_x + 6, r.position.y + r.size.y * 0.4), Vector2(r.position.x + 8, r.position.y + r.size.y * 0.7), Color("#8fd8ff"), 2.4)
		props_canvas.draw_line(Vector2(mid_x + 6, r.position.y + r.size.y * 0.4), Vector2(r.end.x - 4, r.position.y + r.size.y * 0.58), Color("#6bb4dd"), 1.8)

	# 7. Shortcut Iron Gate & Lever + Boss Arena Seal Gate
	for gid in shortcut_bodies:
		var entry: Dictionary = shortcut_bodies[gid]
		var lpos: Vector2 = entry.data.lever_pos
		var opened := bool(entry.opened)
		# Lever
		props_canvas.draw_rect(Rect2(lpos.x - 14, lpos.y - 10, 28, 10), Color("#4c5f78"))
		var tilt := 16.0 if opened else -16.0
		props_canvas.draw_line(lpos + Vector2(0, -10), lpos + Vector2(tilt, -42), STYLE.GOLD, 4.0)
		props_canvas.draw_circle(lpos + Vector2(tilt, -42), 6.0, Color("#a8f0ff") if opened else STYLE.GOLD)
		if not opened:
			var gr: Rect2 = entry.data.gate_rect
			props_canvas.draw_rect(gr, Color("#1b2232"))
			for bx in [gr.position.x + 10, gr.position.x + 22, gr.position.x + 34]:
				props_canvas.draw_line(Vector2(bx, gr.position.y), Vector2(bx, gr.end.y), Color("#8ea6c2"), 4.0)
			props_canvas.draw_rect(gr, STYLE.GOLD, false, 2.0)

	if boss_sealed:
		var sr: Rect2 = world_data.boss.seal_gate_rect
		props_canvas.draw_rect(sr, Color(0.18, 0.08, 0.14, 0.85))
		for bx in [sr.position.x + 12, sr.position.x + 24, sr.position.x + 36]:
			props_canvas.draw_line(Vector2(bx, sr.position.y), Vector2(bx, sr.end.y), Color("#e6647a"), 4.0)

	# 8. World Pickups: Charms, Mask Shard & Essence Chests
	for pk in world_data.pickups:
		if collected_pickups.has(str(pk.id)):
			continue
		var pp: Vector2 = (pk.pos as Vector2) + Vector2(0, sin(anim_time * 3.8 + float(pk.pos.x)) * 6.0)
		if pk.type == "charm":
			var cdata := CHARMS.by_id(str(pk.charm_id))
			var col: Color = cdata.get("color", STYLE.ACCENT)
			props_canvas.draw_circle(pp, 26.0, Color(col.r, col.g, col.b, 0.22))
			props_canvas.draw_circle(pp, 13.0, col)
			props_canvas.draw_arc(pp, 15.0, 0.0, TAU, 24, Color.WHITE, 2.2, true)
		elif pk.type == "mask_shard":
			props_canvas.draw_circle(pp, 30.0, Color(0.88, 0.96, 1.0, 0.24))
			var poly := PackedVector2Array([
				pp + Vector2(0, -18), pp + Vector2(14, -6), pp + Vector2(10, 14),
				pp + Vector2(0, 20), pp + Vector2(-10, 14), pp + Vector2(-14, -6),
			])
			props_canvas.draw_colored_polygon(poly, Color("#f2f8ff"))
			props_canvas.draw_polyline(poly + PackedVector2Array([poly[0]]), Color("#86dcff"), 2.5, true)
		elif pk.type == "chest":
			var cp: Vector2 = pk.pos
			props_canvas.draw_rect(Rect2(cp.x - 20, cp.y - 24, 40, 24), Color("#263348"))
			props_canvas.draw_rect(Rect2(cp.x - 20, cp.y - 24, 40, 24), STYLE.GOLD, false, 2.5)
			props_canvas.draw_circle(cp + Vector2(0, -12), 4.0, STYLE.GOLD)

	# 9. Ashen Crown Victory Altar (rises in Throne of Ash after boss defeat!)
	if crown_unlocked:
		var cp: Vector2 = world_data.boss.crown_pos
		var hover := cp + Vector2(0, -48.0 + sin(anim_time * 3.5) * 7.0)
		props_canvas.draw_rect(Rect2(cp.x - 32, cp.y - 24, 64, 24), Color("#2a263f"))
		props_canvas.draw_rect(Rect2(cp.x - 32, cp.y - 24, 64, 24), STYLE.GOLD, false, 2.0)
		props_canvas.draw_circle(hover, 44.0, Color(0.95, 0.82, 0.42, 0.22))
		var crown := PackedVector2Array([
			hover + Vector2(-20, 10), hover + Vector2(-24, -12), hover + Vector2(-10, -2),
			hover + Vector2(0, -20), hover + Vector2(10, -2), hover + Vector2(24, -12),
			hover + Vector2(20, 10),
		])
		props_canvas.draw_colored_polygon(crown, STYLE.GOLD)
		props_canvas.draw_polyline(crown + PackedVector2Array([crown[0]]), Color.WHITE, 2.0, true)

	# 10. Active Player Soul Bolts & Enemy/Boss Projectiles
	for b in player_bolts:
		var bp: Vector2 = b.pos
		var dir := 1.0 if (b.vel as Vector2).x >= 0.0 else -1.0
		props_canvas.draw_circle(bp, 22.0, Color(0.45, 0.90, 1.0, 0.26))
		var spear := PackedVector2Array([
			bp + Vector2(dir * 26.0, 0),
			bp + Vector2(-dir * 16.0, -12.0),
			bp + Vector2(-dir * 8.0, 0),
			bp + Vector2(-dir * 16.0, 12.0),
		])
		props_canvas.draw_colored_polygon(spear, Color("#e4f9ff"))

	for ep in enemy_projectiles:
		var p: Vector2 = ep.pos
		var col: Color = ep.color
		props_canvas.draw_circle(p, 18.0, Color(col.r, col.g, col.b, 0.28))
		props_canvas.draw_circle(p, 9.5, col)
		props_canvas.draw_circle(p, 4.5, Color.WHITE)
