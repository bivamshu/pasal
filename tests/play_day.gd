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
	if args.size() > 1 and args[1] == "late":
		await late()
		return
	if args.size() > 1 and args[1] == "place":
		await place()
		return
	await shop(ShopLayout.RACK_SPOT, "Buy supplies", {"milk": 3})
	await service()
	var s := sim.stats
	print("day 1: served %d/%d, sales %d, profit %d, comments %s" % [s.served, s.expected, s.revenue, s.profit, s.comments.map(func(c: Dictionary) -> String: return c.text)])
	expect(s.served == s.expected, "everyone was served")
	await tap(KEY_ENTER)
	await wait(0.4)
	expect(sim.day == 2 and main.hud.overlay_open(), "Enter brings the news of day 2")
	await tap(KEY_ENTER)
	expect(main.running, "and Enter again starts it")
	await shop(ShopLayout.RACK_SPOT, "Buy supplies", {"milk": 2, "chicken": 1, "vegetables": 1})
	await arrange()
	await reload()
	await fold(10)
	await steam()
	await service()
	print("day 2: served %d/%d, profit %d, comments %s" % [sim.stats.served, sim.stats.expected, sim.stats.profit, sim.stats.comments.map(func(c: Dictionary) -> String: return c.text)])
	expect(sim.stats.served >= sim.stats.expected - 2, "nearly everyone was served momo and tea")
	print("control test: %d problems" % problems)
	get_tree().quit(1 if problems > 0 else 0)


func service() -> void:
	await use(Vector2(5.75, 4.6), "Open the shop")
	expect(sim.phase == GameSim.Phase.OPEN, "the shop opens")
	while sim.phase == GameSim.Phase.OPEN:
		await serve_someone()
	await wait(0.5)
	expect(main.hud.overlay_open(), "the closing screen shows")


## Day 9 of a shop doing well: wok, menu board, hiring, gas, credit.
func late() -> void:
	sim.day = 9
	sim.regulars.deepak.visits = 1
	sim._book("test", 6000.0)
	sim._teach()
	sim._drift_prices()
	await use(ShopLayout.RACK_SPOT, "Buy supplies", Vector2(-1, 0))
	await wait(0.2)
	await press("Wok and chopping")
	expect(sim.menu.has("chowmein"), "the wok counter is bought at the market")
	await press("Leave")
	await shop(ShopLayout.RACK_SPOT, "Buy supplies", {"milk": 3, "vegetables": 3, "noodles": 4, "gas": 1})
	expect(sim.gas.size() == 2, "with a spare cylinder")
	await tap(KEY_M)
	await press("Make special")
	expect(sim.special == "tea", "a special is chosen on the menu board")
	var plus: Array = main.hud._overlay_box.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "+")
	await click(plus[0].get_global_rect().get_center())
	expect(sim.menu.tea.price == Dishes.ALL.tea.price + 5, "and a price raised")
	sim.command(0, &"set_menu", {"dish": "momo", "on": false, "price": 180.0})
	await press("Done")
	await tap(KEY_N)
	await press("People")
	await press("Hire Maya")
	expect(sim.helper.hired, "Maya is hired in the khata")
	await press("Close")
	await chop(4)
	await fry()
	expect(sim.ready("chowmein") and sim.judge_item(sim.plates[0]).score > 0.7, "chowmein made with the mouse: %s" % [sim.judge_item(sim.plates[0]) if not sim.plates.is_empty() else {}])
	sim.gas[0] = 5.0
	await wait(1.0)
	await service()
	print("day 9: served %d/%d, profit %d, lost gas %s, comments %s" % [sim.stats.served, sim.stats.expected, sim.stats.profit, sim.gas, sim.stats.comments.map(func(c: Dictionary) -> String: return c.text)])
	expect(sim.stats.served >= sim.stats.expected * 0.7, "most people were served with Maya's help")
	var deepak: Array = sim.stats.comments.filter(func(c: Dictionary) -> bool: return c.name == "Deepak dai")
	expect(asked > 0 or (not deepak.is_empty() and deepak[0].score == 0.0), "Deepak asked for credit and was answered, or left hungry (%d)" % asked)
	expect(talked > 0, "and people were talked to (%d)" % talked)
	print("control test: %d problems" % problems)
	get_tree().quit(1 if problems > 0 else 0)


