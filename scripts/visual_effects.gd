extends Node2D
## Shadeborn gothic combat VFX: directional slash arcs, parry shockwaves,
## Shade Dash ghost trails, Descending Dive pillars, hit sparks, floating callouts,
## hit-stop freeze frames, micro screen-shake, and atmospheric cathedral vignette.

const STYLE := preload("res://scripts/menu_style.gd")
const MAX_PARTICLES := 140
const MAX_ARCS := 16
const MAX_RINGS := 14
const MAX_GHOSTS := 14
const MAX_CALLOUTS := 10

var particles: Array[Dictionary] = []
var arcs: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var ghosts: Array[Dictionary] = []
var pillars: Array[Dictionary] = []
var callouts: Array[Dictionary] = []

var shake_intensity := 0.0
var shake_offset := Vector2.ZERO
var flash_alpha := 0.0
var flash_color := Color.WHITE
var hitstop_timer := 0.0

var _vignette_layer: CanvasLayer
var _vignette_rect: ColorRect
var _flash_rect: ColorRect
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 45
	_rng.randomize()
	_build_overlay()


func _build_overlay() -> void:
	_vignette_layer = CanvasLayer.new()
	_vignette_layer.layer = 18
	add_child(_vignette_layer)

	_vignette_rect = ColorRect.new()
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.24;
uniform vec3 tint : source_color = vec3(0.03, 0.06, 0.11);
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float dist = dot(uv, uv);
	float vig = smoothstep(0.38, 1.68, dist) * intensity * 1.65;
	COLOR = vec4(tint, clamp(vig, 0.0, 0.78));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_vignette_rect.material = mat
	_vignette_layer.add_child(_vignette_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1, 1, 1, 0)
	_vignette_layer.add_child(_flash_rect)


func reduced_motion() -> bool:
	var store := get_node_or_null("/root/TuningStore")
	return store != null and store.get_value("reduced_motion") > 0.5


func particle_density() -> float:
	var store := get_node_or_null("/root/TuningStore")
	return clampf(store.get_value("particles_density"), 0.0, 1.0) if store != null else 1.0


func trigger_hitstop(duration: float) -> void:
	if reduced_motion():
		return
	hitstop_timer = maxf(hitstop_timer, duration)


func trigger_shake(amount: float) -> void:
	if reduced_motion():
		return
	shake_intensity = maxf(shake_intensity, amount)


func trigger_flash(color: Color, alpha: float = 0.28) -> void:
	if reduced_motion():
		return
	flash_color = color
	flash_alpha = maxf(flash_alpha, alpha)


func spawn_slash_arc(pos: Vector2, angle: float, radius: float, color: Color = Color("#e8f6ff"), charged: bool = false) -> void:
	if arcs.size() >= MAX_ARCS:
		arcs.pop_front()
	arcs.append({
		"pos": pos,
		"angle": angle,
		"radius": radius,
		"color": color,
		"charged": charged,
		"life": 0.16 if not charged else 0.24,
		"max_life": 0.16 if not charged else 0.24,
	})
	queue_redraw()


func spawn_ring(pos: Vector2, start_r: float, end_r: float, color: Color, width: float = 5.0, duration: float = 0.26) -> void:
	if rings.size() >= MAX_RINGS:
		rings.pop_front()
	rings.append({
		"pos": pos,
		"start_r": start_r,
		"end_r": end_r,
		"color": color,
		"width": width,
		"life": duration,
		"max_life": duration,
	})
	queue_redraw()


func spawn_ghost(texture: Texture2D, pos: Vector2, scale_vec: Vector2, flip_h: bool, tint: Color = Color(0.28, 0.56, 0.86, 0.55)) -> void:
	if texture == null or reduced_motion():
		return
	if ghosts.size() >= MAX_GHOSTS:
		ghosts.pop_front()
	ghosts.append({
		"tex": texture,
		"pos": pos,
		"scale": scale_vec,
		"flip_h": flip_h,
		"tint": tint,
		"life": 0.22,
		"max_life": 0.22,
	})
	queue_redraw()


func spawn_soul_pillar(pos: Vector2, width: float, height: float, color: Color = Color("#86e2ff"), duration: float = 0.34) -> void:
	pillars.append({
		"pos": pos,
		"width": width,
		"height": height,
		"color": color,
		"life": duration,
		"max_life": duration,
	})
	queue_redraw()


func spawn_burst(pos: Vector2, color: Color, count: int = 12, speed: float = 240.0, gravity: float = 480.0) -> void:
	var n := roundi(float(count) * particle_density())
	if reduced_motion():
		n = mini(n, 4)
	for i in n:
		if particles.size() >= MAX_PARTICLES:
			particles.pop_front()
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(speed * 0.35, speed)
		var life := _rng.randf_range(0.18, 0.44)
		particles.append({
			"pos": pos + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"gravity": gravity,
			"size": _rng.randf_range(2.5, 6.0),
			"color": color,
			"life": life,
			"max_life": life,
		})
	queue_redraw()


func spawn_callout(pos: Vector2, text: String, color: Color = Color("#a8ebff")) -> void:
	if callouts.size() >= MAX_CALLOUTS:
		callouts.pop_front()
	callouts.append({
		"pos": pos,
		"text": text,
		"color": color,
		"life": 0.85,
		"max_life": 0.85,
	})
	queue_redraw()


