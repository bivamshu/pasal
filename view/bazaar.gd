class_name Bazaar
extends RefCounted
## The furniture shop: tables, machines, empty rooms, recipes and paint, with a model to look at before paying.

const TABS := {"seats": "Tables", "work": "Kitchen and bar", "fun": "Fun", "decor": "Decoration", "rooms": "Rooms", "recipes": "Recipes", "paint": "Paint and tiles"}


static func open(hud: Hud, sim: GameSim, tab := "seats", pick := "", color := 0) -> void:
	var box := hud.sheet(960, true)
	Books._title(box, "Furniture shop", 32)
	Books._text(box, "%s in hand. The street calls your place: %s. %s" % [Ui.rupees(sim.cash), PlaceStyle.title(sim), PlaceStyle.ALL[PlaceStyle.of(sim)].about], 18, Books.QUIET, 940)
	var tabs := Books._row(box, 8)
	for id: String in TABS:
		var b := Ui.button(tabs, TABS[id], 17)
		b.modulate.a = 1.0 if id == tab else 0.55
		b.pressed.connect(func() -> void: open(hud, sim, id))
	var cols := Books._row(box, 26)
	cols.alignment = BoxContainer.ALIGNMENT_BEGIN
	var list := scroll(cols, Vector2(440, 400))
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 470
	side.add_theme_constant_override("separation", 7)
	cols.add_child(side)
	match tab:
		"rooms":
			_rooms(hud, sim, list, side, pick)
		"recipes":
			_recipes(hud, sim, list, side, pick)
		"paint":
			_paint(hud, sim, list, side, pick)
		_:
			_pieces(hud, sim, list, side, tab, pick, color)
	var done := Ui.button(box, "Leave")
	done.pressed.connect(func() -> void: hud.resume_pressed.emit())


static func scroll(parent: Node, size: Vector2) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = size
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 5)
	s.add_child(col)
	return col


## One line of the list: a name on the left, a price or a word on the right.
static func _entry(list: Node, name: String, right: String, chosen: bool, go: Callable, swatch := Color.TRANSPARENT) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(424, 34)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var face := StyleBoxFlat.new()
		face.bg_color = Color("f0dfc0") if chosen else (Color("f5e9d0") if state == "hover" else Color("fbf4e4"))
		face.set_corner_radius_all(7)
		face.border_color = Ui.RED if chosen else Color("dccdb0")
		face.set_border_width_all(2 if chosen else 1)
		b.add_theme_stylebox_override(state, face)
	list.add_child(b)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.offset_top = 4
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	if swatch.a > 0.0:
		var patch := ColorRect.new()
		patch.color = swatch
		patch.custom_minimum_size = Vector2(26, 0)
		patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(patch)
	var l := Ui.label(row, 19)
	l.text = name
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.label(row, 18, Books.QUIET).text = right
	b.pressed.connect(go)


# --- Furniture --------------------------------------------------------------

static func _pieces(hud: Hud, sim: GameSim, list: Node, side: Node, tab: String, pick: String, color: int) -> void:
	for kind: String in Furniture.KINDS:
		var info: Dictionary = Furniture.KINDS[kind]
		if info.tab != tab:
			continue
		if pick == "":
			pick = kind
		var have := sim.layout.count(kind)
		_entry(list, info.name + (", you have %d" % have if have > 0 else ""), Ui.rupees(info.price), kind == pick, func() -> void: open(hud, sim, tab, kind))
	var it: Dictionary = Furniture.KINDS[pick]
	var stage := _stage(side)
	dress(Furnish.build(stage, pick, color), pick, sim)
	if Furniture.is_wall(pick):
		Shapes.box(stage, Vector3(2.0, 1.2, 0.04), Color("b9a988"), Vector3(0, 1.4, -0.03))
	_frame(stage, "sway" if Furniture.is_wall(pick) else "spin")
	Books._text(side, it.help, 19, Ui.INK, 470)
	Books._text(side, _speaks_for(it), 17, Books.QUIET, 470)
	var paints := Books._row(side, 6)
	for i in Furniture.COLORS.size():
		var c := Color(Furnish.MAIN[pick]) if i == 0 else Color(Furniture.COLORS[i])
		_patch(paints, c, i == color, func() -> void: open(hud, sim, tab, pick, i))
	if it.get("single", false) and sim.layout.count(pick) > 0:
		Books._text(side, "You have one already, and one is enough.", 18, Books.QUIET, 470)
	elif it.price > sim.cash:
		Books._text(side, "You need %s more." % Ui.rupees(it.price - sim.cash), 18, Ui.RED, 470)
	else:
		Ui.button(side, "Take it for %s" % Ui.rupees(it.price), 21).pressed.connect(func() -> void: hud.furnish_pressed.emit(pick, color))


