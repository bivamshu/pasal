extends Node3D
## Connects input, the simulation and everything on screen.

const PLAYER := 0
const REACH := 1.25
const SPEED := 2.6
const COUNTER_Y := 0.9
const HAZE := Color("9fb0b8")  ## the blue of a Kathmandu morning

var sim := GameSim.new()
var room := Room.new()
var cam := IsoCamera.new()
var sfx := Sfx.new()
var hud := Hud.new()
var player := Actor.new()
var builder := BuildMode.new()
var at := Vector2(4.2, 1.5)
var facing := Vector2(0, -1)
var station: Station = null
var stations: Dictionary[String, Station] = {}
var running := false

var _people: Dictionary[int, Actor] = {}
var _dirty: Dictionary[int, Node3D] = {}
var _shelves := {}
var _pour_sound := false
var _step := 0.0
var _slow := 0.0  ## seconds until the shelf and the menu board are looked at again
var _speed := 0.0
var _mouse_aim := false
var _mouse := Vector2.ZERO
var _crew := {}  ## player number of a worker to their Actor
var _taught: Array[String] = []
var _sun: DirectionalLight3D


func _ready() -> void:
	RenderingServer.set_default_clear_color(HAZE)
	_light()
	add_child(room)
	add_child(cam)
	add_child(sfx)
	_add_station("tea", TeaStation.new(), 1.15)
	_add_station("steam", SteamStation.new(), 3.0)
	_add_station("fold", FoldStation.new(), 4.95)
	_add_side_station("chop", ChopStation.new(), 3.12)
	_add_side_station("wok", WokStation.new(), 2.1)
	_add_station("coffee", CoffeeStation.new(), 0.0)
	_add_station("grill", GrillStation.new(), 0.0)
	_add_station("bar", BarStation.new(), 0.0)
	for s: Array in [["cups", 2.0], ["plates", 4.05]]:
		var shelf := Node3D.new()
		shelf.position = Vector3(s[1], COUNTER_Y, 0.33)
		add_child(shelf)
		_shelves[s[0]] = {"node": shelf, "key": ""}
	add_child(player)
	player.dress(Color("d8c9a5"), "player")
	for look: Array in [[Helper.ID, Color("8a5a83"), "helper", "helper"], [10, Color("f0ebe0"), "waiter", ""], [11, Color("f0ebe0"), "waiter", "sarita"]]:
		var worker := Actor.new()
		add_child(worker)
		worker.dress(look[1], look[2], look[3])
		_crew[look[0]] = worker
	hud.setup(sim, cam)
	add_child(hud)
	add_child(builder)
	builder.setup(sim, room, cam, hud)
	hud.start_pressed.connect(_on_start)
	hud.continue_pressed.connect(_on_continue)
	hud.next_day_pressed.connect(_on_next_day)
	hud.resume_pressed.connect(_on_resume)
	hud.furnish_pressed.connect(_furnish)
	builder.shop_wanted.connect(_bazaar)
	sim.event.connect(_on_event)
	hud.show_start(Store.read())
	cam.snap()


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = HAZE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfd6e6")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(68), 0)
	sun.light_color = Color("ffe8c4")
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 26.0
	sun.shadow_bias = 0.2
	sun.shadow_normal_bias = 2.5
	sun.shadow_blur = 1.5
	add_child(sun)
	_sun = sun


func _add_station(key: String, s: Station, x: float) -> void:
	s.position = Vector3(x, COUNTER_Y, 0.33)
	add_child(s)
	s.setup(sim, sfx)
	stations[key] = s


## Stations on the side counter face into the room, so they are turned a quarter.
func _add_side_station(key: String, s: Station, z: float) -> void:
	_add_station(key, s, 0.0)
	s.position = Vector3(6.68, COUNTER_Y, z)
	s.rotation.y = -PI / 2