## A rich shop buys rooms, machines, recipes and paint, then cooks on every new station. All with the mouse.
func place() -> void:
	sim.day = 9
	sim._book("test", 90000.0)
	sim._teach()
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 3, Stock.ITEMS[item].price, 9)
	await use(sim.layout.bazaar_spot() - Vector2(0, 0.1), "Look around the furniture shop", Vector2(0, -1))
	await wait(0.2)
	await press("Rooms")
	await press("Take the room")
	expect(sim.has_room("left"), "the left room is bought")
	await entry("The room on the right")
	await press("Take the room")
	expect(sim.has_room("right"), "and the right one")
	await press("Recipes")
	for dish: String in ["coffee", "latte", "sekuwa", "beer", "cocktail"]:
		await entry(Dishes.ALL[dish].name)
		await press("Learn it")
		expect(sim.menu.has(dish), "%s learned" % dish)
	await entry("Liquor licence")
	await press("Apply for")
	expect(sim.equipment.has("licence"), "a licence is bought")
	await press("Paint and tiles")
	await entry("Black and white")
	expect(sim.layout.look.floor == "checker", "the floor is retiled")
	await press("Signboard")
	var line: LineEdit = main.hud._overlay_box.find_children("*", "LineEdit", true, false)[0]
	line.text = "Mero Pasal"
	await press("Paint the name")
	expect(sim.layout.sign_text == "Mero Pasal", "the sign is repainted")
	await buy("Kitchen and bar", "Coffee machine", Vector3(-2.0, 0, 1.0))
	await buy("Kitchen and bar", "Charcoal grill", Vector3(-4.5, 0, 1.0))
	await buy("Kitchen and bar", "Bar with bottles", Vector3(9.5, 0, 1.0))
	await buy("Fun", "Pool table", Vector3(10.0, 0, 3.4))
	await buy("Fun", "Television", Vector3(8.6, 1.6, 0))
	expect(sim.layout.objects.size() == 8, "five things bought and placed with the mouse (%d)" % (sim.layout.objects.size() - 3))
	# Repaint one that is standing there already.
	await tap(KEY_B)
	await wait(0.8)
	var pool := sim.layout.first("pool_table")
	var at: Vector2 = main.cam.unproject_position(Vector3(pool.pos.x, 0.6, pool.pos.y))
	await click(at)
	await tap(KEY_T)
	await click(main.cam.unproject_position(Vector3(pool.pos.x, 0, pool.pos.y)))
	expect(sim.layout.first("pool_table").color == 1, "and one repainted")
	await press("Done")
	await wait(0.5)
	var saved := JSON.stringify(sim.to_data().layout)
	expect(JSON.stringify(Store.read().layout) == JSON.stringify(JSON.parse_string(saved)), "all of it is saved")
	await use(ShopLayout.front(sim.layout.first("coffee_machine")), "Use the coffee machine", Vector2(0, -1))
	await wait(1.0)
	await spot("shot", 5.0)
	await spot("milk", 4.5)
	await spot("latte")
	expect(sim.ready("latte") and sim.judge_item(sim.cups[-1]).score > 0.85, "a good latte %s" % [sim.cups])
	await tap(KEY_Q)
	await wait(0.5)
	await use(ShopLayout.front(sim.layout.first("bar")), "Pour drinks", Vector2(0, -1))
	await wait(1.0)
	var glass: Vector2 = main.cam.unproject_position(main.station.to_global(main.station.spots.beer.pos))
	mouse_to(glass)
	await get_tree().process_frame
	button(glass, true)
	await until(func() -> bool: return sim.bar.fill > 0.92 or sim.ready("beer"))
	button(glass, false)
	await wait(0.2)
	expect(sim.ready("beer") and sim.judge_item(sim.cups[-1]).score > 0.85, "a good beer %s" % [sim.cups[-1]])
	var shaker: Vector2 = main.cam.unproject_position(main.station.to_global(main.station.spots.shaker.pos))
	mouse_to(shaker)
	await get_tree().process_frame
	button(shaker, true)
	for i in 60:
		mouse_to(shaker + Vector2(0, 30.0 * (i % 2)))
		await get_tree().process_frame
	button(shaker, false)
	expect(sim.bar.shake > 0.85, "a shaken shaker (%.2f)" % sim.bar.shake)
	await tap(KEY_Q)
	await wait(0.5)
	await use(ShopLayout.front(sim.layout.first("grill")), "Use the grill", Vector2(0, -1))
	await wait(1.0)
	await spot("meat")
	await until(func() -> bool: return sim.grill.skewers[2].a > 1.0)
	for i in 3:
		await spot("s%d" % i)
	await until(func() -> bool: return sim.grill.skewers[2].b > 1.0)
	await spot("plate")
	expect(sim.ready("sekuwa") and sim.judge_item(sim.plates[-1]).score > 0.85, "a good plate of sekuwa %s" % [sim.plates])
	await tap(KEY_Q)
	await wait(0.5)
	await tap(KEY_N)
	await press("People")
	await press("Hire Bikash")
	await press("Inside")
	expect(sim.waiters[0].hired and sim.smoking == "inside", "a waiter is hired and smoking allowed")
	await press("Close")
	await tap(KEY_M)
	expect(main.hud.overlay_open(), "the long menu opens")
	await press("Done")
	print("control test: %d problems" % problems)
	get_tree().quit(1 if problems > 0 else 0)