static func _speaks_for(info: Dictionary) -> String:
	var kinds: Array[String] = []
	for style: String in info.get("style", {}):
		kinds.append(PlaceStyle.ALL[style].name.to_lower())
	return "" if kinds.is_empty() else "Makes the place feel more like a %s." % " or a ".join(kinds)


static func _patch(parent: Node, color: Color, chosen: bool, go: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(34, 30)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var face := StyleBoxFlat.new()
		face.bg_color = color
		face.set_corner_radius_all(6)
		face.border_color = Ui.INK if chosen or state == "hover" else Color("cbbb9c")
		face.set_border_width_all(3 if chosen else 1)
		b.add_theme_stylebox_override(state, face)
	parent.add_child(b)
	b.pressed.connect(go)


# --- Rooms ------------------------------------------------------------------

static func _rooms(hud: Hud, sim: GameSim, list: Node, side: Node, pick: String) -> void:
	for id: String in GameSim.ROOMS:
		if pick == "":
			pick = id
		var r: Dictionary = GameSim.ROOMS[id]
		_entry(list, r.name, "yours" if sim.has_room(id) else Ui.rupees(r.price), id == pick, func() -> void: open(hud, sim, "rooms", id))
	var it: Dictionary = GameSim.ROOMS[pick]
	Books._text(side, it.name, 24, Ui.RED, 470)
	Books._text(side, it.help, 19, Ui.INK, 470)
	Books._text(side, "Rent goes up by Rs700 a week. More people will come, if there are seats for them.", 19, Ui.INK, 470)
	if sim.has_room(pick):
		Books._text(side, "The wall is already down.", 19, Ui.GREEN, 470)
	elif it.price > sim.cash:
		Books._text(side, "You need %s more." % Ui.rupees(it.price - sim.cash), 18, Ui.RED, 470)
	else:
		Ui.button(side, "Take the room for %s" % Ui.rupees(it.price), 21).pressed.connect(func() -> void:
			_try(hud, sim, &"expand", {"side": pick})
			open(hud, sim, "rooms", pick))


# --- Recipes ----------------------------------------------------------------

static func _recipes(hud: Hud, sim: GameSim, list: Node, side: Node, pick: String) -> void:
	for dish: String in Dishes.ALL:
		var d: Dictionary = Dishes.ALL[dish]
		if not d.has("learn"):
			continue
		if pick == "":
			pick = dish
		_entry(list, "%s  %s" % [d.name, d.nepali], "known" if sim.menu.has(dish) else Ui.rupees(d.learn), dish == pick, func() -> void: open(hud, sim, "recipes", dish), Color(d.color))
	var licensed := sim.equipment.has("licence")
	_entry(list, GameSim.EQUIPMENT.licence.name, "yours" if licensed else Ui.rupees(GameSim.EQUIPMENT.licence.price), pick == "licence", func() -> void: open(hud, sim, "recipes", "licence"), Color("c9a24a"))
	if pick == "licence":
		Books._text(side, "Liquor licence", 24, Ui.RED, 470)
		Books._text(side, GameSim.EQUIPMENT.licence.help, 19, Ui.INK, 470)
		if licensed:
			Books._text(side, "It hangs in a frame. The ward officer drinks tea.", 19, Ui.GREEN, 470)
		elif sim.day < GameSim.EQUIPMENT.licence.from:
			Books._text(side, "The ward office is closed until day %d." % GameSim.EQUIPMENT.licence.from, 18, Books.QUIET, 470)
		else:
			Ui.button(side, "Apply for %s" % Ui.rupees(GameSim.EQUIPMENT.licence.price), 21).pressed.connect(func() -> void:
				_try(hud, sim, &"equip", {"what": "licence"})
				open(hud, sim, "recipes", "licence"))
		return
	var it: Dictionary = Dishes.ALL[pick]
	var stage := _stage(side)
	Shapes.item(stage, {"kind": pick, "fill": 1.0, "achar": true})
	_frame(stage, "spin")
	Books._text(side, it.how, 19, Ui.INK, 470)
	Books._text(side, "Costs about %s to make. The street pays %s. %s" % [Ui.rupees(sim.cost_of(pick)), Ui.rupees(it.price), _speaks_for(it)], 18, Books.QUIET, 470)
	var missing := sim.missing_for(pick)
	if missing != "":
		Books._text(side, "Before you can sell it, you need: %s." % missing.to_lower(), 18, Ui.RED, 470)
	if sim.menu.has(pick):
		Books._text(side, "You know this one. It is on the menu board." if missing == "" else "You know this one.", 19, Ui.GREEN, 470)
	elif sim.day < it.from:
		Books._text(side, "The cook who teaches this comes on day %d." % it.from, 18, Books.QUIET, 470)
	elif it.learn > sim.cash:
		Books._text(side, "You need %s more." % Ui.rupees(it.learn - sim.cash), 18, Ui.RED, 470)
	else:
		Ui.button(side, "Learn it for %s" % Ui.rupees(it.learn), 21).pressed.connect(func() -> void:
			_try(hud, sim, &"learn", {"dish": pick})
			open(hud, sim, "recipes", pick))


# --- Paint ------------------------------------------------------------------

static func _paint(hud: Hud, sim: GameSim, list: Node, side: Node, part: String) -> void:
	if part == "":
		part = "floor"
	var now: String = sim.layout.look[part]
	for id: String in Finishes.PARTS[part].from:
		var f: Dictionary = Finishes.PARTS[part].from[id]
		var cost := sim.finish_price(part, id)
		_entry(list, f.name, "in use" if id == now else ("free" if cost == 0.0 else Ui.rupees(cost)), id == now, func() -> void:
			_try(hud, sim, &"finish", {"part": part, "id": id})
			open(hud, sim, "paint", part), Color(f.color))
	var parts := HFlowContainer.new()
	parts.add_theme_constant_override("h_separation", 6)
	parts.add_theme_constant_override("v_separation", 6)
	side.add_child(parts)
	for id: String in Finishes.PARTS:
		var b := Ui.button(parts, Finishes.PARTS[id].name, 15)
		b.modulate.a = 1.0 if id == part else 0.55
		b.pressed.connect(func() -> void: open(hud, sim, "paint", id))
	var stage := _stage(side)
	_corner(stage, sim.layout.look)
	_frame(stage, "still")
	Books._text(side, "What you have paid for once is yours to use again.", 17, Books.QUIET, 470)
	if part == "sign":
		var row := Books._row(side)
		var line := LineEdit.new()
		line.text = sim.layout.sign_text
		line.max_length = 14
		line.custom_minimum_size.x = 250
		line.add_theme_font_size_override("font_size", 22)
		line.add_theme_color_override("font_color", Ui.INK)
		line.add_theme_color_override("caret_color", Ui.INK)
		var face := StyleBoxFlat.new()
		face.bg_color = Color.WHITE
		face.border_color = Color("cbbb9c")
		face.set_border_width_all(2)
		face.set_corner_radius_all(7)
		face.set_content_margin_all(7)
		for state: String in ["normal", "focus"]:
			line.add_theme_stylebox_override(state, face)
		row.add_child(line)
		var write := func(_t := "") -> void:
			_try(hud, sim, &"rename", {"text": line.text})
			open(hud, sim, "paint", "sign")
		line.text_submitted.connect(write)
		Ui.button(row, "Paint the name", 18).pressed.connect(write)


## A corner of the room as it is painted now.
static func _corner(n: Node3D, look: Dictionary) -> void:
	Room.finished(n, Vector3(2.8, 0.1, 2.2), "floor", look, Vector3(0, -0.05, 0.4))
	Room.finished(n, Vector3(2.8, 0.7, 0.1), "low", look, Vector3(0, 0.35, -0.7))
	Shapes.box(n, Vector3(2.81, 0.04, 0.11), Color("6e4a35"), Vector3(0, 0.71, -0.7))
	Room.finished(n, Vector3(2.8, 0.9, 0.1), "high", look, Vector3(0, 1.18, -0.7))
	Room.finished(n, Vector3(1.3, 0.62, 0.45), "counter", look, Vector3(-0.6, 0.31, -0.4))
	Room.finished(n, Vector3(1.36, 0.05, 0.5), "top", look, Vector3(-0.6, 0.645, -0.4))
	Shapes.box(n, Vector3(1.0, 0.32, 0.04), Color("6e4a35"), Vector3(0.7, 1.25, -0.63))
	Room.finished(n, Vector3(0.94, 0.26, 0.05), "sign", look, Vector3(0.7, 1.25, -0.62))
	Shapes.bake(n)


## Machines are drawn by the stations that work them, so a loose copy needs one of its own.
static func dress(piece: Node3D, kind: String, sim: GameSim) -> void:
	var s: Station
	match kind:
		"coffee_machine":
			s = CoffeeStation.new()
		"grill":
			s = GrillStation.new()
		"bar":
			s = BarStation.new()
		"tv":
			piece.add_child(TvScreen.new())
			return
		"pool_table":
			piece.add_child(PoolBalls.new())
			return
		_:
			return
	s.position.y = 0.9
	piece.add_child(s)
	s.setup(sim, null)
	s.show_state(0.0)


# --- The model you look at ---------------------------------------------------

static func _stage(side: Node) -> Node3D:
	var holder := SubViewportContainer.new()
	holder.custom_minimum_size = Vector2(470, 210)
	holder.stretch = true
	side.add_child(holder)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(470, 210)
	view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("e9dcc2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfd6e6")
	env.ambient_light_energy = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	sun.light_color = Color("ffe8c4")
	sun.light_energy = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 20.0
	view.add_child(sun)
	var stage := Node3D.new()
	view.add_child(stage)
	return stage


## Points a camera at the model, whatever its size. move: spin, sway or still.
static func _frame(stage: Node3D, move: String) -> void:
	var around := AABB()
	for m: VisualInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		var to := stage.global_transform.affine_inverse() * m.global_transform
		around = to * m.get_aabb() if around.size == Vector3.ZERO else around.merge(to * m.get_aabb())
	var middle := around.get_center().y
	var flat := Vector2(around.size.x, around.size.z).length()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(around.size.y * 0.9 + flat * 0.48, flat * 0.5) * 1.06
	cam.near = 0.1
	cam.position = Vector3(0, middle, 0) + Vector3(0, sin(0.5), cos(0.5)) * 8.0
	cam.rotation.x = -0.5
	stage.get_parent().add_child(cam)
	stage.rotation.y = -0.35 if move == "still" else 0.6
	if move == "still":
		return
	var turn := stage.create_tween().set_loops()
	if move == "sway":
		turn.tween_property(stage, "rotation:y", -0.6, 4.0).set_trans(Tween.TRANS_SINE)
		turn.tween_property(stage, "rotation:y", 0.6, 4.0).set_trans(Tween.TRANS_SINE)
	else:
		turn.tween_property(stage, "rotation:y", TAU, 12.0).as_relative()


static func _try(hud: Hud, sim: GameSim, action: StringName, args: Dictionary) -> void:
	var r := sim.command(0, action, args)
	if not r.ok:
		hud.toast(r.why[0].to_upper() + r.why.substr(1))
