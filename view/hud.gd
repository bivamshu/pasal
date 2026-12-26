class_name Hud
extends CanvasLayer
## Everything drawn on top of the shop. Reads the simulation, never changes it.

signal start_pressed(pace: float)
signal next_day_pressed
signal resume_pressed

const INK := Color("33291f")
const PAPER := Color("fbf4e4")
const RED := Color("b23a2a")
const GREEN := Color("4d7d3a")

var sim: GameSim
var camera: Camera3D
var paint := Control.new()
var _top: Label
var _goal: Label
var _goal_box: PanelContainer
var _prompt: Label
var _prompt_box: PanelContainer
var _toast: Label
var _toast_time := 0.0
var _card: PanelContainer
var _card_title: Label
var _card_steps: VBoxContainer
var _card_status: Label
var _spot: Label
var _overlay: ColorRect
var _overlay_box: VBoxContainer
var _fps: Label
var _floats: Array[Dictionary] = []


func setup(the_sim: GameSim, cam: Camera3D) -> void:
	sim = the_sim
	camera = cam
	paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_draw_world)
	add_child(paint)

	var top_box := _panel(self, Vector2(16, 14))
	_top = _label(top_box, 22)
	_goal_box = _panel(self, Vector2(16, 70))
	_goal = _label(_goal_box, 19)

	_prompt_box = _panel(self, Vector2.ZERO)
	_prompt_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 26)
	_prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt = _label(_prompt_box, 22)

	_toast = _label(self, 26, PAPER)
	_outline(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 92)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_card = _panel(self, Vector2.ZERO)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 286
	_card.add_child(col)
	_card_title = _label(col, 26, RED)
	_card_steps = VBoxContainer.new()
	col.add_child(_card_steps)
	col.add_child(HSeparator.new())
	_card_status = _label(col, 18)
	_card_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_status.custom_minimum_size = Vector2(286, 76)

	_spot = _label(self, 21, PAPER)
	_outline(_spot)
	_fps = _label(self, 16, PAPER)
	_outline(_fps)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 10)
	_fps.visible = false

	_overlay = ColorRect.new()
	_overlay.color = Color(0.14, 0.11, 0.09, 0.62)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var sheet := _panel(center, Vector2.ZERO, 26)
	_overlay_box = VBoxContainer.new()
	_overlay_box.custom_minimum_size.x = 560
	_overlay_box.add_theme_constant_override("separation", 7)
	sheet.add_child(_overlay_box)


func overlay_open() -> bool:
	return _overlay.visible


func close_overlay() -> void:
	_overlay.visible = false


func show_start() -> void:
	_clear_overlay()
	_line("पसल", 64, RED)
	_line("Your first tea and momo shop. This is a plain test version: only the cooking and serving are ready.", 20)
	_line("WASD  walk      E  use or pick up      Q  put down or step back\nMouse  cook      Wheel  zoom, or change the flame      Z, C  turn the view", 18, INK.lightened(0.2))
	_line("How busy should the street be?", 22)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_overlay_box.add_child(row)
	for o: Array in [["Calm", 1.5], ["Normal", 1.0], ["Busy", 0.75]]:
		var b := _button(row, o[0])
		b.pressed.connect(func() -> void: start_pressed.emit(o[1]))
		if o[0] == "Normal":
			b.grab_focus()


func show_pause() -> void:
	_clear_overlay()
	_line("Paused", 40, RED)
	_line("WASD  walk      E  use or pick up      Q  put down or step back\nMouse  cook      Wheel  zoom, or change the flame      Z, C  turn the view", 18, INK.lightened(0.2))
	var b := _button(_overlay_box, "Back to the shop")
	b.pressed.connect(func() -> void: resume_pressed.emit())
	b.grab_focus()


