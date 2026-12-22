extends CanvasLayer

signal closed
const STYLE := preload("res://scripts/menu_style.gd")
var overlay: ColorRect
var panel: PanelContainer
var content: VBoxContainer
var scroll: ScrollContainer
var chrome: VBoxContainer
var _center: CenterContainer
var is_open := false
var _prior_pause := false
var _prior_focus: WeakRef


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 65
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.02, 0.04, 0.07, 0.74)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var center := CenterContainer.new()
	_center = center
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	panel = PanelContainer.new()
	STYLE.gothic_card(panel, Color(0.07, 0.095, 0.145, 0.97), 24)
	center.add_child(panel)
	chrome = VBoxContainer.new()
	chrome.add_theme_constant_override("separation", 14)
	panel.add_child(chrome)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	chrome.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	get_viewport().size_changed.connect(_layout)
	content.minimum_size_changed.connect(_layout)
	overlay.hide()


func _layout() -> void:
	if not is_instance_valid(panel):
		return
	var available := get_viewport().get_visible_rect().size - Vector2(28, 28)
	var margin := 10 if available.y < 200.0 else 24
	panel.add_theme_stylebox_override("panel", STYLE.card(Color(0.07, 0.095, 0.145, 0.97), margin))
	var chrome_h := float(margin * 2 + 68)
	var natural := content.get_combined_minimum_size().y + chrome_h
	var height := minf(minf(natural, 640.0), available.y)
	panel.custom_minimum_size = Vector2(minf(640.0, available.x), height)
	scroll.custom_minimum_size.y = maxf(24.0, height - chrome_h)


func heading(key: String) -> void:
	content.add_child(STYLE.ribbon(I18n.t(key), 30))


func add_close_button() -> Button:
	var button := STYLE.button(I18n.t("menu.close"))
	button.set_meta("audio_cue", "back")
	button.name = "CloseButton"
	button.pressed.connect(close_panel)
	chrome.add_child(button)
	_layout()
	return button


func open_panel() -> void:
	if is_open:
		return
	is_open = true
	_prior_pause = get_tree().paused
	_prior_focus = weakref(get_viewport().gui_get_focus_owner())
	get_tree().call_group("transient_input", "clear_input")
	get_tree().paused = true
	overlay.show()
	_layout()
	var first := content.find_next_valid_focus()
	if first != null:
		first.grab_focus()
	pop_in(overlay, panel)


static func pop_in(veil: CanvasItem, plaque: Control) -> void:
	var store := plaque.get_node_or_null("/root/TuningStore")
	if store != null and store.get_player_setting("reduced_motion") > 0.5:
		return
	if not plaque.is_inside_tree():
		return
	veil.modulate.a = 0.0
	plaque.pivot_offset = plaque.size * 0.5
	plaque.scale = Vector2(0.92, 0.92)
	var tween := plaque.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(veil, "modulate:a", 1.0, 0.14)
	tween.tween_property(plaque, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(_v: float): plaque.pivot_offset = plaque.size * 0.5, 0.0, 1.0, 0.22)


func close_panel() -> void:
	if not is_open:
		return
	is_open = false
	overlay.hide()
	get_tree().paused = _prior_pause
	get_tree().call_group("transient_input", "clear_input")
	var focused: Variant = _prior_focus.get_ref() if _prior_focus != null else null
	if is_instance_valid(focused) and focused is Control:
		focused.grab_focus()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()