# --- Every frame ------------------------------------------------------------

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if running:
		if not builder.active:
			sim.tick(dt)
		_move(dt)
	_show_people(dt)
	_show_shelves()
	room.show_layout(sim.layout)
	room.merge(sim.layout, builder.active)
	_slow -= dt
	if _slow <= 0.0:
		# These change now and then, not every frame.
		_slow = 0.2
		room.show_stock(sim.stock)
		room.show_menu(sim)
		hud.place_name = PlaceStyle.title(sim)
	room.show_gas(sim.gas.size())
	room.show_side(sim.equipment.has("wok"), sim.layout.look)
	room.show_day(sim.day, sim.layout)
	if room.play(sim, dt if running else 0.0):
		sfx.play("pool", 0.6, randf_range(0.92, 1.08))
	_daylight(dt)
	for s: Station in stations.values():
		s.show_state(dt if running else 0.0)
	for key: String in ["chop", "wok"]:
		stations[key].visible = sim.equipment.has("wok")
	_place_stations()
	cam.farthest = 10.0 + 2.5 * sim.layout.rooms()
	var middle := (sim.layout.x0 + sim.layout.x1) / 2.0
	var follow := 0.45 if sim.layout.rooms() == 0 else 0.8
	room.face_camera(cam._yaw)
	var mouse := _mouse
	if station != null:
		station.drag(cam, mouse)
		station.hovered = station.pick(cam, mouse)
	elif builder.active:
		builder.follow(mouse)
		var right := Vector2(-cam.up_screen().y, cam.up_screen().x)
		cam.focus = Vector3(middle + right.x * 1.1, 0.4, 2.5 + right.y * 1.1)
	else:
		cam.focus = Vector3(lerpf(middle, at.x, follow), 0.4, lerpf(2.6, at.y, 0.45))
	var best := _best_choice(mouse)
	var prompt: String = "" if best.is_empty() else "E   " + best.label
	if station != null:
		prompt = "Q   Step back"
	elif builder.active:
		prompt = builder.prompt()
	elif best.is_empty() and not sim.held(PLAYER).is_empty():
		prompt = "Q   Put down" if sim.held(PLAYER).kind != "dirty" else "Take it to the basin"
	hud.refresh(dt, station, prompt if running else "", "" if builder.active else _goal(), mouse)
	_mix_sound()


## Cool in the morning, warm by the last customers.
func _daylight(dt: float) -> void:
	var k := 0.0
	if sim.phase != GameSim.Phase.PREP:
		k = 1.0 - sim.to_arrive / maxf(sim.stats.expected, 1.0)
	var color := Color("f2ead8").lerp(Color("ffd9a0"), k)
	_sun.light_color = _sun.light_color.lerp(color, 1.0 - exp(-0.6 * dt))


func _move(dt: float) -> void:
	var input := Vector2.ZERO
	if station == null and not builder.active:
		input.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) \
			- float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		input.y = float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) \
			- float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.25:
			input = stick
	var up := cam.up_screen()
	var want := (up * input.y + Vector2(-up.y, up.x) * input.x).limit_length(1.0)
	_speed = want.length()
	if _speed > 0.05:
		facing = want.normalized()
		_mouse_aim = false
		var step := want * SPEED * dt
		if sim.layout.is_walkable(at + step):
			at += step
		elif sim.layout.is_walkable(at + Vector2(step.x, 0)):
			at.x += step.x
		elif sim.layout.is_walkable(at + Vector2(0, step.y)):
			at.y += step.y
		at = at.clamp(Vector2(sim.layout.x0 - 3.5, 0), Vector2(sim.layout.x1 + 3.5, 7.6))
		_step += _speed * dt
		if _step > 0.36:
			_step = 0.0
			sfx.play("step", 0.35, randf_range(0.9, 1.1))
	player.position = Vector3(at.x, 0, at.y)
	player.pose(_speed, false, facing if station == null else Vector2(0, -1), dt)
	player.show_item(sim.held(PLAYER))
	player.visible = station == null and not builder.active


