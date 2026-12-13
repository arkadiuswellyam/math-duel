class_name UiTheme
extends RefCounted
## Shared visual factory for all screens: colors, styleboxes, buttons, labels,
## panels, and layout helpers. Every screen builds its widgets through here so
## the look stays consistent and styling changes happen in one place.

const GOLD := Color(1.0, 0.8, 0.25)
const GREEN := Color(0.25, 0.8, 0.35)
const RED := Color(0.95, 0.35, 0.35)
const WHITE := Color(1, 1, 1)


static func stylebox(bg: Color, border: Color, radius := 14, border_w := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


static func apply_button_style(b: Button, base: Color, disabled_font := Color(0.85, 0.85, 0.85)) -> void:
	b.add_theme_stylebox_override("normal", stylebox(base, base.darkened(0.35)))
	b.add_theme_stylebox_override("hover", stylebox(base.lightened(0.18), base.lightened(0.05)))
	b.add_theme_stylebox_override("pressed", stylebox(base.lightened(0.22), GOLD))
	b.add_theme_stylebox_override("disabled", stylebox(base.darkened(0.45), base.darkened(0.6)))
	b.add_theme_stylebox_override("focus", stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
	b.add_theme_color_override("font_color", WHITE)
	b.add_theme_color_override("font_hover_color", WHITE)
	b.add_theme_color_override("font_pressed_color", WHITE)
	b.add_theme_color_override("font_disabled_color", disabled_font)


static func make_button(text: String, base: Color, font_size := 34, min_size := Vector2(340, 72)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	apply_button_style(b, base)
	return b


static func make_label(text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", maxi(6, size / 7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Sets anchors and offsets in one call.
static func place(c: Control, al: float, at: float, ar: float, ab: float,
		ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


static func full_rect(c: Control) -> void:
	place(c, 0, 0, 1, 1, 0, 0, 0, 0)


## Full-screen translucent dim used as the backdrop of overlay screens.
static func dim() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.03, 0.09, 0.62)
	full_rect(r)
	return r


## A centered panel with a vertical box inside.
## Returns {"center": CenterContainer, "vbox": VBoxContainer}.
static func centered_panel(min_w: float) -> Dictionary:
	var center := CenterContainer.new()
	full_rect(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",
		stylebox(Color(0.08, 0.1, 0.22, 0.97), GOLD, 18, 3))
	panel.custom_minimum_size = Vector2(min_w, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)
	return {"center": center, "vbox": vbox}


static func hbox_center(vbox: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	vbox.add_child(h)
	return h


static func make_bar(pos: Vector2, size: Vector2, fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = pos
	bar.size = size
	bar.min_value = 0
	bar.max_value = 10
	bar.value = 10
	bar.step = 0.1
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", stylebox(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.8), 10, 2))
	bar.add_theme_stylebox_override("fill", stylebox(fill, fill.darkened(0.3), 10, 1))
	return bar
