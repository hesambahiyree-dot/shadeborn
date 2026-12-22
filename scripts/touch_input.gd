extends Node
## Floating joystick, with one owned pointer; action fingers never steal it.
const MAX_RADIUS := 72.0
const DEAD_ZONE := 0.15
var vector := Vector2.ZERO
var _active := false
var _pointer_index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _ring: Control
var enabled := true
var action_buttons: Dictionary = {}
var excluded_controls: Array[Control] = []
var _action_pointers: Dictionary = {}
func _ready() -> void:
	add_to_group("transient_input")
	get_viewport().size_changed.connect(clear_input)
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_joystick)
	layer.add_child(_ring)
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		for button: Button in action_buttons:
			if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
				# ScreenTouch owns these actions; do not arm a second GUI press.
				get_viewport().set_input_as_handled()
				return
	if not enabled or get_tree().paused:
		clear_input()
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			if event.index == _pointer_index: _end()
			_action_pointers.erase(event.index)
			return
		if not event.pressed:
			if event.index == _pointer_index:
				_end()
			elif not _action_pointers.has(event.index):
				return
			_action_pointers.erase(event.index)
			get_viewport().set_input_as_handled()
		elif not _action_pointers.has(event.index):
			for button: Button in action_buttons:
				if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
					_action_pointers[event.index] = true
					get_viewport().set_input_as_handled()
					# Native GUI mouse emulation cannot route independent fingers.
					action_buttons[button].call()
					return
	elif event is InputEventScreenDrag and _active and event.index == _pointer_index:
		_update(event.position)
		get_viewport().set_input_as_handled()
func _unhandled_input(event: InputEvent) -> void:
	if not enabled or get_tree().paused:
		clear_input()
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			if event.index == _pointer_index: _end()
			return
		if event.pressed and not _active:
			_begin(event.index, event.position)
		elif not event.pressed and event.index == _pointer_index:
			_end()
	elif event is InputEventScreenDrag:
		if _active and event.index == _pointer_index: _update(event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not _active: _begin(-1, event.position)
			elif not event.pressed and _active and _pointer_index == -1: _end()
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _active and _pointer_index == -1:
		_update(event.position)
func _begin(index: int, position: Vector2) -> void:
	if not get_viewport().get_visible_rect().has_point(position): return
	for control in excluded_controls:
		if is_instance_valid(control) and control.is_visible_in_tree() and control.get_global_rect().has_point(position): return
	_active = true
	_pointer_index = index
	_origin = position
	_knob = position
	vector = Vector2.ZERO
	_redraw()
func _radius() -> float:
	return clampf(get_viewport().get_visible_rect().size.x * 0.15, 48.0, MAX_RADIUS)
func _update(position: Vector2) -> void:
	var offset := (position - _origin) / _radius()
	vector = Vector2.ZERO if offset.length() < DEAD_ZONE else offset.limit_length(1.0)
	_knob = _origin + offset.limit_length(1.0) * _radius()
	_redraw()
func _end() -> void:
	_active = false
	_pointer_index = -1
	vector = Vector2.ZERO
	_redraw()
func clear_input() -> void:
	_end()
	_action_pointers.clear()
func _redraw() -> void:
	if is_instance_valid(_ring): _ring.queue_redraw()
func _draw_joystick() -> void:
	if not _active: return
	var radius := _radius()
	_ring.draw_circle(_origin, radius, Color(0.06, 0.10, 0.16, 0.38))
	_ring.draw_arc(_origin, radius, 0, TAU, 64, Color(0.55, 0.82, 0.98, 0.85), 2.5, true)
	_ring.draw_circle(_knob, 20, Color(0.84, 0.94, 1.0, 0.92))
	_ring.draw_arc(_knob, 20, 0, TAU, 40, Color(0.18, 0.45, 0.65, 0.95), 2.0, true)
func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		clear_input()