## Chooses a line in the furniture shop's list.
func entry(name: String) -> void:
	for l: Label in main.hud._overlay_box.find_children("*", "Label", true, false):
		if l.text.begins_with(name) and l.get_parent().get_parent() is Button:
			var s: ScrollContainer = l.get_parent().get_parent().get_parent().get_parent()
			s.ensure_control_visible(l.get_parent().get_parent())
			await get_tree().process_frame
			await get_tree().process_frame
			await click(l.get_global_rect().get_center())
			return
	expect(false, "the list has '%s'" % name)


func buy(tab: String, name: String, where: Vector3) -> void:
	if not main.hud.overlay_open():
		await tap(KEY_F)
	await press(tab)
	await entry(name)
	await press("Take it for")
	await wait(0.8)
	var before := sim.layout.objects.size()
	await click(main.cam.unproject_position(where))
	expect(sim.layout.objects.size() == before + 1, "%s goes in (%s)" % [name, main.builder.prompt()])
	await press("Done")


var asked := 0
var talked := 0


func chop(times: int) -> void:
	await use(Vector2(6.0, 3.1), "Chop vegetables", Vector2(1, 0))
	await wait(1.0)
	var before := sim.chopped.size()
	for i in times:
		if not sim.can_chop().ok:
			break
		await tap(KEY_E)
		while main.station._time >= 0.0:
			var next: int = main.station._hits.size()
			if main.station._time / ChopStation.BEAT >= next - 0.02:
				key(KEY_E, true)
				await get_tree().process_frame
				key(KEY_E, false)
			await get_tree().process_frame
		await wait(0.6)
	expect(sim.chopped.size() > before and sim.chopped[-1] > 0.8, "%d portions chopped in rhythm %s" % [sim.chopped.size() - before, sim.chopped])
	await tap(KEY_Q)
	await wait(0.5)


func fry() -> void:
	await use(Vector2(6.0, 2.1), "Use the wok", Vector2(1, 0))
	await wait(1.0)
	while sim.wok.flame_level < 3:
		if sim.gas[0] <= 0.0:
			await tap(KEY_Q)
			return
		await spot("flame")
	await until(func() -> bool: return sim.wok.is_hot() or sim.wok.flame_level == 0)
	await spot("oil")
	for i in mini(2, sim.chopped.size()):
		await spot("vegetables")
		await spot("noodles")
	await spot("sauce")
	var c: Vector2 = main.cam.unproject_position(main.station.to_global(main.station.spots.stir.pos))
	mouse_to(c)
	await get_tree().process_frame
	button(c, true)
	var t := 0.0
	while sim.wok.cooked < 1.02 and sim.wok.flame_level > 0:
		t += 0.25
		mouse_to(c + Vector2(cos(t), sin(t)) * 45.0)
		await get_tree().process_frame
	button(c, false)
	await spot("plate")
	await spot("flame")
	await tap(KEY_Q)
	await wait(0.5)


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
			await click(plus[Books.goods_for(sim, label.ends_with("kirana")).find(item)].get_global_rect().get_center())
	var before := sim.stock.amount(order.keys()[0])
	await press("Buy for")
	await wait(0.2)
	expect(sim.stock.amount(order.keys()[0]) > before and main.running, "bought %s" % order)


func arrange() -> void:
	await tap(KEY_B)
	await wait(1.0)
	var cash := sim.cash
	await press("Buy something new")
	await press("Decoration")
	await press("Take it for")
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
	if main.hud.overlay_open():
		await tap(KEY_ENTER)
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


