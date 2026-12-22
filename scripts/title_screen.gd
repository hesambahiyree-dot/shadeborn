extends Control
## Shadeborn Gothic Title Screen — Moonlit Cathedral Backdrop, Live Hero & Boss Silhouettes,
## English-Only Controls, Chronicles, Settings & Open Source Licenses.

const OpenSourceLicenses := preload("res://scripts/manus/open_source_licenses.gd")
const STYLE := preload("res://scripts/menu_style.gd")
const SETTINGS := preload("res://scripts/settings_panel.gd")
const LEADERBOARD := preload("res://scripts/leaderboard_panel.gd")
const HERO_TEX := preload("res://assets/shadeborn/hero_idle.png")
const BOSS_TEX := preload("res://assets/shadeborn/boss_warden.png")

var starting := false
var _time := 0.0
var _motes: Array[Dictionary] = []

var _start_button: Button
var _name_entry: LineEdit
var _name_error: Label
var _controls_hint: Label
var _modal: CanvasLayer = null


func _ready() -> void:
	GameAudio.begin_title()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9012
	for i in 48:
		_motes.append({
			"x": rng.randf_range(0.0, 1600.0),
			"y": rng.randf_range(0.0, 900.0),
			"r": rng.randf_range(1.2, 3.2),
			"spd": rng.randf_range(10.0, 26.0),
			"phase": rng.randf_range(0.0, TAU),
		})
	_build_ui()
	ViewportPolicy.input_mode_changed.connect(_sync_hint)
	_sync_hint()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return

	# Deep gothic moonlight sky gradient
	var top := Color("#070a12")
	var bot := Color("#162338")
	var bands := 14
	for i in bands:
		var t := float(i) / float(bands)
		draw_rect(Rect2(0, t * vp.y, vp.x, vp.y / float(bands) + 2.0), top.lerp(bot, t))

	# Grand Moonlit Cathedral Rose Window centered behind lockup
	var rc := Vector2(vp.x * 0.5, vp.y * 0.28)
	var rr := minf(vp.x, vp.y) * 0.26
	draw_circle(rc, rr * 1.45, Color(0.45, 0.78, 1.0, 0.07))
	draw_circle(rc, rr, Color(0.68, 0.88, 1.0, 0.11))
	draw_arc(rc, rr, 0.0, TAU, 48, Color("#1d2a40"), 8.0, true)
	draw_arc(rc, rr * 0.58, 0.0, TAU, 36, Color("#1d2a40"), 5.0, true)
	for k in 8:
		var ang := float(k) * PI * 0.25
		draw_line(rc, rc + Vector2(cos(ang), sin(ang)) * rr, Color("#1a2538"), 4.0)

	# Framing Gothic Pillars
	var pillar_col := Color(0.05, 0.08, 0.14, 0.82)
	draw_rect(Rect2(vp.x * 0.04, 0, 52, vp.y), pillar_col)
	draw_rect(Rect2(vp.x * 0.96 - 52, 0, 52, vp.y), pillar_col)
	draw_arc(Vector2(vp.x * 0.5, vp.y * 0.22), vp.x * 0.44, PI, TAU, 36, pillar_col, 24.0, true)

	# Carved obsidian floor ledges framing left & right character showcases
	var floor_y := vp.y * 0.86
	draw_rect(Rect2(0, floor_y, vp.x, vp.y - floor_y + 10), Color("#0d121c"))
	draw_line(Vector2(0, floor_y), Vector2(vp.x, floor_y), Color("#4f749c"), 3.0)

	# Showcase Characters on wide/standard viewports (left: Shadeborn Vessel, right: Sovereign of Ash)
	if vp.x >= 720.0:
		var reduced := TuningStore.get_value("reduced_motion") > 0.5
		var bob := 0.0 if reduced else sin(_time * 2.4) * 5.0
		var hero_h := clampf(vp.y * 0.34, 150.0, 260.0)
		var hero_sz := Vector2(hero_h, hero_h)
		var hero_pos := Vector2(vp.x * 0.17 - hero_sz.x * 0.5, floor_y - hero_sz.y + 8.0 + bob)
		draw_circle(hero_pos + hero_sz * Vector2(0.5, 0.55), hero_h * 0.42, Color(0.45, 0.85, 1.0, 0.10))
		draw_texture_rect(HERO_TEX, Rect2(hero_pos, hero_sz), false)

		var boss_h := clampf(vp.y * 0.46, 200.0, 340.0)
		var boss_sz := Vector2(boss_h, boss_h)
		var boss_pos := Vector2(vp.x * 0.83 - boss_sz.x * 0.5, floor_y - boss_sz.y + 12.0 - bob * 0.7)
		draw_circle(boss_pos + boss_sz * Vector2(0.5, 0.52), boss_h * 0.42, Color(0.88, 0.34, 0.46, 0.09))
		draw_set_transform(boss_pos + boss_sz * 0.5, 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(BOSS_TEX, Rect2(-boss_sz * 0.5, boss_sz), false, Color(0.92, 0.94, 1.0, 0.95))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Drifting Pale Ash Motes
	var reduced := TuningStore.get_value("reduced_motion") > 0.5
	var t_off := 0.0 if reduced else _time
	for m in _motes:
		var mx := fposmod(float(m.x) + sin(t_off * 0.6 + float(m.phase)) * 20.0, vp.x)
		var my := fposmod(float(m.y) - t_off * float(m.spd), vp.y)
		draw_circle(Vector2(mx, my), float(m.r), Color(0.75, 0.90, 1.0, 0.42))


func _build_ui() -> void:
	var root_v := VBoxContainer.new()
	root_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_v.alignment = BoxContainer.ALIGNMENT_CENTER
	root_v.add_theme_constant_override("separation", 18)
	add_child(root_v)

	# Title Lockup
	var lockup := VBoxContainer.new()
	lockup.alignment = BoxContainer.ALIGNMENT_CENTER
	lockup.add_theme_constant_override("separation", 2)
	root_v.add_child(lockup)

	var title := Label.new()
	title.name = "GameTitle"
	title.text = I18n.t("game.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	STYLE.display(title, 76, Color("#eef6ff"), Color("#0a1424"), 14)
	lockup.add_child(title)

	var sub := STYLE.label(I18n.t("game.subtitle"), 19)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", STYLE.ACCENT)
	sub.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10, 0.95))
	sub.add_theme_constant_override("outline_size", 6)
	lockup.add_child(sub)

	# Centered Obsidian Menu Card
	var center := CenterContainer.new()
	root_v.add_child(center)

	var card := PanelContainer.new()
	card.name = "TitleCard"
	card.custom_minimum_size = Vector2(410, 0)
	card.add_theme_stylebox_override("panel", STYLE.card(Color(0.06, 0.09, 0.15, 0.92), 22))
	center.add_child(card)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)

	var name_lbl := STYLE.label(I18n.t("title.player_name"), 13)
	name_lbl.add_theme_color_override("font_color", STYLE.MUTED)
	body.add_child(name_lbl)

	_name_entry = LineEdit.new()
	_name_entry.name = "PlayerName"
	_name_entry.text = SaveStore.player_name()
	_name_entry.max_length = SaveStore.NAME_LIMIT
	_name_entry.custom_minimum_size.y = 42
	_name_entry.add_theme_font_override("font", STYLE.BOLD)
	_name_entry.add_theme_font_size_override("font_size", 18)
	_name_entry.add_theme_color_override("font_color", STYLE.INK)
	_name_entry.add_theme_stylebox_override("normal", STYLE.plate(Color("#121a2a"), 10))
	_name_entry.add_theme_stylebox_override("focus", STYLE.plate(Color("#18243a"), 10))
	_name_entry.text_changed.connect(func(_v: String): _name_error.hide())
	_name_entry.text_submitted.connect(func(_v: String): start_game())
	body.add_child(_name_entry)

	_name_error = STYLE.label(I18n.t("title.name_invalid"), 14)
	_name_error.add_theme_color_override("font_color", STYLE.CRIMSON)
	_name_error.hide()
	body.add_child(_name_error)

	_start_button = STYLE.button(I18n.t("title.play"), true)
	_start_button.name = "StartButton"
	_start_button.custom_minimum_size.y = 56
	_start_button.add_theme_font_size_override("font_size", 22)
	_start_button.pressed.connect(start_game)
	body.add_child(_start_button)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	body.add_child(grid)

	for pair in [
		["title.controls", _open_controls],
		["title.leaderboard", _open_leaderboard],
		["title.settings", _open_settings],
	]:
		var btn := STYLE.button(I18n.t(pair[0]), false)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 42
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(pair[1])
		grid.add_child(btn)

	# Bottom Footer: Controls Strip + Open Source Licenses
	var footer := HBoxContainer.new()
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 20
	footer.offset_right = -20
	footer.offset_top = -48
	footer.offset_bottom = -12
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 16)
	add_child(footer)

	_controls_hint = STYLE.label(I18n.t("title.hint_desktop"), 13)
	_controls_hint.add_theme_color_override("font_color", Color("#9ab4d0"))
	footer.add_child(_controls_hint)

	var lic_btn := STYLE.quiet_button(I18n.t("ui.open_source_licenses"))
	lic_btn.name = "OpenSourceLicensesButton"
	lic_btn.pressed.connect(OpenSourceLicenses.open.bind(self))
	footer.add_child(lic_btn)

	_start_button.grab_focus()


