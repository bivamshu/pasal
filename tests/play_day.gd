extends Node
## Plays one whole day using only key presses and mouse input, the way a person would.
## Run: godot --headless --fixed-fps 60 --path . tests/play_day.tscn -- <seed>
## Fixed steps give the timing a player gets at 60 fps, as fast as the machine can go.

const KEYS := {KEY_W: Vector2(0, 1), KEY_S: Vector2(0, -1), KEY_A: Vector2(-1, 0), KEY_D: Vector2(1, 0)}

var main: Node3D
var sim: GameSim
var problems := 0


func _ready() -> void:
	get_tree().create_timer(1500.0).timeout.connect(func() -> void:
		print("STUCK  phase %d, at %s, holding %s, customers %s" % [sim.phase, main.at, sim.held(0), sim.customers.map(func(c: Customer) -> int: return c.state)])
		get_tree().quit(1))
	get_window().size = Vector2i(1280, 720)
	Store.path = "user://test_save_%s.json" % "_".join(OS.get_cmdline_user_args())
	DirAccess.remove_absolute(Store.path)
	main = load("res://view/main.tscn").instantiate()
	add_child(main)
	sim = main.sim
	var args := OS.get_cmdline_user_args()
	sim.rng.seed = int(args[0]) if not args.is_empty() else 5
	await wait(0.5)
	await press("Normal")
	await wait(0.3)
	expect(main.running, "the start button starts the game")
	if not main.running:
		get_tree().quit(1)
		return
	await shop(ShopLayout.RACK_SPOT, "Buy supplies", {"milk": 3, "chicken": 2, "vegetables": 1})
	await fold(10)
	await brew()
	await steam()
	await use(Vector2(5.75, 4.6), "Open the shop")
	expect(sim.phase == GameSim.Phase.OPEN, "the shop opens")
	while sim.phase == GameSim.Phase.OPEN:
		await serve_someone()
	await wait(0.5)
	expect(main.hud.overlay_open(), "the closing screen shows")
	var s := sim.stats
	print("day 1: served %d/%d, sales %d, profit %d, comments %s" % [s.served, s.expected, s.revenue, s.profit, s.comments.map(func(c: Dictionary) -> String: return c.text)])
	expect(s.served == s.expected, "everyone was served")
	await tap(KEY_ENTER)
	await wait(0.4)
	expect(sim.day == 2 and main.running, "Enter starts day 2")
	await arrange()
	await reload()
	print("control test: %d problems" % problems)
	get_tree().quit(1 if problems > 0 else 0)


## Presses the button with this text, the way a person would.
func press(text: String) -> bool:
	for b: Button in main.hud.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text):
			await click(b.get_global_rect().get_center())
			return true
	expect(false, "there is a button '%s'" % text)
	return false


func shop(at: Vector2, label: String, order: Dictionary) -> void:
	if not await use(at, label, (Vector2(at.x, 0) - at).normalized() if label.ends_with("kirana") else Vector2(-1, 0)):
		return
	await wait(0.2)
	var plus: Array = main.hud._overlay_box.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "+")
	for item: String in order:
		for i in order[item]:
			await click(plus[Stock.ITEMS.keys().find(item)].get_global_rect().get_center())
	var before := sim.stock.amount(order.keys()[0])
	await press("Buy for")
	await wait(0.2)
	expect(sim.stock.amount(order.keys()[0]) > before and main.running, "bought %s" % order)


func arrange() -> void:
	await tap(KEY_B)
	await wait(1.0)
	var cash := sim.cash
	await press("Marigold pot")
	await click(main.cam.unproject_position(Vector3(6.6, 0, 3.0)))
	expect(sim.layout.count("plant") == 1 and sim.cash == cash - 220, "a plant bought and placed with the mouse")
	var id: int = sim.layout.objects[1].id
	var from: Vector2 = sim.layout.objects[1].pos
	await click(main.cam.unproject_position(Vector3(from.x, 0.6, from.y)))
	await tap(KEY_R)
	await click(main.cam.unproject_position(Vector3(4.25, 0, 2.5)))
	expect(sim.layout.find(id).pos.distance_to(from) > 0.5 and sim.layout.find(id).turn == 1, "a table picked up, turned and moved")
	await press("Done")
	expect(not main.builder.active, "arranging ends")
	await tap(KEY_N)
	expect(main.hud.overlay_open(), "the khata opens")
	await tap(KEY_Q)
	expect(main.running, "and closes")