func _show_people(dt: float) -> void:
	for i in 3:
		var h := sim.worker(i)
		var who: Actor = _crew[h.id]
		who.visible = h.hired
		if h.hired:
			who.position = who.position.lerp(Vector3(h.pos.x, 0, h.pos.y), 1.0 - exp(-18.0 * dt))
			who.pose(0.0 if h.path.is_empty() else 1.0, false, h.facing, dt)
			who.show_item(sim.held(h.id))
	var seen := {}
	for c in sim.customers:
		seen[c.id] = true
		if not _people.has(c.id):
			var a := Actor.new()
			add_child(a)
			a.dress(Actor.CLOTHES[c.look], c.group, c.regular)
			a.position = Vector3(c.pos.x, 0, c.pos.y)
			_people[c.id] = a
		var a := _people[c.id]
		var target := Vector3(c.pos.x, 0, c.pos.y)
		var speed := 1.0 if not c.path.is_empty() else 0.0
		a.position = a.position.lerp(target, 1.0 - exp(-18.0 * dt))
		var slump := 1.0 - c.patience_left() if c.state == Customer.State.WAITING else 0.0
		var doing := ""
		if c.cheer > 0.0:
			doing = "cheer"
		elif speed == 0.0 and c.state in [Customer.State.SMOKING, Customer.State.SMOKING_OUT]:
			doing = "smoke"
		elif c.state == Customer.State.PLAYING:
			doing = "pool"
		var rise: float = sim.layout.seats[c.seat].rise if c.is_seated() and c.seat >= 0 and c.seat < sim.layout.seats.size() else 0.0
		a.pose(speed, c.is_seated(), c.facing, dt, slump, doing, rise)
		var served := {}
		if c.state in [Customer.State.EATING, Customer.State.ASKING]:
			served = {"kind": c.order, "fill": 1.0, "achar": true}
		_show_on_table(c.id + 1000, c.seat, served)
	for id: int in _people.keys():
		if not seen.has(id):
			_people[id].queue_free()
			_people.erase(id)
			_show_on_table(id + 1000, 0, {})
	for i in sim.layout.seats.size():
		_show_on_table(i, i, {"kind": "dirty", "was": sim.dirty_seats[i]} if sim.dirty_seats.has(i) else {})


func _show_on_table(key: int, seat: int, data: Dictionary) -> void:
	if data.is_empty():
		if _dirty.has(key):
			_dirty[key].queue_free()
			_dirty.erase(key)
		return
	if _dirty.has(key):
		return
	var s: Dictionary = sim.layout.seats[seat]
	var p: Vector2 = s.table.lerp(s.pos, 0.36)
	var n := Node3D.new()
	n.position = Vector3(p.x, s.top, p.y)
	add_child(n)
	Shapes.item(n, data)
	_dirty[key] = n


func _show_shelves() -> void:
	for which: String in _shelves:
		var items := sim.cups if which == "cups" else sim.plates
		var key := str(items.map(func(i: Dictionary) -> String: return str(i.kind, i.get("achar", ""), i.get("fill", ""))))
		if key == _shelves[which].key:
			continue
		_shelves[which].key = key
		var node: Node3D = _shelves[which].node
		for n in node.get_children():
			node.remove_child(n)
			n.queue_free()
		for i in items.size():
			var gap := 0.1 if which == "cups" else 0.21
			var holder := Node3D.new()
			holder.position = Vector3((i % 3 - 1) * gap, 0, (0.5 - i / 3) * -gap)
			node.add_child(holder)
			Shapes.item(holder, items[i])


