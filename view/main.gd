extends Node3D
## Connects input, the simulation and everything on screen.

const PLAYER := 0
const REACH := 1.25
const SPEED := 2.6
const COUNTER_Y := 0.9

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
var _speed := 0.0
var _mouse_aim := false
var _mouse := Vector2.ZERO


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("8b8984"))
	_light()
	add_child(room)
	add_child(cam)
	add_child(sfx)
	_add_station("tea", TeaStation.new(), 1.15)
	_add_station("steam", SteamStation.new(), 3.0)
	_add_station("fold", FoldStation.new(), 4.95)
	for s: Array in [["cups", 2.0], ["plates", 4.05]]:
		var shelf := Node3D.new()
		shelf.position = Vector3(s[1], COUNTER_Y, 0.33)
		add_child(shelf)
		_shelves[s[0]] = {"node": shelf, "key": ""}
	add_child(player)
	player.dress(Color("d8c9a5"), "player")
	hud.setup(sim, cam)
	add_child(hud)
	add_child(builder)
	builder.setup(sim, room, cam, hud)
	hud.start_pressed.connect(_on_start)
	hud.continue_pressed.connect(_on_continue)
	hud.next_day_pressed.connect(_on_next_day)
	hud.resume_pressed.connect(_on_resume)
	sim.event.connect(_on_event)
	hud.show_start(Store.read())
	cam.snap()


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8b8984")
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


func _add_station(key: String, s: Station, x: float) -> void:
	s.position = Vector3(x, COUNTER_Y, 0.33)
	add_child(s)
	s.setup(sim, sfx)
	stations[key] = s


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
	room.show_stock(sim.stock)
	for s: Station in stations.values():
		s.show_state(dt)
	room.face_camera(cam._yaw)
	var mouse := _mouse
	if station != null:
		station.drag(cam, mouse)
		station.hovered = station.pick(cam, mouse)
	elif builder.active:
		builder.follow(mouse)
		var right := Vector2(-cam.up_screen().y, cam.up_screen().x)
		cam.focus = Vector3(3.5 + right.x * 1.1, 0.4, 2.5 + right.y * 1.1)
	else:
		cam.focus = Vector3(lerpf(3.5, at.x, 0.45), 0.4, lerpf(2.6, at.y, 0.45))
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
		at = at.clamp(Vector2(-3.5, 0), Vector2(10.5, 7.6))
		_step += _speed * dt
		if _step > 0.36:
			_step = 0.0
			sfx.play("step", 0.35, randf_range(0.9, 1.1))
	player.position = Vector3(at.x, 0, at.y)
	player.pose(_speed, false, facing if station == null else Vector2(0, -1), dt)
	player.show_item(sim.held(PLAYER))
	player.visible = station == null and not builder.active


func _show_people(dt: float) -> void:
	var seen := {}
	for c in sim.customers:
		seen[c.id] = true
		if not _people.has(c.id):
			var a := Actor.new()
			add_child(a)
			a.dress(Actor.CLOTHES[c.look], c.group)
			a.position = Vector3(c.pos.x, 0, c.pos.y)
			_people[c.id] = a
		var a := _people[c.id]
		var target := Vector3(c.pos.x, 0, c.pos.y)
		var speed := 1.0 if not c.path.is_empty() else 0.0
		a.position = a.position.lerp(target, 1.0 - exp(-18.0 * dt))
		var slump := 1.0 - c.patience_left() if c.state == Customer.State.WAITING else 0.0
		a.pose(speed, c.is_seated(), c.facing, dt, slump)
		var served := {}
		if c.state == Customer.State.EATING:
			served = {"kind": "tea", "fill": 1.0} if c.order == "tea" else {"kind": "momo", "achar": true}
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
	n.position = Vector3(p.x, 0.73, p.y)
	add_child(n)
	Shapes.item(n, data)
	_dirty[key] = n


func _show_shelves() -> void:
	for which: String in _shelves:
		var items := sim.cups if which == "cups" else sim.plates
		var key := str(items.map(func(i: Dictionary) -> String: return str(i.get("achar", ""), i.get("fill", ""))))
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
	sfx.loop("steam", quiet * near * clampf((sim.steamer.temp - 80.0) / 20.0, 0, 1) * 0.5)
	sfx.loop("pour", quiet * (0.7 if _pour_sound else 0.0))
	sfx.loop("street", quiet * 0.5)


