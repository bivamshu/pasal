class_name Hud
extends CanvasLayer
## Everything drawn on top of the shop. Reads the simulation, never changes it.

signal start_pressed(pace: float)
signal continue_pressed(saved: Dictionary)
signal next_day_pressed
signal resume_pressed
signal furnish_pressed(kind: String, color: int)


var can_close := false
var place_name := "Pasal"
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
var _lines := {}  ## customer id to {text, left}: what people are saying


func setup(the_sim: GameSim, cam: Camera3D) -> void:
	sim = the_sim
	camera = cam
	paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_draw_world)
	add_child(paint)

	var top_box := Ui.panel(self, Vector2(16, 14))
	_top = Ui.label(top_box, 22)
	_goal_box = Ui.panel(self, Vector2(16, 70))
	_goal = Ui.label(_goal_box, 19)

	_prompt_box = Ui.panel(self, Vector2.ZERO)
	_prompt_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 26)
	_prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt = Ui.label(_prompt_box, 22)

	_toast = Ui.label(self, 26, Ui.PAPER)
	Ui.outline(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 92)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.z_index = 5

	_card = Ui.panel(self, Vector2.ZERO)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 286
	_card.add_child(col)
	_card_title = Ui.label(col, 26, Ui.RED)
	_card_steps = VBoxContainer.new()
	col.add_child(_card_steps)
	col.add_child(HSeparator.new())
	_card_status = Ui.label(col, 18)
	_card_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_status.custom_minimum_size = Vector2(286, 76)

	_spot = Ui.label(self, 21, Ui.PAPER)
	Ui.outline(_spot)
	_fps = Ui.label(self, 16, Ui.PAPER)
	Ui.outline(_fps)
	_fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 10)
	_fps.visible = false

	_overlay = ColorRect.new()
	_overlay.color = Color(0.14, 0.11, 0.09, 0.62)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var sheet := Ui.panel(center, Vector2.ZERO, 26)
	_overlay_box = VBoxContainer.new()
	_overlay_box.custom_minimum_size.x = 560
	_overlay_box.add_theme_constant_override("separation", 7)
	sheet.add_child(_overlay_box)


func overlay_open() -> bool:
	return _overlay.visible


func close_overlay() -> void:
	_overlay.visible = false


const HELP := "WASD  walk      E  use or pick up      Q  put down or step back\nMouse  cook      Wheel  zoom, or change the flame      Z, C  turn the view\nN  notebook      M  menu board      B  arrange the shop      F  furniture shop"


func show_start(saved: Dictionary) -> void:
	sheet()
	_line("पसल", 64, Ui.RED)
	_line("Your uncle lent you Rs5,000 and a bare room with a stove. You have 21 days to make it a shop, and to pay him back.", 20)
	_line(HELP, 18, Ui.INK.lightened(0.2))
	if not Store.will_last():
		_line("This browser window will not keep your shop. Download a save file from the pause screen before you leave.", 17, Ui.RED)
	if saved.is_empty():
		_pace_buttons()
	else:
		var b := Ui.button(_overlay_box, "Continue, day %d" % (int(saved.day) + int(int(saved.phase) == GameSim.Phase.SUMMARY)))
		b.pressed.connect(func() -> void: continue_pressed.emit(saved))
		b.grab_focus()
		Ui.button(_overlay_box, "New shop", 18).pressed.connect(func() -> void:
			sheet()
			_line("Start a new shop?", 34, Ui.RED)
			_line("It replaces the one you have.", 20)
			_pace_buttons()
			Ui.button(_overlay_box, "Keep my shop", 18).pressed.connect(func() -> void: show_start(saved)))
	if Store.in_browser():
		Ui.button(_overlay_box, "Open a save file", 18).pressed.connect(func() -> void:
			Store.pick_file(func(d: Dictionary) -> void: continue_pressed.emit(d)))


func _pace_buttons() -> void:
	_line("How busy should the street be?", 22)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_overlay_box.add_child(row)
	for o: Array in [["Calm", 1.5], ["Normal", 1.0], ["Busy", 0.75]]:
		var b := Ui.button(row, o[0])
		b.pressed.connect(func() -> void: start_pressed.emit(o[1]))
		if o[0] == "Normal":
			b.grab_focus()