func _mix_sound() -> void:
	var near := 1.0 if station != null else 0.55
	var p := sim.pot
	var quiet := 0.0 if not running else 1.0
	sfx.loop("boil", quiet * near * clampf((p.temp - 70.0) / 30.0, 0, 1) * (0.7 if p.volume() > 0.02 else 0.0) * (0.35 + 0.65 * p.flame()))
	# The milk is heard rising: louder and higher until it goes over.
	sfx.loop("foam", quiet * near * clampf(p.foam * 1.5, 0, 1), 0.8 + 0.9 * clampf(p.foam, 0, 1))
	sfx.loop("steam", quiet * near * maxf(clampf((sim.steamer.temp - 80.0) / 20.0, 0, 1) * 0.5, 0.8 if sim.coffee.holding == "milk" else 0.0))
	sfx.loop("pour", quiet * (0.7 if _pour_sound else 0.0))
	sfx.loop("street", quiet * 0.5)
	# The wok is heard too: a steady fry, sharper and louder when the food starts to catch.
	var w := sim.wok
	var catching := clampf((w.still - 0.9) * 0.8, 0.0, 0.6) if w.has_food() else 0.0
	sfx.loop("fry", quiet * near * clampf((w.temp - 100.0) / 80.0, 0, 1) * (0.55 + catching if w.has_food() else (0.12 if w.oil else 0.0)) + quiet * near * minf(sim.grill.skewers.size() * 0.07, 0.4), 1.0 + catching)


# --- What the player can do here --------------------------------------------

const TAKE := {"tea": "Take a cup of tea", "black": "Take a cup of black tea", "momo": "Take a plate of momo", "chowmein": "Take a plate of chowmein",
	"fried_rice": "Take a plate of fried rice", "sekuwa": "Take a plate of sekuwa", "samosa": "Take a samosa plate", "cake": "Take a slice of cake",
	"coffee": "Take a black coffee", "latte": "Take a latte", "soda": "Take a lemon soda", "raksi": "Take a glass of raksi", "beer": "Take a beer", "cocktail": "Take a cocktail"}
## Where along the counter each thing waits.
const SHELF_X := {"tea": 1.85, "black": 2.15, "coffee": 1.7, "latte": 1.95, "soda": 2.05, "raksi": 2.25, "beer": 2.35, "cocktail": 2.45,
	"momo": 3.9, "chowmein": 4.2, "fried_rice": 4.35, "sekuwa": 3.75}
const WORK := {"coffee_machine": ["coffee", "Use the coffee machine"], "grill": ["grill", "Use the grill"], "bar": ["bar", "Pour drinks"]}


## The movable stations stand on their own piece of furniture.
func _place_stations() -> void:
	for kind: String in WORK:
		var s: Station = stations[WORK[kind][0]]
		var o := sim.layout.first(kind)
		s.visible = not o.is_empty() and builder.held_kind() != kind
		if s.visible:
			s.position = Vector3(o.pos.x, COUNTER_Y, o.pos.y)
			s.rotation.y = o.turn * PI / 2


## Food somebody is waiting for is offered first.
func _wanted(kind: String) -> float:
	return -0.15 if sim.customers.any(func(c: Customer) -> bool: return c.state == Customer.State.WAITING and c.order == kind) else 0.0


