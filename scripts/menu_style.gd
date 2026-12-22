extends RefCounted
## Obsidian & Pale Silver Gothic UI kit for Shadeborn.
## Retains the template's bundled Nunito + Noto Sans SC + display font resources.

const INK := Color("#ebf2fa")
const CREAM := Color("#121824")
const OBSIDIAN := Color("#0c1018")
const SLATE := Color("#192334")
const SLATE_HOVER := Color("#23324a")
const ACCENT := Color("#5ec8f2")
const ACCENT_DEEP := Color("#286a8c")
const GOLD := Color("#e4be73")
const CRIMSON := Color("#d95367")
const STITCH := Color("#536d8a")
const WOOL := Color("#172030")
const COCOA := Color("#dce8f6")
const MUTED := Color("#8da4bd")

const FONT := preload("res://assets/template/fonts/ui_regular.tres")
const MEDIUM := preload("res://assets/template/fonts/ui_medium.tres")
const BOLD := preload("res://assets/template/fonts/ui_bold.tres")
const DISPLAY := preload("res://assets/template/fonts/display/display_title.tres")
const HEADING := preload("res://assets/template/fonts/display/display_heading.tres")
const SMALL_HEADING := preload("res://assets/template/fonts/display/display_small.tres")


static func heading_font(font_size: int) -> Font:
	return HEADING if font_size >= 28 else SMALL_HEADING


static func plate(color: Color = CREAM, margin: int = 22) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(10)
	style.set_content_margin_all(margin)
	style.border_color = STITCH
	style.set_border_width_all(2)
	return style


static func card(color: Color = Color(0.075, 0.10, 0.15, 0.96), margin: int = 24) -> StyleBoxFlat:
	var style := plate(color, margin)
	style.set_corner_radius_all(14)
	style.border_color = Color(0.45, 0.62, 0.78, 0.75)
	style.set_border_width_all(2)
	style.shadow_color = Color(0.0, 0.02, 0.06, 0.65)
	style.shadow_size = 24
	style.shadow_offset = Vector2(0, 10)
	style.anti_aliasing_size = 1.2
	return style


static func pill(color: Color, h_margin: int = 14, v_margin: int = 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(999)
	style.content_margin_left = h_margin
	style.content_margin_right = h_margin
	style.content_margin_top = v_margin
	style.content_margin_bottom = v_margin
	return style


static func _variant(font: Font) -> FontVariation:
	if font is FontVariation:
		return (font as FontVariation).duplicate() as FontVariation
	var variation := FontVariation.new()
	variation.base_font = font
	return variation


static func tracked(font: Font, latin_spacing: int) -> Font:
	if latin_spacing == 0:
		return font
	var variation := _variant(font)
	variation.spacing_glyph = latin_spacing
	return variation


static func trimmed(base: Font, font_size: int, top_em: float, bottom_em: float) -> FontVariation:
	var variation := _variant(base)
	variation.spacing_top = -roundi(font_size * top_em)
	variation.spacing_bottom = -roundi(font_size * bottom_em)
	return variation


static func label(text: String, font_size: int = 18) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", HEADING if font_size >= 28 else MEDIUM)
	node.add_theme_color_override("font_color", INK)
	node.add_theme_font_size_override("font_size", font_size)
	return node


static func display(node: Label, font_size: int, fill: Color = INK, outline: Color = OBSIDIAN, outline_size: int = 8) -> Label:
	node.add_theme_font_override("font", tracked(trimmed(DISPLAY, font_size, 0.28, 0.30), 4))
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", fill)
	node.add_theme_color_override("font_outline_color", outline)
	node.add_theme_constant_override("outline_size", outline_size)
	node.add_theme_color_override("font_shadow_color", Color(0.22, 0.62, 0.88, 0.35))
	node.add_theme_constant_override("shadow_offset_x", 0)
	node.add_theme_constant_override("shadow_offset_y", 3)
	node.add_theme_constant_override("shadow_outline_size", outline_size)
	return node


static func heading(text: String, font_size: int = 32) -> Label:
	var node := Label.new()
	node.text = text
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_override("font", tracked(trimmed(heading_font(font_size), font_size, 0.18, 0.22), 2))
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", INK)
	return node


static func _gothic_btn_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_w)
	style.set_corner_radius_all(8)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.anti_aliasing_size = 1.0
	return style


