extends Node
## Bound the logical game surface, not the browser window or CSS canvas.
## Godot owns letterboxing and the corresponding input coordinate transform.

signal safe_area_changed
signal input_mode_changed
const BASE_SIZE := Vector2i(1280, 720)
const MIN_ASPECT := 1.0
const MAX_ASPECT := 16.0 / 6.0

var safe_insets := Vector4.ZERO
var touch_mode := false
var input_method := "keyboard"
var _safe_callback: JavaScriptObject
var _last_window_size := Vector2i.ZERO
var _display_mode := 0
var _world_scale := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_mode = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	if OS.has_feature("web"):
		touch_mode = touch_mode or bool(JavaScriptBridge.eval("Boolean(window.__manusSafeInsets && window.__manusSafeInsets.touch)", true))
		_safe_callback = JavaScriptBridge.create_callback(_on_web_safe_area)
		JavaScriptBridge.get_interface("window").addEventListener("manus-safe-insets-changed", _safe_callback)
	input_method = "touch" if touch_mode else "keyboard"
	get_viewport().size_changed.connect(_refresh_safe_area)
	_update_size()
	_bind_settings.call_deferred()


func _process(_delta: float) -> void:
	# With KEEP, physical resize need not emit the viewport's size_changed.
	if get_tree().root.size != _last_window_size:
		_update_size()


func _update_size() -> void:
	var window := get_tree().root
	if window.size.x <= 0 or window.size.y <= 0:
		return
	_last_window_size = window.size
	var css := _viewport_css_size(window)
	var physical_aspect := css.x / css.y
	var portrait_touch := touch_mode and physical_aspect < 1.0
	var adaptive := touch_mode or _display_mode == 1
	var aspect := clampf(physical_aspect, 0.4 if portrait_touch else MIN_ASPECT, MAX_ASPECT) if adaptive else 16.0 / 9.0
	# Portrait touch keeps a 720-unit world width so the cat remains readable;
	# non-touch desktop retains the Fixed 16:9 / Adaptive [1.0..16/6] contract.
	var design_width := 720.0 if portrait_touch else float(BASE_SIZE.x)
	var design := Vector2(design_width, design_width / aspect)
	if aspect >= float(BASE_SIZE.x) / BASE_SIZE.y:
		design = Vector2(float(BASE_SIZE.y) * aspect, BASE_SIZE.y)
	# Keep UI text/touch targets at CSS pixels on smaller and high-DPR windows.
	# The camera uses this uniform ratio to retain the exact authored world view.
	_world_scale = minf(1.0, minf(css.x / design.x, css.y / design.y))
	var logical_size := Vector2i(roundi(design.x * _world_scale), roundi(design.y * _world_scale))
	if window.content_scale_size != logical_size:
		window.content_scale_size = logical_size
	_refresh_safe_area()


func _viewport_css_size(window: Window) -> Vector2:
	if OS.has_feature("web"):
		var payload: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.__manusSafeInsets || {})", true)))
		if payload is Dictionary:
			var w := float(payload.get("cssWidth", 0))
			var h := float(payload.get("cssHeight", 0))
			if w > 0.0 and h > 0.0:
				return Vector2(w, h)
		return Vector2(window.size) / maxf(DisplayServer.screen_get_scale(), 1.0)
	return Vector2(window.size)


func world_scale() -> float:
	return _world_scale


func _bind_settings() -> void:
	var store := get_node("/root/TuningStore")
	store.value_changed.connect(_on_setting_changed)
	_on_setting_changed("display_mode", store.get_value("display_mode"))


func _on_setting_changed(key: String, value: float) -> void:
	if key != "display_mode":
		return
	_display_mode = clampi(roundi(value), 0, 1)
	_update_size()

func _input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var editing := focus is LineEdit or focus is TextEdit
	var next := input_method
	if event is InputEventScreenTouch:
		if event.canceled: return
		next = "touch"
	elif event is InputEventScreenDrag:
		next = "touch"
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		next = "gamepad"
	elif event is InputEventKey:
		if editing or event.physical_keycode == KEY_NONE: return
		next = "keyboard"
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		next = "keyboard"
	if next == input_method: return
	input_method = next
	touch_mode = next == "touch"
	_update_size()
	input_mode_changed.emit()

func _on_web_safe_area(_arguments: Array) -> void:
	_update_size()

func _refresh_safe_area() -> void:
	var insets := Vector4.ZERO
	var logical := get_viewport().get_visible_rect().size
	if OS.has_feature("web"):
		var payload: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(window.__manusSafeInsets || {})", true)))
		if payload is Dictionary:
			var css := Vector2(float(payload.get("cssWidth", 0)), float(payload.get("cssHeight", 0)))
			if css.x > 0 and css.y > 0 and logical.x > 0 and logical.y > 0:
				var scale_factor := minf(css.x / logical.x, css.y / logical.y)
				var margin := (css - logical * scale_factor) * 0.5
				insets = Vector4(maxf(0, float(payload.get("left", 0)) - margin.x), maxf(0, float(payload.get("top", 0)) - margin.y), maxf(0, float(payload.get("right", 0)) - margin.x), maxf(0, float(payload.get("bottom", 0)) - margin.y)) / scale_factor
	elif OS.has_feature("android") or OS.has_feature("ios"):
		var safe := DisplayServer.get_display_safe_area()
		var screen := Vector2(DisplayServer.screen_get_size())
		if screen.x > 0 and screen.y > 0:
			var scale_factor := minf(screen.x / logical.x, screen.y / logical.y)
			var margin := (screen - logical * scale_factor) * 0.5
			insets = Vector4(maxf(0, safe.position.x - margin.x), maxf(0, safe.position.y - margin.y), maxf(0, screen.x - safe.end.x - margin.x), maxf(0, screen.y - safe.end.y - margin.y)) / scale_factor
	if not safe_insets.is_equal_approx(insets):
		safe_insets = insets
		safe_area_changed.emit()

func _exit_tree() -> void:
	if OS.has_feature("web") and _safe_callback != null:
		JavaScriptBridge.get_interface("window").removeEventListener("manus-safe-insets-changed", _safe_callback)
		_safe_callback = null