func _choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hold := sim.held(PLAYER)
	var free := hold.is_empty()
	if free:
		out.append({"at": Vector2(1.15, 0.95), "label": "Make tea", "do": func() -> void: _enter("tea")})
		if sim.menu.has("momo"):
			out.append({"at": Vector2(3.0, 0.95), "label": "Use the steamer", "do": func() -> void: _enter("steam")})
			out.append({"at": Vector2(4.95, 0.95), "label": "Fold momo", "do": func() -> void: _enter("fold")})
		if sim.equipment.has("wok"):
			out.append({"at": Vector2(6.35, 3.1), "label": "Chop vegetables", "do": func() -> void: _enter("chop")})
			out.append({"at": Vector2(6.35, 2.1), "label": "Use the wok", "do": func() -> void: _enter("wok")})
		for kind: String in WORK:
			var o := sim.layout.first(kind)
			if not o.is_empty():
				out.append({"at": ShopLayout.point_at(o, Vector2(0, 0.3)), "label": WORK[kind][1], "do": func() -> void: _enter(WORK[kind][0])})
		for kind: String in sim.menu:
			if not sim.ready(kind):
				continue
			var spot := Vector2(SHELF_X.get(kind, 2.0), 0.95)
			if sim.in_display(kind) > 0:
				spot = ShopLayout.point_at(sim.layout.first("display"), Vector2(-0.25 if kind == "samosa" else 0.25, 0.3))
			out.append({"at": spot, "label": TAKE[kind], "less": _wanted(kind), "do": func() -> void: _do(&"take", {"kind": kind})})
		if sim.gas[0] <= GameSim.GAS_FULL * 0.08:
			out.append({"at": Vector2(Room.GAS_X, 0.95), "label": "Change the gas cylinder", "do": func() -> void: _do(&"swap_gas")})
		for c in sim.customers:
			if c.state == Customer.State.ASKING:
				out.append({"at": c.pos, "label": "Answer %s" % c.display_name, "do": func() -> void: _open(func() -> void: Books.credit(hud, sim, c))})
			elif c.is_seated() and not c.greeted:
				out.append({"at": c.pos, "label": "Talk to %s" % c.display_name, "less": 0.35, "do": func() -> void: _do(&"greet", {"customer": c.id})})
			elif c.is_seated() and c.regular != "" and sim.regulars[c.regular].debt > 0.0 and sim.regulars[c.regular].get("reminded", 0) != sim.day:
				out.append({"at": c.pos, "label": "Remind %s of the Rs%d" % [c.display_name, sim.regulars[c.regular].debt], "less": 0.35, "do": func() -> void: _do(&"remind", {"customer": c.id})})
		for i: int in sim.dirty_seats:
			out.append({"at": sim.layout.seats[i].pos, "label": "Clear the table", "do": func() -> void: _do(&"collect", {"seat": i})})
		if sim.phase == GameSim.Phase.PREP:
			out.append({"at": ShopLayout.RACK_SPOT - Vector2(0.4, 0), "label": "Buy supplies", "do": func() -> void: _market(false)})
			if sim.day > 1:
				out.append({"at": Vector2(sim.layout.x0 + 0.35, 2.6), "label": "Change the menu board", "less": 0.35, "do": _menu_board})
			if sim.day > 1:
				out.append({"at": Vector2(sim.layout.bazaar_spot().x, 5.3), "label": "Look around the furniture shop", "do": _bazaar})
			out.append({"at": Vector2(5.75, 5.0), "label": "Open the shop", "do": func() -> void: _do(&"open_shop")})
		out.append({"at": Vector2(sim.layout.kirana_spot().x, 5.3), "label": "Buy at the kirana", "do": func() -> void: _market(true)})
	else:
		var word := "Wash up" if hold.kind == "dirty" else "Throw it away"
		out.append({"at": Vector2(6.25, 0.95), "label": word, "do": func() -> void: _do(&"basin")})
		if hold.kind != "dirty":
			for c in sim.customers:
				if c.state == Customer.State.WAITING:
					out.append({"at": c.pos, "label": "Serve %s" % c.display_name,
						"do": func() -> void: _do(&"serve", {"customer": c.id})})
	return out


func _best_choice(mouse: Vector2) -> Dictionary:
	if station != null or not running or builder.active:
		return {}
	var best := {}
	var best_score := INF
	for c in _choices():
		var to: Vector2 = c.at - at
		var d := to.length()
		if d > REACH:
			continue
		var score: float = d - 0.45 * facing.dot(to.normalized()) + c.get("less", 0.0)
		if _mouse_aim:
			score = cam.unproject_position(Vector3(c.at.x, 0.8, c.at.y)).distance_to(mouse) / 90.0
			if score > 1.0:
				continue
		if score < best_score:
			best_score = score
			best = c
	return best


func _do(action: StringName, args := {}) -> void:
	var r := sim.command(PLAYER, action, args)
	if not r.ok:
		hud.toast(r.why[0].to_upper() + r.why.substr(1))
		sfx.play("no", 0.5)


