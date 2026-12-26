extends Node
## Pictures of what a shop can become. Run: godot --path . tests/shots_places.tscn -- <cafe|bhatti|bar|sheets|festivals>

var main: Node3D
var sim: GameSim


func _ready() -> void:
	var what: String = OS.get_cmdline_user_args()[0]
	Store.path = "user://test_shots_%s.json" % what
	DirAccess.remove_absolute(Store.path)
	main = load("res://view/main.tscn").instantiate()
	add_child(main)
	sim = main.sim
	main._on_start(1.0)
	sim.day = 12
	sim._teach()
	sim._book("test", 200000.0)
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 3, Stock.ITEMS[item].price, 12)
	match what:
		"sheets":
			await sheets()
		"festivals":
			await festivals()
		"smoke":
			await smoke()
		_:
			await shop(what)
	get_tree().quit()


const PLANS := {
	"cafe": {"side": "left", "look": {"floor": "wood", "low": "white", "high": "stripes", "counter": "panel", "top": "white_marble", "sign": "charcoal"}, "sign": "Himal Coffee",
		"learn": ["coffee", "latte", "cake", "samosa"], "put": [["coffee_machine", -2.0, 0.5, 0, 0], ["display", -4.2, 0.5, 0, 0], ["sofa", -4.75, 2.75, 0, 0], ["cafe_table", -2.0, 2.25, 0, 0], ["cafe_table", -2.0, 4.0, 0, 6], ["bookshelf", -0.6, 0.3, 0, 0], ["big_plant", -5.5, 0.5, 0, 0], ["lamp", -5.6, 4.6, 0, 0], ["rug", -4.75, 2.75, 1, 0], ["painting", -3.0, 0, 0, 0], ["lights", -4.75, 0, 0, 0], ["speaker", -0.5, 4.5, 2, 0]]},
	"bhatti": {"side": "left", "look": {"floor": "flagstone", "low": "brick", "high": "wine", "counter": "brick", "top": "oak", "sign": "panel"}, "sign": "Dai ko Bhatti",
		"learn": ["sekuwa", "raksi", "beer"], "put": [["grill", -2.0, 0.5, 0, 0], ["bar", -4.4, 0.5, 0, 0], ["bench_table", -4.7, 2.75, 0, 0], ["bench_table", -2.2, 2.9, 0, 0], ["barrel", -0.6, 0.5, 0, 0], ["barrel", -5.5, 4.5, 0, 0], ["madal", -3.1, 0, 0, 0], ["screen", -0.4, 3.0, 1, 0]]},
	"bar": {"side": "right", "look": {"floor": "checker", "low": "charcoal", "high": "night", "counter": "panel", "top": "black_stone", "sign": "night"}, "sign": "Neon Nights",
		"learn": ["beer", "cocktail", "soda"], "put": [["bar", 9.0, 0.5, 0, 0], ["pool_table", 10.0, 3.1, 0, 0], ["tv", 10.7, 0, 0, 0], ["neon", 8.6, 0, 0, 0], ["high_table", 12.0, 1.2, 0, 0], ["high_table", 7.6, 4.3, 0, 5], ["speaker", 12.6, 4.6, 0, 0], ["lights", 12.0, 0, 0, 0]]},
}