func _sync_hint() -> void:
	if is_instance_valid(_controls_hint):
		_controls_hint.text = I18n.t("title.hint_touch" if ViewportPolicy.touch_mode else "title.hint_desktop")


func _open_controls() -> void:
	if is_instance_valid(_modal):
		return
	_modal = CanvasLayer.new()
	_modal.layer = 35
	add_child(_modal)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.02, 0.04, 0.08, 0.80)
	_modal.add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(680.0, get_viewport_rect().size.x - 32.0), 0)
	panel.add_theme_stylebox_override("panel", STYLE.card(Color(0.07, 0.10, 0.16, 0.98), 22))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(STYLE.ribbon(I18n.t("controls.title"), 24, Color("#152033")))

	var rows := [
		["controls.move", "controls.move_desc"],
		["controls.jump", "controls.jump_desc"],
		["controls.slash", "controls.slash_desc"],
		["controls.parry", "controls.parry_desc"],
		["controls.dash", "controls.dash_desc"],
		["controls.spells", "controls.spells_desc"],
		["controls.bench", "controls.bench_desc"],
	]
	for pair in rows:
		var rp := PanelContainer.new()
		rp.add_theme_stylebox_override("panel", STYLE.plate(Color(0.10, 0.14, 0.22, 0.9), 8))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		rp.add_child(v)
		var h := STYLE.label(I18n.t(pair[0]), 15)
		h.add_theme_font_override("font", STYLE.BOLD)
		h.add_theme_color_override("font_color", STYLE.ACCENT)
		v.add_child(h)
		var d := STYLE.label(I18n.t(pair[1]), 13)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
		box.add_child(rp)

	var close_btn := STYLE.button(I18n.t("menu.close"), true)
	close_btn.custom_minimum_size.y = 44
	close_btn.pressed.connect(func():
		if is_instance_valid(_modal):
			_modal.queue_free()
			_modal = null
		_start_button.grab_focus()
	)
	box.add_child(close_btn)
	close_btn.grab_focus()


func _open_panel(script: Script) -> void:
	if is_instance_valid(_modal):
		return
	_modal = script.new()
	add_child(_modal)
	_modal.open_panel()


func _open_settings() -> void:
	_open_panel(SETTINGS)


func _open_leaderboard() -> void:
	_open_panel(LEADERBOARD)


func start_game() -> void:
	if starting or is_instance_valid(_modal):
		return
	if not SaveStore.set_player_name(_name_entry.text):
		_name_error.show()
		_name_entry.grab_focus()
		GameAudio.play_ui(&"invalid")
		return
	starting = true
	GameAudio.begin_game()
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_instance_valid(_modal):
		_modal.queue_free()
		_modal = null
		_start_button.grab_focus()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("start") and not is_instance_valid(_modal):
		var focused := get_viewport().gui_get_focus_owner()
		if focused == null or focused == _start_button:
			start_game()
			get_viewport().set_input_as_handled()