func _enter(key: String) -> void:
	station = stations[key]
	station.near(true)
	cam.look_close(station.to_global(station.focus_offset - Vector3(station.view_size * 0.22, 0, 0)), station.view_size, station.rotation.y)
	sfx.play("put", 0.5)


func _leave() -> void:
	if station == null:
		return
	station.leave()
	station.near(false)
	station.hovered = ""
	station = null
	cam.look_wide()


func _goal() -> String:
	if sim.phase == GameSim.Phase.PREP:
		if sim.day == 1 and sim.stock.amount("milk") < 1.0 and sim.pot.volume() < 0.1:
			return "Buy milk at the supply shelf\nby the left wall."
		if sim.day == 1:
			return "Open the shop at the door on the right.\nTea is quick, so brew it when someone asks."
		if sim.day == 2 and sim.stock.amount("chicken") < 1.0 and sim.raw_momo.is_empty():
			return "New today: momo. Buy chicken, vegetables\nand milk at the supply shelf."
		if sim.day == 2 and sim.raw_momo.size() < GameSim.PLATE and sim.steamer.folds.is_empty() and sim.plates.is_empty():
			return "Fold momo at the board on the right.\nFive make a plate: %d so far." % sim.raw_momo.size()
		if sim.day == 3:
			return "New today: the furniture shop on the left.\nPress F to look, B to arrange your room."
		return "Prepare what you think will sell,\nthen open the shop at the door."
	if sim.day == 1 and sim.stats.served == 0:
		for c in sim.customers:
			if c.state == Customer.State.WAITING:
				return "%s wants tea. Brew a pot,\npour a cup and carry it over." % c.display_name
		return "Someone is coming down the street."
	return ""


# --- Input ------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_mouse = e.position
		# Every movement counts, so quick strokes between two frames are not lost.
		if station != null and running:
			station.drag(cam, _mouse)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse_aim = _mouse_aim or e.relative.length() > 3.0
	if not running:
		if hud.can_close and (e.is_action_pressed("ui_cancel") or e is InputEventKey and e.pressed and e.physical_keycode in [KEY_Q, KEY_N, KEY_M]):
			_on_resume()
		return
	if builder.active:
		_build_input(e)
		return
	if e is InputEventMouseButton:
		_mouse_button(e)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E, KEY_SPACE:
				_use(false)
			KEY_Q:
				_back()
			KEY_Z:
				if station == null:
					cam.turn(-1)
			KEY_C:
				if station == null:
					cam.turn(1)
			KEY_N, KEY_TAB:
				_open(func() -> void: Books.khata(hud, sim))
			KEY_B:
				_arrange()
			KEY_M:
				_menu_board()
			KEY_F:
				_bazaar()
			KEY_F3:
				hud.toggle_fps()
			KEY_ESCAPE, KEY_P:
				_pause()
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A:
				_use(false)
			JOY_BUTTON_B:
				_back()
			JOY_BUTTON_START:
				_pause()


func _mouse_button(e: InputEventMouseButton) -> void:
	if e.button_index == MOUSE_BUTTON_LEFT:
		if station == null:
			if e.pressed:
				_mouse_aim = true
				_use(true)
		elif e.pressed:
			station.last_problem = ""
			station.press(station.pick(cam, e.position))
			if station.last_problem != "":
				hud.toast(station.last_problem[0].to_upper() + station.last_problem.substr(1))
		else:
			station.release()
	elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var up := e.button_index == MOUSE_BUTTON_WHEEL_UP
		if station != null:
			station.wheel(1 if up else -1)
		else:
			cam.zoom_by(-1.0 if up else 1.0)
	elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		_back()


func _use(by_mouse: bool) -> void:
	if station != null:
		if not by_mouse:
			station.last_problem = ""
			station.beat()
			if station.last_problem != "":
				hud.toast(station.last_problem[0].to_upper() + station.last_problem.substr(1))
		return
	if not by_mouse:
		_mouse_aim = false
	var best := _best_choice(_mouse)
	if not best.is_empty():
		best.do.call()


