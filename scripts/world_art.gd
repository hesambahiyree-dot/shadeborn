extends Node2D
## Shadeborn 3-Biome Gothic Parallax Backdrop, Carved Terrain & Ambient Atmosphere.
## Smoothly transitions between Weeping Sanctum, Luminous Fungal Caverns, and The Obsidian Spire.

var camera_pos := Vector2(640, 1140)
var active_biome := "ruins"
var platforms: Array[Dictionary] = []
var world_time := 0.0

var _bg_layer: CanvasLayer
var _bg_canvas: Control
var _motes: Array[Dictionary] = []
var _biome_blend := Vector3(1.0, 0.0, 0.0)


func _ready() -> void:
	z_index = -10
	_bg_layer = CanvasLayer.new()
	_bg_layer.layer = -5
	add_child(_bg_layer)
	_bg_canvas = Control.new()
	_bg_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_canvas.draw.connect(_draw_backdrop)
	_bg_layer.add_child(_bg_canvas)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4077
	for i in 55:
		_motes.append({
			"x": rng.randf_range(0.0, 1600.0),
			"y": rng.randf_range(0.0, 900.0),
			"r": rng.randf_range(1.2, 3.4),
			"speed": rng.randf_range(10.0, 28.0),
			"phase": rng.randf_range(0.0, TAU),
		})


func configure(world_platforms: Array[Dictionary]) -> void:
	platforms = world_platforms
	queue_redraw()


func update_view(cam_pos: Vector2, biome: String, delta: float) -> void:
	camera_pos = cam_pos
	active_biome = biome
	world_time += delta
	var target := Vector3(1, 0, 0)
	if biome == "fungal":
		target = Vector3(0, 1, 0)
	elif biome == "spire":
		target = Vector3(0, 0, 1)
	_biome_blend = _biome_blend.lerp(target, clampf(delta * 3.0, 0.0, 1.0))
	if is_instance_valid(_bg_canvas):
		_bg_canvas.queue_redraw()
	queue_redraw()


