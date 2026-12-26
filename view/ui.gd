class_name Ui
extends RefCounted
## Small builders shared by every screen, so they all look alike.

const INK := Color("33291f")
const PAPER := Color("fbf4e4")
const RED := Color("b23a2a")
const GREEN := Color("4d7d3a")


static func panel(parent: Node, pos: Vector2, margin := 13) -> PanelContainer:
	var p := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.set_corner_radius_all(9)
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin * 0.55
	box.content_margin_bottom = margin * 0.55
	p.add_theme_stylebox_override("panel", box)
	p.position = pos
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


static func label(parent: Node, size: int, color := INK) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -size / 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 7)


static func button(parent: Node, text: String, size := 24) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = RED.lightened(0.12) if state == "hover" else RED
		if state == "focus":
			box.draw_center = false
			box.border_color = INK
			box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		box.content_margin_left = size
		box.content_margin_right = size
		box.content_margin_top = 6 if size > 17 else 2
		box.content_margin_bottom = 6 if size > 17 else 2
		b.add_theme_stylebox_override(state, box)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, PAPER)
	parent.add_child(b)
	return b


static func wide(l: Label, width: float) -> Label:
	l.custom_minimum_size.x = width
	return l


static func clear(box: Node) -> void:
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()


static func rupees(v: float) -> String:
	var n := str(absi(roundi(v)))
	if n.length() > 3:
		n = n.left(-3) + "," + n.right(3)
	return ("-" if v < -0.5 else "") + "Rs" + n