# --- What the player can do here --------------------------------------------

func _choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hold := sim.held(PLAYER)
	var free := hold.is_empty()
	if free:
		out.append({"at": Vector2(1.15, 0.95), "label": "Make tea", "do": func() -> void: _enter("tea")})
		out.append({"at": Vector2(3.0, 0.95), "label": "Use the steamer", "do": func() -> void: _enter("steam")})
		out.append({"at": Vector2(4.95, 0.95), "label": "Fold momo", "do": func() -> void: _enter("fold")})
		if not sim.cups.is_empty():
			out.append({"at": Vector2(2.0, 0.95), "label": "Take a cup of tea", "do": func() -> void: _do(&"take_cup")})
		if not sim.plates.is_empty():
			out.append({"at": Vector2(4.05, 0.95), "label": "Take a plate of momo", "do": func() -> void: _do(&"take_plate")})
		for i: int in sim.dirty_seats:
			out.append({"at": sim.layout.seats[i].pos, "label": "Clear the table", "do": func() -> void: _do(&"collect", {"seat": i})})
		if sim.phase == GameSim.Phase.PREP:
			out.append({"at": ShopLayout.RACK_SPOT - Vector2(0.4, 0), "label": "Buy supplies", "do": func() -> void: _market(false)})
			out.append({"at": Vector2(5.75, 5.0), "label": "Open the shop", "do": func() -> void: _do(&"open_shop")})
		out.append({"at": Vector2(ShopLayout.KIRANA_SPOT.x, 5.3), "label": "Buy at the kirana", "do": func() -> void: _market(true)})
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
		var score := d - 0.45 * facing.dot(to.normalized())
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
	cam.look_close(station.global_position + station.focus_offset - Vector3(station.view_size * 0.22, 0, 0), station.view_size)
	sfx.play("put", 0.5)


func _leave() -> void:
	if station == null:
		return
	station.leave()
	station.hovered = ""
	station = null
	cam.look_wide()


func _goal() -> String:
	if sim.phase == GameSim.Phase.PREP:
		if sim.day == 1 and sim.stock.amount("milk") + sim.stock.amount("chicken") < 1.0 and sim.raw_momo.is_empty():
			return "Buy milk, chicken and vegetables\nat the supply shelf by the left wall."
		if sim.day == 1 and sim.raw_momo.is_empty() and sim.steamer.folds.is_empty() and sim.can_fold().ok:
			return "Fold some momo at the board on the right.\nFive make a plate."
		if sim.day == 1 and sim.cups.is_empty() and sim.pot.volume() < 0.1 and sim.raw_momo.size() < GameSim.PLATE:
			return "%d of 5 momo folded." % sim.raw_momo.size()
		if sim.day == 2:
			return "New today: press B to arrange the shop,\nand N to read your notebook."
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
		if hud.can_close and (e.is_action_pressed("ui_cancel") or e is InputEventKey and e.pressed and e.physical_keycode in [KEY_Q, KEY_N]):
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


func _arrange() -> void:
	if sim.phase != GameSim.Phase.PREP:
		hud.toast("You can move furniture before you open")
	elif not sim.held(PLAYER).is_empty():
		hud.toast("Put that down first")
	else:
		_leave()
		builder.start()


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
	sim.command(PLAYER, &"next_day")
	at = Vector2(4.2, 1.5)
	_on_resume()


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
		&"opened":
			sfx.play("bell")
			hud.toast("The shop is open")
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
			_float_over(data.customer, "Left without eating", Color("ffb7a3"))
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
		&"loan":
			hud.toast("Your uncle lends you Rs%d. Pay him back when you can." % data.amount, 5.0)
		&"ran_out":
			sfx.play("no", 0.5)
			hud.toast("That was the last of the %s" % Stock.ITEMS[data.item].name.to_lower())


func _float_over(id: int, text: String, color: Color) -> void:
	var c := sim.find_customer(id)
	if c != null:
		hud.float_text(Vector3(c.pos.x, 1.7, c.pos.y), text, color)