func reload() -> void:
	var before := JSON.stringify(sim.to_data().layout)
	var cash := sim.cash
	main.queue_free()
	await wait(0.2)
	main = load("res://view/main.tscn").instantiate()
	add_child(main)
	sim = main.sim
	await wait(0.3)
	await press("Continue, day 2")
	expect(main.running and sim.day == 2 and sim.cash == cash, "the saved shop comes back")
	expect(JSON.stringify(sim.to_data().layout) == before, "with the furniture where it was")


func expect(ok: bool, what: String) -> void:
	if not ok:
		problems += 1
	print("ok    " if ok else "FAIL  ", what)


## Always lets a few frames pass too, so input sent just before has been handled.
func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	for i in 3:
		await get_tree().process_frame


func until(done: Callable) -> void:
	while not done.call():
		await get_tree().process_frame


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await wait(0.15)
	key(code, false)
	await wait(0.15)


func mouse_to(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = get_window().get_final_transform() * p
	e.global_position = e.position
	e.relative = Vector2(1, 1)
	Input.parse_input_event(e)


func button(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = get_window().get_final_transform() * p
	e.global_position = e.position
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)


func click(p: Vector2, seconds := 0.08) -> void:
	mouse_to(p)
	await get_tree().process_frame
	button(p, true)
	await wait(seconds)
	button(p, false)
	await wait(0.1)


func spot(what: String, seconds := 0.08) -> void:
	await click(main.cam.unproject_position(main.station.to_global(main.station.spots[what].pos)), seconds)


func walk(to: Vector2) -> void:
	for p in sim.layout.find_path(main.at, to):
		var tries := 0
		while main.at.distance_to(p) > 0.16 and tries < 300:
			tries += 1
			var up: Vector2 = main.cam.up_screen()
			var way: Vector2 = (p - main.at).normalized()
			var screen := Vector2(way.dot(Vector2(-up.y, up.x)), way.dot(up))
			for k: Key in KEYS:
				key(k, screen.dot(KEYS[k]) > 0.38)
			await get_tree().process_frame
	for k: Key in KEYS:
		key(k, false)
	await get_tree().process_frame


## Walks over, checks the prompt offers what we want, and presses E.
func use(at: Vector2, label: String, face := Vector2.ZERO) -> bool:
	await walk(at)
	if face != Vector2.ZERO:
		main.facing = face
	await get_tree().process_frame
	await get_tree().process_frame
	var offered: String = main.hud._prompt.text
	if sim.phase == GameSim.Phase.SUMMARY:
		return false  # the day ended while we were walking
	if not offered.ends_with(label):
		expect(false, "at %s wanted '%s' but was offered '%s'" % [at, label, offered])
		return false
	await tap(KEY_E)
	return true


func fold(times: int) -> void:
	await use(Vector2(4.95, 1.1), "Fold momo", Vector2(0, -1))
	await wait(1.2)
	var before := sim.raw_momo.size()
	while sim.raw_momo.size() < before + times and _tries_left():
		var at := func(i: float) -> Vector2:
			var turn: Vector3 = main.station._rim(0).rotated(Vector3.UP, -i * TAU / 12.0)
			return main.cam.unproject_position(main.station._wrapper.to_global(turn + Vector3(0, 0.012, 0)))
		mouse_to(at.call(0.0))
		await get_tree().process_frame
		button(at.call(0.0), true)
		for i in 26:
			mouse_to(at.call(i * 0.5))
			await get_tree().process_frame
		button(at.call(0.0), false)
		await wait(0.6)
	expect(sim.raw_momo.size() >= before + times, "%d momo folded with the mouse (%d)" % [times, sim.raw_momo.size() - before])
	await tap(KEY_Q)
	await wait(0.6)


var _tries := 0
func _tries_left() -> bool:
	_tries += 1
	return _tries < 60


func brew() -> void:
	await use(Vector2(1.15, 1.1), "Make tea", Vector2(0, -1))
	await wait(1.2)
	if sim.pot.volume() > 0.0:
		await spot("empty")
	await spot("water", 1.5)
	await spot("milk", 1.6)
	for i in 3:
		await spot("leaves")
	for i in 6:
		await spot("sugar")
	for i in 3:
		await spot("flame")
	await until(func() -> bool: return sim.pot.is_boiling())
	await spot("flame")
	await spot("flame")
	await until(func() -> bool: return sim.pot.strength >= 1.0)
	expect(sim.pot.flame_level == 1, "the flame knob turns down to low")
	print("      pot %.2f full, judged %s, boil-overs %d" % [sim.pot.volume(), sim.pot.judge(), sim.stats.boil_overs])
	while sim.pot.volume() > 0.2 and sim.cups.size() < 2:
		if not await pour_cup():
			break
	expect(sim.cups.size() >= 2, "%d cups poured" % sim.cups.size())
	await tap(KEY_Q)
	await wait(0.6)


func pour_cup() -> bool:
	var cups := sim.cups.size()
	mouse_to(main.cam.unproject_position(main.station.to_global(main.station.spots.cup.pos)))
	await get_tree().process_frame
	button(main._mouse, true)
	var guard := 0
	while sim.cup_fill < 0.93 and guard < 600:
		guard += 1
		await get_tree().process_frame
	button(main._mouse, false)
	await wait(0.2)
	if sim.cups.size() == cups:
		expect(false, "a poured cup reaches the shelf (fill %.2f)" % sim.cup_fill)
		return false
	return true


func steam() -> void:
	await use(Vector2(3.0, 1.1), "Use the steamer", Vector2(0, -1))
	await wait(1.2)
	if sim.steamer.lid:
		await spot("lid")
	await spot("raw")
	await spot("lid")
	for i in 3:
		await spot("flame")
	expect(sim.steamer.folds.size() >= 10 and sim.steamer.lid, "the steamer is loaded and closed")
	await until(func() -> bool: return sim.steamer.doneness >= 1.05)
	await spot("lid")
	for i in 2:
		await spot("plate")
		await spot("achar")
	await spot("flame")
	expect(sim.plates.size() >= 2 and sim.plates.all(func(p: Dictionary) -> bool: return p.achar), "two plates with achar")
	await tap(KEY_Q)
	await wait(0.6)


func serve_someone() -> void:
	for c: Customer in sim.customers:
		if c.state != Customer.State.WAITING:
			continue
		if (sim.cups if c.order == "tea" else sim.plates).is_empty():
			if c.order == "tea":
				if sim.pot.volume() > 0.2 and sim.pot.strength >= 0.9:
					await use(Vector2(1.15, 1.1), "Make tea", Vector2(0, -1))
					await wait(1.0)
					await pour_cup()
					await tap(KEY_Q)
					await wait(0.5)
					return
				if sim.stock.amount("milk") < 300.0:
					await shop(ShopLayout.KIRANA_SPOT, "Buy at the kirana", {"milk": 1})
				await brew()
			else:
				if sim.stock.portions(Stock.MOMO) < 10 and sim.raw_momo.size() < 10:
					await shop(ShopLayout.KIRANA_SPOT, "Buy at the kirana", {"chicken": 1, "vegetables": 1})
				await fold(10)
				await steam()
		if c.state != Customer.State.WAITING:
			return
		var side: Vector2 = Vector2(2.0, 1.1) if c.order == "tea" else Vector2(4.05, 1.1)
		if await use(side, "Take a cup of tea" if c.order == "tea" else "Take a plate of momo", Vector2(0, -1)):
			var near: Vector2 = sim.layout.seats[c.seat].approach
			await use(near, "Serve %s" % c.display_name, (c.pos - near).normalized())
			if not sim.held(0).is_empty():
				await tap(KEY_Q)
		return
	for seat: int in sim.dirty_seats:
		var near: Vector2 = sim.layout.seats[seat].approach
		if await use(near, "Clear the table", (sim.layout.seats[seat].pos - near).normalized()):
			await use(Vector2(6.25, 1.1), "Wash up", Vector2(0, -1))
		return
	await wait(0.2)
