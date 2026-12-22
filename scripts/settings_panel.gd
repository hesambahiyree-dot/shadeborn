extends "res://scripts/menu_modal.gd"

var _display_tabs: Array[Button] = []


func _ready() -> void:
	super._ready()
	heading("settings.title")
	for bus: StringName in [&"Master", &"Music", &"SFX", &"UI"]:
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 4)
		content.add_child(group)
		var caption := STYLE.label(I18n.t("settings.audio." + String(bus).to_lower()), 16)
		caption.add_theme_font_override("font", STYLE.BOLD)
		caption.add_theme_color_override("font_color", STYLE.MUTED)
		group.add_child(caption)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		group.add_child(row)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = GameAudio.get_bus_volume(bus)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(120, 44)
		slider.accessibility_name = caption.text
		_style_slider(slider)
		slider.value_changed.connect(func(value: float): GameAudio.set_bus_volume(bus, value))
		row.add_child(slider)
		var mute := CheckButton.new()
		mute.text = I18n.t("settings.mute")
		mute.button_pressed = GameAudio.is_bus_muted(bus)
		mute.custom_minimum_size.y = 44
		_style_toggle(mute)
		mute.toggled.connect(func(value: bool): GameAudio.set_bus_muted(bus, value))
		row.add_child(mute)

	var motion := CheckButton.new()
	motion.text = I18n.t("settings.reduced_motion")
	motion.custom_minimum_size.y = 44
	_style_toggle(motion)
	motion.button_pressed = TuningStore.get_player_setting("reduced_motion") > 0.5
	motion.toggled.connect(func(value: bool): TuningStore.set_player_setting("reduced_motion", 1.0 if value else 0.0))
	content.add_child(motion)

	var display_caption := STYLE.label(I18n.t("settings.display"), 16)
	display_caption.add_theme_font_override("font", STYLE.BOLD)
	display_caption.add_theme_color_override("font_color", STYLE.MUTED)
	content.add_child(display_caption)

	var tabs := GridContainer.new()
	tabs.name = "DisplayTabs"
	tabs.columns = 2
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 8)
	content.add_child(tabs)
	var group := ButtonGroup.new()
	var current := int(TuningStore.get_player_setting("display_mode"))
	for index in 2:
		var tab := STYLE.button(I18n.t("tuning.display.fixed" if index == 0 else "tuning.display.adaptive"), index == current)
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.set_pressed_no_signal(index == current)
		tab.pressed.connect(func():
			TuningStore.set_player_setting("display_mode", float(index))
			for i in _display_tabs.size():
				_style_tab(_display_tabs[i], i == index))
		tabs.add_child(tab)
		_display_tabs.append(tab)
	add_close_button()


func _style_tab(tab: Button, active: bool) -> void:
	tab.add_theme_stylebox_override("normal", STYLE._gothic_btn_style(Color("#1b3f58") if active else STYLE.SLATE, STYLE.ACCENT if active else Color(0.42, 0.56, 0.72, 0.65), 2 if active else 1))


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#131c2b")
	track.border_color = Color(0.36, 0.50, 0.65, 0.65)
	track.set_border_width_all(1)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	slider.add_theme_stylebox_override("slider", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = STYLE.ACCENT
	fill.border_color = Color("#9ee0ff")
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)


func _style_toggle(toggle: CheckButton) -> void:
	toggle.add_theme_font_size_override("font_size", 16)
	toggle.add_theme_font_override("font", STYLE.MEDIUM)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(key, STYLE.INK)