func black() -> void:
	await use(Vector2(1.15, 1.1), "Make tea", Vector2(0, -1))
	await wait(1.0)
	await spot("empty")
	await spot("water", 1.2)
	for i in 2:
		await spot("leaves")
	for i in 3:
		await spot("sugar")
	while sim.pot.flame_level < 3 and (sim.gas[0] > 0.0):
		await spot("flame")
	await until(func() -> bool: return sim.pot.strength >= 1.0 or sim.pot.flame_level == 0)
	if sim.pot.strength >= 1.0:
		await pour_cup()
	await tap(KEY_Q)
	await wait(0.5)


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
	while sim.pot.flame_level < 3 and sim.gas[0] > 0.0:
		await spot("flame")
	await until(func() -> bool: return sim.pot.is_boiling() or sim.pot.flame_level == 0)
	if sim.pot.flame_level == 0:
		await tap(KEY_Q)
		await swap()
		return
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


func swap() -> void:
	if sim.gas[0] <= 0.0 and sim.gas.size() > 1:
		await use(Vector2(Room.GAS_X, 1.1), "Change the gas cylinder", Vector2(0, -1))
		expect(sim.gas[0] > 0.0, "the gas cylinder is changed")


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
	await swap()
	for c: Customer in sim.customers:
		if c.state == Customer.State.ASKING or (c.state == Customer.State.WAITING and not c.greeted and talked < 3):
			var near: Vector2 = sim.layout.seats[c.seat].approach
			await walk(near)
			main.facing = (c.pos - near).normalized()
			await wait(0.05)
			var offer: String = main.hud._prompt.text
			if offer.ends_with("Answer %s" % c.display_name):
				await tap(KEY_E)
				await press("Write it")
				asked += 1
				return
			if offer.ends_with("Talk to %s" % c.display_name):
				await tap(KEY_E)
				talked += 1
	for c: Customer in sim.customers:
		if c.state != Customer.State.WAITING:
			continue
		if sim.helper.hired and sim.ready(c.order):
			continue
		if c.order == "chowmein" and not sim.ready("chowmein"):
			if sim.stock.amount("noodles") < 200.0 or (sim.chopped.size() < 2 and sim.stock.amount("vegetables") < 120.0):
				await shop(sim.layout.kirana_spot(), "Buy at the kirana", {"noodles": 1, "vegetables": 1})
			if sim.chopped.size() < 2:
				await chop(2)
			await fry()
			return
		if c.order == "black" and not sim.ready("black"):
			await black()
			return
		if not sim.ready(c.order):
			if c.order == "tea":
				if sim.pot.volume() > 0.2 and sim.pot.strength >= 0.9 and not sim.pot.is_black():
					await use(Vector2(1.15, 1.1), "Make tea", Vector2(0, -1))
					await wait(1.0)
					await pour_cup()
					await tap(KEY_Q)
					await wait(0.5)
					return
				if sim.stock.amount("milk") < 300.0:
					await shop(sim.layout.kirana_spot(), "Buy at the kirana", {"milk": 1})
				await brew()
			else:
				if sim.stock.portions(Stock.MOMO) < 10 and sim.raw_momo.size() < 10:
					await shop(sim.layout.kirana_spot(), "Buy at the kirana", {"chicken": 1, "vegetables": 1})
				await fold(10)
				await steam()
		if c.state != Customer.State.WAITING:
			return
		var side: Vector2 = {"tea": Vector2(1.85, 1.1), "black": Vector2(2.15, 1.1), "momo": Vector2(3.9, 1.1), "chowmein": Vector2(4.2, 1.1)}[c.order]
		if not sim.ready(c.order):
			return
		if await use(side, main.TAKE[c.order], Vector2(0, -1)):
			var near: Vector2 = sim.layout.seats[c.seat].approach
			await use(near, "Serve %s" % c.display_name, (c.pos - near).normalized())
			if not sim.held(0).is_empty():
				await tap(KEY_Q)
		return
	if sim.helper.hired:
		await wait(0.2)
		return
	for seat: int in sim.dirty_seats:
		var near: Vector2 = sim.layout.seats[seat].approach
		if await use(near, "Clear the table", (sim.layout.seats[seat].pos - near).normalized()):
			await use(Vector2(6.25, 1.1), "Wash up", Vector2(0, -1))
		return
	await wait(0.2)