func show_pause() -> void:
	sheet(560, true)
	_line("Paused", 40, Ui.RED)
	_line(HELP, 18, Ui.INK.lightened(0.2))
	_line("The shop saves itself each evening and each morning." if sim.phase != GameSim.Phase.OPEN else
		"The shop saves itself each evening. If you leave now, today starts again from the morning.", 18)
	var b := Ui.button(_overlay_box, "Back to the shop")
	b.pressed.connect(func() -> void: resume_pressed.emit())
	b.grab_focus()
	if Store.in_browser():
		Ui.button(_overlay_box, "Download the save file", 18).pressed.connect(func() -> void: Store.download())


func toast(text: String, seconds := 2.4) -> void:
	_toast.text = text
	_toast_time = seconds


func float_text(at: Vector3, text: String, color: Color) -> void:
	_floats.append({"at": at, "text": text, "color": color, "age": 0.0})


## Someone says a whole sentence. It stays over their head for a while.
func say(id: int, text: String) -> void:
	_lines[id] = {"text": text, "left": 3.0 + text.length() * 0.055}


func refresh(dt: float, station: Station, prompt: String, goal: String, mouse: Vector2) -> void:
	var state := "getting ready"
	if sim.phase == GameSim.Phase.OPEN:
		var left := sim.to_arrive + sim.customers.filter(func(c: Customer) -> bool: return c.satisfaction < 0.0).size()
		state = "%d still to serve" % left
	var rent := sim.days_to_rent()
	state += "      rent %s" % ("tonight" if rent == 0 else "in %d day%s" % [rent, "" if rent == 1 else "s"])
	_top.text = "Day %d      %s      %s      %s" % [sim.day, place_name, Ui.rupees(sim.cash), state]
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
	for id: int in _lines.keys():
		_lines[id].left -= dt
		if _lines[id].left <= 0.0:
			_lines.erase(id)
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
		Ui.label(_card_steps, 19)
	var current := true
	for i in _card_steps.get_child_count():
		var l := _card_steps.get_child(i) as Label
		l.visible = i < list.size()
		if not l.visible:
			continue
		var done: bool = list[i].done
		l.text = ("%d.  " % (i + 1)) + list[i].text
		var color := Ui.INK.lightened(0.45)
		if done:
			color = Ui.GREEN
		elif current:
			color = Ui.RED
			current = false
		l.add_theme_color_override("font_color", color)
	_card_status.text = station.status()


# --- Drawn on the world -----------------------------------------------------

func _draw_world() -> void:
	if overlay_open():
		return
	var slip_x := paint.size.x - 16.0
	for c in sim.customers:
		if c.state in [Customer.State.LEAVING, Customer.State.GONE, Customer.State.SMOKING_OUT, Customer.State.TO_POOL, Customer.State.PLAYING]:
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
		elif not close and c.state == Customer.State.ASKING:
			_say(head, "Can I pay you later?")
	# Speech goes on top of every bubble.
	for c in sim.customers:
		if _lines.has(c.id) and not (camera as IsoCamera).close_up:
			var head := camera.unproject_position(Vector3(c.pos.x, 1.75, c.pos.y))
			_speech(head - Vector2(0, 58 if c.state == Customer.State.WAITING else 30), _lines[c.id].text)
	for f in _floats:
		var p := camera.unproject_position(f.at) - Vector2(0, f.age * 34.0)
		var color: Color = f.color
		color.a = clampf((2.2 - f.age) * 1.5, 0.0, 1.0)
		_write(p, f.text, 24, color, true)


func _patience_color(k: float) -> Color:
	return Ui.RED.lerp(Color("d9a02c"), clampf(k * 2.0, 0, 1)).lerp(Ui.GREEN, clampf(k * 2.0 - 1.0, 0, 1))