static func button(text: String, primary: bool = false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(0, 48)
	node.add_theme_font_override("font", BOLD if primary else MEDIUM)
	node.add_theme_font_size_override("font_size", 20 if primary else 17)
	if primary:
		node.add_theme_stylebox_override("normal", _gothic_btn_style(Color("#1b3f58"), ACCENT, 2))
		node.add_theme_stylebox_override("hover", _gothic_btn_style(Color("#245778"), Color("#a6e4ff"), 2))
		node.add_theme_stylebox_override("pressed", _gothic_btn_style(Color("#143146"), ACCENT, 2))
		node.add_theme_stylebox_override("hover_pressed", _gothic_btn_style(Color("#245778"), Color("#a6e4ff"), 2))
	else:
		node.add_theme_stylebox_override("normal", _gothic_btn_style(SLATE, Color(0.42, 0.56, 0.72, 0.65), 1))
		node.add_theme_stylebox_override("hover", _gothic_btn_style(SLATE_HOVER, ACCENT, 2))
		node.add_theme_stylebox_override("pressed", _gothic_btn_style(Color("#121a28"), ACCENT, 2))
		node.add_theme_stylebox_override("hover_pressed", _gothic_btn_style(SLATE_HOVER, ACCENT, 2))
	var focus := _gothic_btn_style(Color(0.18, 0.35, 0.50, 0.45), Color("#b4e8ff"), 2)
	focus.set_expand_margin_all(2)
	node.add_theme_stylebox_override("focus", focus)
	node.add_theme_stylebox_override("disabled", _gothic_btn_style(Color(0.10, 0.13, 0.18, 0.6), Color(0.3, 0.38, 0.48, 0.35), 1))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(key, Color("#f2f8ff") if primary else INK)
	node.add_theme_color_override("font_disabled_color", Color(INK, 0.4))
	node.accessibility_name = text
	return node


static func menu_item(node: Button) -> Button:
	node.custom_minimum_size.y = maxf(node.custom_minimum_size.y, 44.0)
	return node


static func gothic_card(panel: Control, color: Color = Color(0.075, 0.10, 0.15, 0.96), margin: int = 24) -> StyleBoxFlat:
	var style := card(color, margin)
	panel.add_theme_stylebox_override("panel", style)
	return style


static func felt_card(panel: Control, color: Color = Color(0.075, 0.10, 0.15, 0.96), margin: int = 24, _thread: Color = STITCH) -> StyleBoxFlat:
	return gothic_card(panel, color, margin)


static func ribbon(text: String, font_size: int = 34, _color: Color = ACCENT, label_name: String = "") -> PanelContainer:
	var holder := PanelContainer.new()
	holder.name = "Ribbon"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.11, 0.17, 0.25, 0.9)
	box.border_color = Color(0.45, 0.72, 0.90, 0.65)
	box.border_width_top = 1
	box.border_width_bottom = 2
	box.border_width_left = 0
	box.border_width_right = 0
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	holder.add_theme_stylebox_override("panel", box)
	var lbl := Label.new()
	if not label_name.is_empty():
		lbl.name = label_name
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", tracked(trimmed(heading_font(font_size), font_size, 0.16, 0.20), 3))
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", INK)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	holder.add_child(lbl)
	return holder


static func quiet_button(text: String) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(0, 44)
	node.add_theme_font_override("font", MEDIUM)
	node.add_theme_font_size_override("font_size", 14)
	var states := {"normal": 0.55, "hover": 0.80, "pressed": 0.90, "hover_pressed": 0.90}
	for state: String in states:
		node.add_theme_stylebox_override(state, quiet_face(states[state]))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(key, MUTED if key == "font_color" else INK)
	var focus := pill(Color.TRANSPARENT)
	focus.draw_center = false
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	node.add_theme_stylebox_override("focus", focus)
	node.accessibility_name = text
	return node


static func quiet_face(alpha: float) -> StyleBoxFlat:
	var style := pill(Color(0.08, 0.12, 0.18, alpha), 14, 6)
	style.set_corner_radius_all(8)
	style.border_color = Color(0.45, 0.65, 0.82, 0.35)
	style.set_border_width_all(1)
	return style