func _back() -> void:
	if station != null:
		_leave()
	elif not sim.held(PLAYER).is_empty():
		_do(&"put_back")


func _pause() -> void:
	_open(hud.show_pause)


## Stops the clock and lays a sheet over the shop.
func _open(show: Callable) -> void:
	running = false
	if station != null:
		station.release()
	show.call()


func _market(kirana: bool) -> void:
	_open(func() -> void: Books.market(hud, sim, kirana))


func _menu_board() -> void:
	_open(func() -> void: Books.menu_board(hud, sim))


func _arrange() -> void:
	if sim.phase != GameSim.Phase.PREP:
		hud.toast("You can move furniture before you open")
	elif not sim.held(PLAYER).is_empty():
		hud.toast("Put that down first")
	else:
		_leave()
		builder.start()


## The furniture shop. It can also be opened from the room, without walking there.
func _bazaar(tab := "seats") -> void:
	if sim.phase != GameSim.Phase.PREP:
		hud.toast("The furniture shop is for before you open")
	elif not sim.held(PLAYER).is_empty():
		hud.toast("Put that down first")
	else:
		_leave()
		builder.stop()
		_open(func() -> void: Bazaar.open(hud, sim, tab))


## Something was bought: carry it into the room.
func _furnish(kind: String, color: int) -> void:
	_on_resume()
	builder.start()
	builder.take_new(kind, color)