func show_summary() -> void:
	_clear_overlay()
	var s := sim.stats
	_line("Day %d is over" % sim.day, 38, RED)
	_line("Served %d of %d customers" % [s.served, s.expected], 22)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_box.add_child(grid)
	for row: Array in [["Sales", s.revenue], ["Tips", s.tips], ["Ingredients", -s.costs], ["Kept today", s.profit], ["Cash in hand", sim.cash]]:
		_label(grid, 20).text = row[0]
		var v := _label(grid, 20, GREEN if row[1] >= 0 else RED)
		v.text = rupees(row[1])
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_overlay_box.add_child(HSeparator.new())
	var said: Array = s.comments.duplicate()
	said.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score < b.score)
	var picks: Array = said if said.size() <= 3 else [said[-1], said[0], said[1]]
	for c: Dictionary in picks:
		_line("%s: “%s”" % [c.name, c.text], 19, GREEN if c.score >= 0.6 else RED)
	_overlay_box.add_child(HSeparator.new())
	_line(s.lever, 21)
	var b := _button(_overlay_box, "Open again tomorrow")
	b.pressed.connect(func() -> void: next_day_pressed.emit())
	b.grab_focus()


static func rupees(v: float) -> String:
	return ("-" if v < -0.5 else "") + "Rs%d" % absi(roundi(v))


func toast(text: String, seconds := 2.4) -> void:
	_toast.text = text
	_toast_time = seconds


func float_text(at: Vector3, text: String, color: Color) -> void:
	_floats.append({"at": at, "text": text, "color": color, "age": 0.0})


func refresh(dt: float, station: Station, prompt: String, goal: String, mouse: Vector2) -> void:
	var state := "getting ready"
	if sim.phase == GameSim.Phase.OPEN:
		var left := sim.to_arrive + sim.customers.filter(func(c: Customer) -> bool: return c.satisfaction < 0.0).size()
		state = "%d still to serve" % left
	_top.text = "Day %d      %s      %s" % [sim.day, rupees(sim.cash), state]
	_goal.text = goal
	_goal_box.visible = goal != "" and station == null and not overlay_open()
	_goal_box.reset_size()
	_prompt.text = prompt
	_prompt_box.visible = prompt != "" and not overlay_open()
	_toast_time -= dt
	_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
	_card.visible = station != null
	_spot.visible = false
	if station != null:
		_fill_card(station)
		if station.hovered != "":
			_spot.visible = true
			_spot.text = station.spots[station.hovered].label
			var at := camera.unproject_position(station.to_global(station.spots[station.hovered].pos))
			_spot.reset_size()
			var edge := paint.size.x - _spot.size.x - 12.0
			_spot.position = Vector2(clampf(at.x - _spot.size.x / 2, 320.0, maxf(edge, 320.0)), mouse.y - 70)
	for f in _floats:
		f.age += dt
	_floats = _floats.filter(func(f: Dictionary) -> bool: return f.age < 2.2)
	if _fps.visible:
		_fps.text = "%d fps   %d draw calls" % [Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	paint.queue_redraw()


func toggle_fps() -> void:
	_fps.visible = not _fps.visible


func _fill_card(station: Station) -> void:
	_card_title.text = station.title
	var list := station.steps()
	while _card_steps.get_child_count() < list.size():
		_label(_card_steps, 19)
	var current := true
	for i in _card_steps.get_child_count():
		var l := _card_steps.get_child(i) as Label
		l.visible = i < list.size()
		if not l.visible:
			continue
		var done: bool = list[i].done
		l.text = ("%d.  " % (i + 1)) + list[i].text
		var color := INK.lightened(0.45)
		if done:
			color = GREEN
		elif current:
			color = RED
			current = false
		l.add_theme_color_override("font_color", color)
	_card_status.text = station.status()


# --- Drawn on the world -----------------------------------------------------

func _draw_world() -> void:
	if overlay_open():
		return
	var slip_x := paint.size.x - 16.0
	for c in sim.customers:
		if c.state == Customer.State.LEAVING or c.state == Customer.State.GONE:
			continue
		var head := camera.unproject_position(Vector3(c.pos.x, 1.75, c.pos.y))
		var close: bool = (camera as IsoCamera).close_up
		if c.state == Customer.State.WAITING:
			if not close:
				_bubble(head, c)
			slip_x -= 150.0
			_slip(Vector2(slip_x, 14), c)
		elif not close and c.state == Customer.State.QUEUE and c.patience < c.patience_max:
			_bubble(head, c)
		elif not close and c.state == Customer.State.ORDERING:
			_say(head, "...")
		elif not close and c.state == Customer.State.EATING:
			_say(head, Quality.word(c.satisfaction))
	for f in _floats:
		var p := camera.unproject_position(f.at) - Vector2(0, f.age * 34.0)
		var color: Color = f.color
		color.a = clampf((2.2 - f.age) * 1.5, 0.0, 1.0)
		_write(p, f.text, 24, color, true)


func _patience_color(k: float) -> Color:
	return RED.lerp(Color("d9a02c"), clampf(k * 2.0, 0, 1)).lerp(GREEN, clampf(k * 2.0 - 1.0, 0, 1))


func _bubble(at: Vector2, c: Customer) -> void:
	var k := c.patience_left()
	var shake := sin(Time.get_ticks_msec() * 0.03) * 2.5 if k < 0.25 else 0.0
	at += Vector2(shake, -26)
	paint.draw_circle(at, 25, PAPER, true, -1.0, true)
	paint.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 22), at + Vector2(7, 22), at + Vector2(0, 34)]), PAPER)
	paint.draw_arc(at, 22, -PI / 2, -PI / 2 + TAU * maxf(k, 0.01), 32, _patience_color(k), 5.0, true)
	if c.state == Customer.State.QUEUE:
		_write(at + Vector2(0, 8), "?", 26, INK, false)
	else:
		_icon(at, c.order, 0.82)