func _draw_backdrop() -> void:
	var vp := _bg_canvas.get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return

	var top_ruins := Color("#080c14")
	var bot_ruins := Color("#152236")
	var top_fungal := Color("#061319")
	var bot_fungal := Color("#10323a")
	var top_spire := Color("#090812")
	var bot_spire := Color("#1d1b30")

	var top_col := top_ruins * _biome_blend.x + top_fungal * _biome_blend.y + top_spire * _biome_blend.z
	var bot_col := bot_ruins * _biome_blend.x + bot_fungal * _biome_blend.y + bot_spire * _biome_blend.z

	var bands := 14
	for i in bands:
		var t := float(i) / float(bands)
		var c := top_col.lerp(bot_col, t)
		_bg_canvas.draw_rect(Rect2(0, t * vp.y, vp.x, vp.y / float(bands) + 2.0), c)

	var px_far := fposmod(-camera_pos.x * 0.08, 360.0)
	var py_far := clampf(-camera_pos.y * 0.04, -80.0, 40.0)

	if _biome_blend.z > 0.08:
		var rose_c := Vector2(vp.x * 0.56, vp.y * 0.32)
		var a := _biome_blend.z
		_bg_canvas.draw_circle(rose_c, 195.0, Color(0.55, 0.78, 0.98, 0.06 * a))
		_bg_canvas.draw_circle(rose_c, 130.0, Color(0.70, 0.88, 1.0, 0.11 * a))
		_bg_canvas.draw_arc(rose_c, 128.0, 0.0, TAU, 48, Color(0.14, 0.18, 0.28, 0.85 * a), 8.0, true)
		_bg_canvas.draw_arc(rose_c, 74.0, 0.0, TAU, 36, Color(0.14, 0.18, 0.28, 0.85 * a), 5.0, true)
		for k in 8:
			var ang := float(k) * PI * 0.25
			_bg_canvas.draw_line(rose_c, rose_c + Vector2(cos(ang), sin(ang)) * 128.0, Color(0.12, 0.15, 0.24, 0.8 * a), 4.0)
		var beam := PackedVector2Array([
			rose_c + Vector2(-90, 40),
			rose_c + Vector2(90, 20),
			Vector2(rose_c.x + 260, vp.y),
			Vector2(rose_c.x - 190, vp.y),
		])
		_bg_canvas.draw_colored_polygon(beam, Color(0.65, 0.85, 1.0, 0.045 * a))

	var arch_alpha := clampf(_biome_blend.x + _biome_blend.z, 0.0, 1.0)
	if arch_alpha > 0.05:
		var arch_col := Color(0.06, 0.09, 0.15, 0.72 * arch_alpha)
		for idx in range(-1, int(vp.x / 360.0) + 3):
			var bx := px_far + float(idx) * 360.0
			_bg_canvas.draw_rect(Rect2(bx, 0, 46, vp.y), arch_col)
			_bg_canvas.draw_arc(Vector2(bx + 180.0, 190.0 + py_far), 160.0, PI, TAU, 24, arch_col, 18.0, true)
			var lant_pos := Vector2(bx + 180.0, 155.0 + py_far + sin(world_time * 1.4 + float(idx)) * 3.0)
			_bg_canvas.draw_line(Vector2(bx + 180.0, 0), lant_pos, Color(0.12, 0.17, 0.26, 0.6 * arch_alpha), 2.0)
			_bg_canvas.draw_circle(lant_pos, 18.0, Color(0.45, 0.80, 1.0, 0.10 * arch_alpha))
			_bg_canvas.draw_circle(lant_pos, 4.5, Color(0.84, 0.96, 1.0, 0.65 * arch_alpha))

	if _biome_blend.y > 0.05:
		var fa := _biome_blend.y
		var px_mid := fposmod(-camera_pos.x * 0.16, 420.0)
		for idx in range(-1, int(vp.x / 420.0) + 3):
			var mx := px_mid + float(idx) * 420.0 + 110.0
			var stem_h := 180.0 + float((idx * 73) % 90)
			var cap_r := 66.0 + float((idx * 41) % 34)
			var base_y := vp.y + 10.0
			var top_y := base_y - stem_h
			_bg_canvas.draw_rect(Rect2(mx - 14.0, top_y, 28.0, stem_h), Color(0.05, 0.14, 0.18, 0.8 * fa))
			_bg_canvas.draw_circle(Vector2(mx, top_y), cap_r * 1.45, Color(0.18, 0.85, 0.82, 0.07 * fa))
			_bg_canvas.draw_arc(Vector2(mx, top_y + 14.0), cap_r, PI, TAU, 24, Color(0.24, 0.86, 0.82, 0.34 * fa), cap_r * 0.52, true)
			_bg_canvas.draw_arc(Vector2(mx, top_y + 14.0), cap_r, PI, TAU, 24, Color(0.65, 0.98, 0.94, 0.45 * fa), 3.0, true)
			var vx := mx + 185.0
			var vh := 130.0 + float((idx * 53) % 80)
			_bg_canvas.draw_line(Vector2(vx, 0), Vector2(vx, vh), Color(0.18, 0.58, 0.58, 0.35 * fa), 2.0)
			_bg_canvas.draw_circle(Vector2(vx, vh), 5.0, Color(0.60, 1.0, 0.92, 0.65 * fa))

	var px_near := fposmod(-camera_pos.x * 0.18, 520.0)
	var near_col := Color(0.04, 0.06, 0.10, 0.58)
	for idx in range(-1, int(vp.x / 520.0) + 3):
		var nx := px_near + float(idx) * 520.0
		_bg_canvas.draw_rect(Rect2(nx, vp.y * 0.52, 68, vp.y * 0.5), near_col)
		_bg_canvas.draw_rect(Rect2(nx - 10, vp.y * 0.50, 88, 18), Color(0.12, 0.18, 0.28, 0.45))

	var store := get_node_or_null("/root/TuningStore")
	var density := clampf(store.get_value("particles_density"), 0.0, 1.0) if store != null else 1.0
	var reduced: bool = store != null and float(store.get_value("reduced_motion")) > 0.5
	var mote_count := roundi(float(_motes.size()) * density)
	var mote_col := Color(0.75, 0.88, 1.0, 0.38) * _biome_blend.x + Color(0.45, 1.0, 0.90, 0.52) * _biome_blend.y + Color(0.85, 0.90, 1.0, 0.42) * _biome_blend.z
	for i in mote_count:
		var m: Dictionary = _motes[i]
		var t_off := 0.0 if reduced else world_time
		var mx := fposmod(float(m.x) - camera_pos.x * 0.22 + sin(t_off * 0.7 + float(m.phase)) * 22.0, vp.x)
		var my := fposmod(float(m.y) - t_off * float(m.speed) - camera_pos.y * 0.12, vp.y)
		_bg_canvas.draw_circle(Vector2(mx, my), float(m.r), mote_col)


func _draw() -> void:
	var view_rect := Rect2(camera_pos - Vector2(960, 620), Vector2(1920, 1240))
	for p in platforms:
		var r: Rect2 = p.rect
		if not view_rect.intersects(r):
			continue
		var biome: String = str(p.get("biome", "ruins"))
		var fill := Color("#161d2b")
		var rim := Color("#4f6885")
		var inner := Color("#0e131e")
		var glow := Color("#6cc8f5")
		if biome == "fungal":
			fill = Color("#112329")
			rim = Color("#398b88")
			inner = Color("#0a161b")
			glow = Color("#58f0d8")
		elif biome == "spire":
			fill = Color("#171525")
			rim = Color("#6f739c")
			inner = Color("#0d0c17")
			glow = Color("#b8c8ff")

		draw_rect(r, fill)
		if r.size.x > 16 and r.size.y > 16:
			draw_rect(r.grow(-5.0), inner)

		if r.size.y >= 40.0:
			var step_y := 34.0
			var y := r.position.y + 28.0
			var row_i := 0
			while y < r.end.y - 8.0:
				draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), Color(rim.r, rim.g, rim.b, 0.14), 1.0)
				var step_x := 64.0
				var x := r.position.x + (32.0 if row_i % 2 == 1 else 0.0)
				while x < r.end.x - 6.0:
					draw_line(Vector2(x, y - step_y + 2), Vector2(x, y), Color(rim.r, rim.g, rim.b, 0.12), 1.0)
					x += step_x
				y += step_y
				row_i += 1

		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, minf(6.0, r.size.y)), rim)
		draw_line(Vector2(r.position.x + 2, r.position.y + 1.5), Vector2(r.end.x - 2, r.position.y + 1.5), Color(glow.r, glow.g, glow.b, 0.55), 2.0)
		draw_rect(r, Color(rim.r, rim.g, rim.b, 0.55), false, 2.0)