func shop(what: String) -> void:
	var plan: Dictionary = PLANS[what]
	sim.command(0, &"expand", {"side": plan.side})
	sim.command(0, &"equip", {"what": "licence"})
	for part: String in plan.look:
		sim.command(0, &"finish", {"part": part, "id": plan.look[part]})
	sim.command(0, &"rename", {"text": plan.sign})
	for dish: String in plan.learn:
		sim.command(0, &"learn", {"dish": dish})
	for p: Array in plan.put:
		var r := sim.command(0, &"place", {"kind": p[0], "pos": Vector2(p[1], p[2]), "turn": p[3], "color": p[4]})
		if not r.ok:
			print(p[0], ": ", r.why)
	for who in 3:
		sim.command(0, &"hire", {"yes": true, "who": who})
	sim.command(0, &"smoking", {"rule": "inside"})
	print(what, " becomes ", PlaceStyle.title(sim), " ", PlaceStyle.points(sim))
	main.at = Vector2(-1.0 if plan.side == "left" else 8.0, 1.9)
	main.cam.zoom = 8.0
	await _shot(what + "_1_empty")
	for i in 3:
		main.cam.turn(1)
		await _shot("%s_1_turn%d" % [what, i])
	main.cam.turn(1)
	match what:
		"cafe":
			main._enter("coffee")
			sim.command(0, &"coffee_hold", {"what": "shot"})
			sim.command(0, &"coffee_release")
			sim.coffee.shot = 0.7
			sim.command(0, &"coffee_hold", {"what": "milk"})
			await _shot("cafe_2_machine")
			sim.command(0, &"coffee_release")
		"bhatti":
			main._enter("grill")
			sim.command(0, &"grill_put")
			sim.command(0, &"grill_put")
			for i in 3:
				sim.grill.skewers[i].merge({"a": 1.0, "down": "b"}, true)
			await _shot("bhatti_2_grill")
		"bar":
			main._enter("bar")
			sim.command(0, &"bar_hold", {"kind": "beer"})
			await _shot("bar_2_pour")
	main._leave()
	sim.command(0, &"bar_release")
	sim.grill.skewers.clear()
	# Everyone gets what they ask for, so that people stay, smoke, play and cheer.
	sim.command(0, &"open_shop")
	var seen := {}
	for i in 60 * 400:
		sim.tick(1.0 / 30.0)
		for kind: String in sim.offered():
			if not sim.ready(kind):
				sim._shelf_of(kind).append({"kind": kind, "score": 0.95, "note": "", "fill": 1.0, "made": sim.clock, "fold": 1.0, "raw": 0.0, "torn": 0.0, "achar": true})
		var busy: int = sim.customers.filter(func(c: Customer) -> bool: return c.is_seated()).size()
		var now := ""
		if sim.customers.any(func(c: Customer) -> bool: return c.state == Customer.State.SMOKING and c.timer < 8.0) and busy > 3:
			now = "smoking"
		if what == "bar" and sim.customers.any(func(c: Customer) -> bool: return c.state == Customer.State.PLAYING and c.timer < 18.0) and busy > 2:
			now = "pool"
		if what == "bar" and sim.customers.any(func(c: Customer) -> bool: return c.cheer > 2.3) and busy > 3:
			now = "goal"
		if now != "" and not seen.has(now):
			seen[now] = true
			main.hud._floats.clear()
			await _shot("%s_3_%s" % [what, now], 1.3 if now != "goal" else 0.6)
		if sim.phase != GameSim.Phase.OPEN:
			break


func sheets() -> void:
	sim.command(0, &"learn", {"dish": "latte"})
	for o: Array in [["seats", "sofa"], ["work", "coffee_machine"], ["fun", "pool_table"], ["decor", "neon"], ["rooms", ""], ["recipes", "cocktail"], ["paint", "floor"], ["paint", "sign"]]:
		main._open(func() -> void: Bazaar.open(main.hud, sim, o[0], o[1]))
		await _shot("sheet_%s_%s" % [o[0], o[1]])
	for kind: String in ["bar", "coffee_machine", "grill", "display"]:
		for x in range(6, 60):
			if sim.layout.count(kind) == 0:
				sim.command(0, &"expand", {"side": "left"})
				sim.command(0, &"place", {"kind": kind, "pos": Vector2(-x / 8.0, 0.5), "turn": 0})
	sim.command(0, &"equip", {"what": "licence"})
	sim.command(0, &"equip", {"what": "wok"})
	for dish: String in Dishes.ALL:
		sim.command(0, &"learn", {"dish": dish})
	main._market(false)
	await _shot("sheet_market")
	main._menu_board()
	await _shot("sheet_menu")
	main._open(func() -> void: Books.khata(main.hud, sim, "People"))
	await _shot("sheet_people")
	Books.morning(main.hud, sim, [])
	main._on_resume()
	main.at = Vector2(-5.0, 2.6)
	main.cam.zoom = 5.0
	await _shot("menu_wall")
	main._arrange()
	await _shot("build_mode")


## Two people smoking at a table and two on the pavement, close up, at three moments.
func smoke() -> void:
	sim.command(0, &"open_shop")
	sim.to_arrive = 0
	for i in 4:
		var c := Customer.new()
		c.id = 900 + i
		c.look = i
		c.group = ["worker", "elder", "office", "worker"][i]
		c.timer = 999.0
		c.satisfaction = 0.8
		if i < 2:
			c.seat = i
			c.pos = sim.layout.seats[i].pos
			c.facing = (sim.layout.seats[i].table - c.pos).normalized()
			c.state = Customer.State.SMOKING
		else:
			c.pos = Vector2(1.6 + i * 0.55, 5.5)
			c.state = Customer.State.SMOKING_OUT
		sim.customers.append(c)
	for where: Vector2 in [Vector2(1.6, 3.2), Vector2(3.4, 6.2)]:
		main.at = where
		main.cam.zoom = 4.0
		for i in 3:
			await _shot("smoke_%d_%d" % [int(where.y), i], 1.0)


func festivals() -> void:
	main.at = Vector2(4.0, 6.0)
	main.cam.zoom = 9.0
	for day: int in [9, 20, 28, 35, 44, 51]:
		sim.day = day
		await _shot("fest_" + Calendar.festival_name(day))


func _shot(title: String, pause := 0.7) -> void:
	await get_tree().create_timer(pause).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % title)
