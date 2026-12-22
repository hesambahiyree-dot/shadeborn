extends SceneTree
## Shadeborn Automated Gameplay & Integration Verification Suite.

const GAME_FONT_PATH := "res://assets/template/fonts/ui_regular.tres"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame

	# 1. Verify bundled Nunito UI font
	var lbl := Label.new()
	root.add_child(lbl)
	var font := lbl.get_theme_font("font")
	lbl.free()
	if font == null or font.resource_path != GAME_FONT_PATH:
		_fail("bundled UI font failed to load")
		return

	# 2. Verify Title Screen boot
	var title_scene := load("res://scenes/title_screen.tscn") as PackedScene
	var game_scene := load("res://scenes/game.tscn") as PackedScene
	if title_scene == null or game_scene == null:
		_fail("required scene failed to load")
		return

	var title := title_scene.instantiate()
	root.add_child(title)
	for i in 4:
		await process_frame
	title.queue_free()
	await process_frame

	# 3. Verify Game Scene boot & core entities
	var game := game_scene.instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame

	var player := get_first_node_in_group("player") as CharacterBody2D
	if player == null:
		_fail("Shadeborn player was not spawned")
		return
	var enemies := get_nodes_in_group("enemy")
	if enemies.size() < 10:
		_fail("expected interconnected world enemies, found %d" % enemies.size())
		return
	var boss := get_first_node_in_group("boss")
	if boss == null:
		_fail("Sovereign of Ash boss was not created")
		return

	# 4. Movement right/left & Full Jump verification
	var start_x := player.global_position.x
	Input.action_press("move_right")
	await create_timer(0.32).timeout
	Input.action_release("move_right")
	if player.global_position.x - start_x < 40.0:
		_fail("player did not move right")
		return

	var floor_y := player.global_position.y
	var min_y := floor_y
	Input.action_press("jump")
	var jt := create_timer(0.65)
	while jt.time_left > 0.0:
		await process_frame
		min_y = minf(min_y, player.global_position.y)
	Input.action_release("jump")
	if floor_y - min_y < 120.0:
		_fail("player jump height too low: %.1f" % (floor_y - min_y))
		return

	# 5. Shade Dash burst verification
	var dash_start_x := player.global_position.x
	Input.action_press("dash")
	await process_frame
	Input.action_release("dash")
	await create_timer(0.22).timeout
	if absf(player.global_position.x - dash_start_x) < 70.0:
		_fail("Shade Dash did not propel player")
		return

	# 6. Precision Parry deflection & +Soul verification
	var hp_before: int = player.get("hp")
	var soul_before: int = player.get("soul")
	Input.action_press("parry")
	await process_frame
	Input.action_release("parry")
	await process_frame
	var parry_res: StringName = player.call("try_receive_hit", 1, player.global_position + Vector2(30, 0), true)
	if parry_res != &"parried":
		_fail("Precision Parry failed to deflect strike: %s" % str(parry_res))
		return
	if int(player.get("hp")) != hp_before or int(player.get("soul")) <= soul_before:
		_fail("Precision Parry did not protect HP or award Soul")
		return
	await create_timer(0.15).timeout

	# 7. Soul Bolt spell cast verification
	var soul_pre_bolt: int = player.get("soul")
	Input.action_press("spell")
	await physics_frame
	await physics_frame
	Input.action_release("spell")
	await process_frame
	if int(player.get("soul")) >= soul_pre_bolt or game.get("player_bolts").is_empty():
		_fail("Soul Bolt spell did not fire or spend Soul")
		return

	# 8. Breakable Wall secret destruction
	game.call("_damage_breakable_wall", "wall_bell_secret", 3)
	if not game.get("broken_walls").has("wall_bell_secret"):
		_fail("Breakable wall did not shatter")
		return

	# 9. Boss Activation & Phase 2 Transition
	boss.call("activate")
	if not bool(boss.get("active")):
		_fail("Boss did not activate")
		return
	boss.call("take_damage", 20, player.global_position)
	if int(boss.get("phase")) != 2:
		_fail("Boss did not enter Phase 2 Awakened at <= 50% HP")
		return

	# 10. Full Map & Pause Menu flow
	game.call("open_full_map")
	await process_frame
	if not paused or game.get("active_modal") == null:
		_fail("Full Auto-Map modal did not open")
		return
	game.call("_close_modal")
	await process_frame

	current_scene = game
	var pause_menu := game.get_node_or_null("PauseMenu")
	pause_menu.call("open_menu")
	await process_frame
	if not paused:
		_fail("Pause menu did not pause game")
		return
	pause_menu.call("close_menu")
	await process_frame
	if paused:
		_fail("Pause menu did not resume game")
		return

	print("[SHADEBORN_SMOKE_PASS] boot, movement, jump, Shade Dash, Precision Parry, Soul Bolt, secrets, 2-phase boss, map & pause verified!")
	root.get_node("GameAudio").stop_game()
	OS.delay_msec(120)
	await process_frame
	quit(0)


func _fail(msg: String) -> void:
	push_error("[SHADEBORN_SMOKE_FAIL] " + msg)
	quit(1)