func reset_effects() -> void:
	particles.clear()
	arcs.clear()
	rings.clear()
	ghosts.clear()
	pillars.clear()
	callouts.clear()
	shake_intensity = 0.0
	shake_offset = Vector2.ZERO
	flash_alpha = 0.0
	hitstop_timer = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	var store := get_node_or_null("/root/TuningStore")
	if _vignette_rect != null and store != null:
		var enabled: bool = float(store.get_value("filter_enabled")) > 0.5
		_vignette_rect.visible = enabled
		var mat := _vignette_rect.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("intensity", store.get_value("filter_intensity"))

	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - delta)

	if shake_intensity > 0.05 and not reduced_motion():
		shake_offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * shake_intensity
		shake_intensity = move_toward(shake_intensity, 0.0, 48.0 * delta)
	else:
		shake_intensity = 0.0
		shake_offset = Vector2.ZERO

	if flash_alpha > 0.005:
		flash_alpha = move_toward(flash_alpha, 0.0, 2.4 * delta)
		_flash_rect.color = Color(flash_color.r, flash_color.g, flash_color.b, flash_alpha)
	else:
		flash_alpha = 0.0
		_flash_rect.color = Color(1, 1, 1, 0)

	var dirty := false
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life -= delta
		if p.life <= 0.0:
			particles.remove_at(i)
		else:
			p.vel.y += float(p.gravity) * delta
			p.pos += p.vel * delta
		dirty = true

	for i in range(arcs.size() - 1, -1, -1):
		arcs[i].life -= delta
		if arcs[i].life <= 0.0:
			arcs.remove_at(i)
		dirty = true

	for i in range(rings.size() - 1, -1, -1):
		rings[i].life -= delta
		if rings[i].life <= 0.0:
			rings.remove_at(i)
		dirty = true

	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].life -= delta
		if ghosts[i].life <= 0.0:
			ghosts.remove_at(i)
		dirty = true

	for i in range(pillars.size() - 1, -1, -1):
		pillars[i].life -= delta
		if pillars[i].life <= 0.0:
			pillars.remove_at(i)
		dirty = true

	for i in range(callouts.size() - 1, -1, -1):
		callouts[i].life -= delta
		callouts[i].pos.y -= 42.0 * delta
		if callouts[i].life <= 0.0:
			callouts.remove_at(i)
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	for g in ghosts:
		var t := clampf(float(g.life) / float(g.max_life), 0.0, 1.0)
		var tex: Texture2D = g.tex
		var sz := tex.get_size() * (g.scale as Vector2)
		var rect := Rect2((g.pos as Vector2) - Vector2(sz.x * 0.5, sz.y), sz)
		var col: Color = g.tint
		col.a *= t
		if g.flip_h:
			draw_set_transform(Vector2(g.pos.x, g.pos.y - sz.y * 0.5), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(tex, rect, false, col)

	for pil in pillars:
		var t := clampf(float(pil.life) / float(pil.max_life), 0.0, 1.0)
		var w: float = float(pil.width) * (0.4 + 0.6 * t)
		var h: float = float(pil.height)
		var base: Vector2 = pil.pos
		var col: Color = pil.color
		draw_rect(Rect2(base.x - w * 0.5, base.y - h, w, h), Color(col.r, col.g, col.b, 0.35 * t))
		draw_rect(Rect2(base.x - w * 0.22, base.y - h, w * 0.44, h), Color(1.0, 1.0, 1.0, 0.78 * t))

	for a in arcs:
		var t := clampf(float(a.life) / float(a.max_life), 0.0, 1.0)
		var center: Vector2 = a.pos
		var ang: float = float(a.angle)
		var rad: float = float(a.radius) * (1.08 - 0.12 * t)
		var col: Color = a.color
		var span := 1.45 if a.charged else 1.25
		var thick := (18.0 if a.charged else 11.0) * t
		draw_arc(center, rad, ang - span * 0.5, ang + span * 0.5, 22, Color(col.r, col.g, col.b, 0.45 * t), thick * 1.9, true)
		draw_arc(center, rad, ang - span * 0.46, ang + span * 0.46, 22, Color(1.0, 1.0, 1.0, 0.95 * t), thick, true)

	for r in rings:
		var t := clampf(float(r.life) / float(r.max_life), 0.0, 1.0)
		var rad := lerpf(float(r.end_r), float(r.start_r), t)
		var col: Color = r.color
		draw_arc(r.pos, rad, 0.0, TAU, 40, Color(col.r, col.g, col.b, t * 0.9), maxf(1.5, float(r.width) * t), true)

	for p in particles:
		var t := clampf(float(p.life) / float(p.max_life), 0.0, 1.0)
		var col: Color = p.color
		draw_circle(p.pos, float(p.size) * (0.4 + 0.6 * t), Color(col.r, col.g, col.b, t))

	for c in callouts:
		var t := clampf(float(c.life) / float(c.max_life), 0.0, 1.0)
		var col: Color = c.color
		var font := STYLE.BOLD
		var text: String = c.text
		var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
		var pos := (c.pos as Vector2) - Vector2(sz.x * 0.5, 0)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0.03, 0.05, 0.09, t))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(col.r, col.g, col.b, t))