func _bubble(at: Vector2, c: Customer) -> void:
	var k := c.patience_left()
	var shake := sin(Time.get_ticks_msec() * 0.03) * 2.5 if k < 0.25 else 0.0
	at += Vector2(shake, -26)
	paint.draw_circle(at, 25, Ui.PAPER, true, -1.0, true)
	paint.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 22), at + Vector2(7, 22), at + Vector2(0, 34)]), Ui.PAPER)
	paint.draw_arc(at, 22, -PI / 2, -PI / 2 + TAU * maxf(k, 0.01), 32, _patience_color(k), 5.0, true)
	if c.state == Customer.State.QUEUE:
		_write(at + Vector2(0, 8), "?", 26, Ui.INK, false)
	else:
		_icon(at, c.order, 0.82)


func _slip(at: Vector2, c: Customer) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Ui.PAPER
	box.set_corner_radius_all(7)
	paint.draw_style_box(box, Rect2(at, Vector2(142, 52)))
	_icon(at + Vector2(24, 25), c.order, 0.72)
	paint.draw_string(_font(), at + Vector2(48, 25), c.display_name, HORIZONTAL_ALIGNMENT_LEFT, 88, 17, Ui.INK)
	var k := c.patience_left()
	paint.draw_rect(Rect2(at + Vector2(48, 34), Vector2(84, 8)), Ui.INK.lightened(0.7))
	paint.draw_rect(Rect2(at + Vector2(48, 34), Vector2(84 * k, 8)), _patience_color(k))


func _icon(at: Vector2, kind: String, s: float) -> void:
	if kind == "chowmein":
		paint.draw_line(at + Vector2(-17, 11) * s, at + Vector2(17, 11) * s, Ui.INK, 3.0 * s, true)
		for i in 5:
			var p := at + Vector2(-9 + i * 4.5, 3 - 4 * sin(i * PI / 4)) * s
			paint.draw_arc(p, 6.5 * s, 0, TAU, 16, Color("b9791f") if i % 2 == 0 else Color("dca041"), 2.8 * s, true)
		paint.draw_line(at + Vector2(-5, -3) * s, at + Vector2(1, 2) * s, Color("4d7d3a"), 3.0 * s, true)
		return
	if kind in ["tea", "black"]:
		paint.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -8) * s, at + Vector2(10, -8) * s, at + Vector2(7, 13) * s, at + Vector2(-7, 13) * s]), Color("b9804f") if kind == "tea" else Color("5f2410"))
		paint.draw_line(at + Vector2(-11, -8) * s, at + Vector2(11, -8) * s, Ui.INK, 2.5 * s, true)
		for x: float in [-4.0, 4.0]:
			paint.draw_line(at + Vector2(x, -12) * s, at + Vector2(x + 2, -18) * s, Ui.INK.lightened(0.4), 2.0 * s, true)
		return
	var color := Color(Dishes.ALL[kind].color)
	if kind in ["coffee", "latte"]:
		paint.draw_line(at + Vector2(-15, 12) * s, at + Vector2(15, 12) * s, Ui.INK, 3.0 * s, true)
		paint.draw_arc(at + Vector2(10, 0) * s, 5.0 * s, -PI / 2, PI / 2, 12, Ui.INK, 2.5 * s, true)
		paint.draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -8) * s, at + Vector2(11, -8) * s, at + Vector2(7, 10) * s, at + Vector2(-7, 10) * s]), Color("d9cdb8"))
		paint.draw_line(at + Vector2(-10, -7) * s, at + Vector2(10, -7) * s, color, 6.0 * s, true)
		return
	if Dishes.ALL[kind].get("cold", false):
		var top := -4.0 if kind == "raksi" else -16.0
		paint.draw_rect(Rect2(at + Vector2(-9, top) * s, Vector2(18, 14 - top) * s), Ui.INK)
		paint.draw_rect(Rect2(at + Vector2(-7, top + 1) * s, Vector2(14, 11 - top) * s), color)
		if kind == "beer":
			paint.draw_rect(Rect2(at + Vector2(-9, -18) * s, Vector2(18, 7) * s), Color.WHITE)
		elif kind != "raksi":
			paint.draw_circle(at + Vector2(9, -15) * s, 5.0 * s, Color("d9c12e"), true, -1.0, true)
		return
	if kind != "momo":
		paint.draw_line(at + Vector2(-17, 11) * s, at + Vector2(17, 11) * s, Ui.INK, 3.0 * s, true)
		match kind:
			"fried_rice":
				paint.draw_colored_polygon(PackedVector2Array([at + Vector2(-14, 9) * s, at + Vector2(-8, -4) * s, at + Vector2(0, -8) * s, at + Vector2(8, -4) * s, at + Vector2(14, 9) * s]), Color("d9bd7c"))
				for i in 4:
					paint.draw_circle(at + Vector2(-7 + i * 5, 2 - (i % 2) * 4) * s, 1.9 * s, Color("4d7d3a") if i % 2 == 0 else Ui.RED)
			"sekuwa":
				for i in 2:
					var y := -6.0 + i * 10.0
					paint.draw_line(at + Vector2(-18, y) * s, at + Vector2(18, y) * s, Color("b98f4a"), 2.0 * s, true)
					for j in 4:
						paint.draw_rect(Rect2(at + Vector2(-13 + j * 7, y - 3.5) * s, Vector2(5.5, 7) * s), color)
			"samosa":
				for x: float in [-7.0, 7.0]:
					paint.draw_colored_polygon(PackedVector2Array([at + Vector2(x - 9, 9) * s, at + Vector2(x + 9, 9) * s, at + Vector2(x, -8) * s]), color)
			"cake":
				paint.draw_rect(Rect2(at + Vector2(-11, -5) * s, Vector2(22, 14) * s), color)
				paint.draw_rect(Rect2(at + Vector2(-11, 0) * s, Vector2(22, 3) * s), Color("f5e6cf"))
				paint.draw_rect(Rect2(at + Vector2(-11, -8) * s, Vector2(22, 4) * s), Color.WHITE)
				paint.draw_circle(at + Vector2(0, -10) * s, 3.5 * s, Ui.RED, true, -1.0, true)
		return
	paint.draw_line(at + Vector2(-17, 11) * s, at + Vector2(17, 11) * s, Ui.INK, 3.0 * s, true)
	for x: float in [-9.0, 9.0, 0.0]:
		var p := at + Vector2(x, 3 if x != 0.0 else -4) * s
		paint.draw_circle(p, 8.5 * s, Ui.INK, true, -1.0, true)
		paint.draw_circle(p, 7.0 * s, Color("f3e2bd"), true, -1.0, true)
		paint.draw_line(p + Vector2(0, -6) * s, p + Vector2(0, -1) * s, Ui.INK.lightened(0.3), 1.5 * s, true)