func _slip(at: Vector2, c: Customer) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.set_corner_radius_all(7)
	paint.draw_style_box(box, Rect2(at, Vector2(142, 52)))
	_icon(at + Vector2(24, 25), c.order, 0.72)
	paint.draw_string(_font(), at + Vector2(48, 25), c.display_name, HORIZONTAL_ALIGNMENT_LEFT, 88, 17, INK)
	var k := c.patience_left()
	paint.draw_rect(Rect2(at + Vector2(48, 34), Vector2(84, 8)), INK.lightened(0.7))
	paint.draw_rect(Rect2(at + Vector2(48, 34), Vector2(84 * k, 8)), _patience_color(k))


func _icon(at: Vector2, kind: String, s: float) -> void:
	if kind == "tea":
		paint.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -8) * s, at + Vector2(10, -8) * s, at + Vector2(7, 13) * s, at + Vector2(-7, 13) * s]), Color("b07443"))
		paint.draw_line(at + Vector2(-11, -8) * s, at + Vector2(11, -8) * s, INK, 2.5 * s, true)
		for x: float in [-4.0, 4.0]:
			paint.draw_line(at + Vector2(x, -12) * s, at + Vector2(x + 2, -18) * s, INK.lightened(0.4), 2.0 * s, true)
		return
	paint.draw_line(at + Vector2(-17, 11) * s, at + Vector2(17, 11) * s, INK, 3.0 * s, true)
	for x: float in [-9.0, 9.0, 0.0]:
		var p := at + Vector2(x, 3 if x != 0.0 else -4) * s
		paint.draw_circle(p, 8.5 * s, INK, true, -1.0, true)
		paint.draw_circle(p, 7.0 * s, Color("f3e2bd"), true, -1.0, true)
		paint.draw_line(p + Vector2(0, -6) * s, p + Vector2(0, -1) * s, INK.lightened(0.3), 1.5 * s, true)


func _say(at: Vector2, text: String) -> void:
	var w := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.set_corner_radius_all(9)
	paint.draw_style_box(box, Rect2(at + Vector2(-w / 2 - 10, -28), Vector2(w + 20, 28)))
	paint.draw_string(_font(), at + Vector2(-w / 2, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)


func _write(at: Vector2, text: String, size: int, color: Color, outline: bool) -> void:
	var w := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x -= w / 2
	if outline:
		paint.draw_string_outline(_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(INK, color.a))
	paint.draw_string(_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _font() -> Font:
	return paint.get_theme_default_font()


# --- Building blocks --------------------------------------------------------

func _panel(parent: Node, pos: Vector2, margin := 13) -> PanelContainer:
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


func _label(parent: Node, size: int, color := INK) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -size / 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 7)


func _line(text: String, size: int, color := INK) -> void:
	var l := _label(_overlay_box, size, color)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 24)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = RED.lightened(0.12) if state == "hover" else RED
		if state == "focus":
			box.draw_center = false
			box.border_color = INK
			box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		box.content_margin_left = 24
		box.content_margin_right = 24
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		b.add_theme_stylebox_override(state, box)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, PAPER)
	parent.add_child(b)
	return b


func _clear_overlay() -> void:
	for n in _overlay_box.get_children():
		_overlay_box.remove_child(n)
		n.queue_free()
	_overlay.visible = true