func _build_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				builder.click(e.position)
			MOUSE_BUTTON_RIGHT:
				builder.drop()
			MOUSE_BUTTON_WHEEL_UP:
				cam.zoom_by(-1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				cam.zoom_by(1.0)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R:
				builder.turn()
			KEY_X:
				builder.sell()
			KEY_T:
				builder.recolor()
			KEY_F:
				_bazaar()
			KEY_Z:
				cam.turn(-1)
			KEY_C:
				cam.turn(1)
			KEY_Q, KEY_ESCAPE:
				if not builder.drop():
					builder.stop()
			KEY_B:
				builder.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and station != null:
		station.release()


func _on_start(pace: float) -> void:
	sim.pace = pace
	Store.save(sim)
	_on_resume()


func _on_continue(saved: Dictionary) -> void:
	if not sim.from_data(saved):
		hud.toast("That file is not a PASAL save this version can open", 4.0)
		return
	Store.save(sim)
	if sim.phase == GameSim.Phase.SUMMARY:
		sfx.start()
		Books.summary(hud, sim)
	else:
		_on_resume()


func _on_resume() -> void:
	hud.close_overlay()
	running = true
	sfx.start()


func _on_next_day() -> void:
	_taught.clear()
	sim.command(PLAYER, &"next_day")
	at = Vector2(4.2, 1.5)
	_on_resume()
	_news()


func _news() -> void:
	if Books.morning(hud, sim, _taught):
		running = false


# --- Reactions --------------------------------------------------------------

func _on_event(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"boil_over":
			sfx.play("sizzle")
			hud.toast("The milk boiled over! The flame is out and some tea is gone.", 3.2)
		&"hold":
			_pour_sound = true
		&"release":
			_pour_sound = false
		&"cup_ready":
			sfx.play("clink")
			hud.toast("%s cup" % Quality.word(data.score), 1.4)
		&"spill":
			sfx.play("splash", 0.6)
		&"spoon":
			sfx.play("spoon")
		&"flame":
			sfx.play("knob", 0.7, 0.8 + data.level * 0.15)
		&"lid":
			sfx.play("clink", 0.7, 0.6)
		&"splash":
			sfx.play("splash")
		&"loaded", &"put", &"picked":
			sfx.play("put", 0.7)
		&"part_plated":
			sfx.play("put", 0.7)
			hud.toast("%d on the plate. The next batch fills it up." % data.count)
		&"plated":
			sfx.play("clink", 0.8, 0.8)
		&"folded":
			sfx.play("done", 0.7)
			var text: String = "%s fold" % Quality.word(data.score)
			if data.level_up:
				text = "Your hands are learning. Each fold now makes %d." % sim.fold_yield()
			hud.toast(text, 3.0 if data.level_up else 1.1)
		&"taught":
			_taught.append(data.dish)
			if data.dish == "chowmein":
				hud.toast("Chowmein is on the menu", 3.0)
		&"gas_out":
			sfx.play("knob", 1.0, 0.6)
			hud.toast("The gas has run out. Change the cylinder, by the basin." if data.spare else "The gas has run out, and there is no spare!", 4.0)
		&"gas_changed":
			sfx.play("clang")
			hud.toast("A fresh cylinder")
		&"chopped":
			sfx.play("done", 0.5)
			hud.toast("%s cut" % ("Even" if data.score > 0.85 else ("Fair" if data.score > 0.55 else "Rough")), 1.2)
		&"wok_in":
			sfx.play("sizzle" if sim.wok.is_hot() else "put", 0.7)
		&"said":
			hud.say(data.customer, data.text)
		&"credit_asked":
			sfx.play("done", 0.5, 0.7)
		&"credit_answered":
			hud.say(data.customer, "You are a good person. I will not forget." if data.yes else "Fine. Fine. Here.")
		&"debt_paid":
			sfx.play("coin")
			hud.toast("%s paid back %s" % [data.name, Ui.rupees(data.amount)], 3.0)
		&"friends":
			hud.toast("%s is bringing friends today" % data.name, 4.0)
		&"opened":
			sfx.play("bell")
			hud.toast("The shop is open")
		&"learned":
			sfx.play("done")
			hud.toast("%s: learned" % Dishes.ALL[data.dish].name, 3.0)
			Store.save(sim)
		&"painted":
			sfx.play("put", 0.6)
			Store.save(sim)
		&"goal":
			sfx.play("cheer")
			hud.toast("Goal!  Kathmandu %d, Pokhara %d" % data.score, 2.5)
		&"pool":
			_float_over(data.customer, "+Rs%d for pool" % data.amount, Color("d9f0b5"))
		&"turned":
			sfx.play("sizzle", 0.4, 1.2)
		&"shaken":
			sfx.play("shake", 0.6, randf_range(0.9, 1.1))
		&"door":
			sfx.play("bell", 0.35, 1.2)
		&"ordered":
			sfx.play("done", 0.5, 0.8)
		&"served":
			sfx.play("put")
			_float_over(data.customer, data.word if data.note == "" else "%s, %s" % [data.word, data.note],
				Ui.PAPER if data.score >= 0.7 else Color("ffb7a3"))
		&"paid":
			sfx.play("coin")
			_float_over(data.customer, "+Rs%d%s" % [data.amount, " with a tip" if data.tip > 0 else ""], Color("d9f0b5"))
		&"walked_out":
			sfx.play("sigh")
			_float_over(data.customer, data.get("why", "Left without eating"), Color("ffb7a3"))
		&"closed":
			_leave()
			running = false
			Store.save(sim)
			Books.summary(hud, sim)
		&"new_day":
			Store.save(sim)
		&"bought":
			sfx.play("coin", 0.7)
			Store.save(sim)
		&"furnished", &"sold":
			sfx.play("put" if kind == &"furnished" else "coin")
			at = sim.layout.nearest_walkable(at)
			Store.save(sim)
		&"menu", &"repaid", &"hired":
			sfx.play("put" if kind != &"repaid" else "coin", 0.6)
			Store.save(sim)
		&"loan":
			hud.toast("Your uncle lends you Rs%d. Pay him back when you can." % data.amount, 5.0)
		&"ran_out":
			sfx.play("no", 0.5)
			hud.toast("That was the last of the %s" % Stock.ITEMS[data.item].name.to_lower())


func _float_over(id: int, text: String, color: Color) -> void:
	var c := sim.find_customer(id)
	if c != null:
		hud.float_text(Vector3(c.pos.x, 1.7, c.pos.y), text, color)