func _say(at: Vector2, text: String) -> void:
	var w := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var box := StyleBoxFlat.new()
	box.bg_color = Ui.PAPER
	box.set_corner_radius_all(9)
	paint.draw_style_box(box, Rect2(at + Vector2(-w / 2 - 10, -28), Vector2(w + 20, 28)))
	paint.draw_string(_font(), at + Vector2(-w / 2, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.INK)


func _speech(at: Vector2, text: String) -> void:
	var size := _font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, 270, 18)
	at.x = clampf(at.x, size.x / 2 + 16, paint.size.x - size.x / 2 - 16)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("fff9e8")
	box.border_color = Ui.INK.lightened(0.4)
	box.set_border_width_all(1)
	box.set_corner_radius_all(11)
	paint.draw_style_box(box, Rect2(at - Vector2(size.x / 2 + 12, size.y + 14), size + Vector2(24, 12)))
	paint.draw_multiline_string(_font(), at - Vector2(size.x / 2, size.y - 9), text, HORIZONTAL_ALIGNMENT_CENTER, size.x + 1, 18, -1, Ui.INK)


func _write(at: Vector2, text: String, size: int, color: Color, outline: bool) -> void:
	var w := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x -= w / 2
	if outline:
		paint.draw_string_outline(_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(Ui.INK, color.a))
	paint.draw_string(_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _font() -> Font:
	return paint.get_theme_default_font()


# --- Sheets that cover the shop ---------------------------------------------

## Opens an empty sheet of paper over the shop. closable: Esc and Q put it away.
func sheet(width := 560.0, closable := false) -> VBoxContainer:
	Ui.clear(_overlay_box)
	_overlay_box.custom_minimum_size.x = width
	_overlay.visible = true
	_toast_time = 0.0
	can_close = closable
	return _overlay_box


func _line(text: String, size: int, color := Ui.INK) -> void:
	var l := Ui.label(_overlay_box, size, color)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


