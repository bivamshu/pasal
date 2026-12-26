extends Node
## Stages moments of the game and saves pictures to shots/. Run: godot --path . tests/shots.tscn

var main: Node3D


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	Store.path = "user://test_shots.json"
	DirAccess.remove_absolute(Store.path)
	main = load("res://view/main.tscn").instantiate()
	add_child(main)
	await _shot("01_start")
	main._on_start(1.0)
	var sim: GameSim = main.sim
	await _shot("02_day1")
	main._market(false)
	await _shot("03_market1")
	main._on_resume()
	sim.day = 9
	sim._teach()
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 3, Stock.ITEMS[item].price, 9)
	sim._book("test", 9000.0)
	sim.command(0, &"equip", {"what": "wok"})
	sim.command(0, &"place", {"kind": "fridge", "pos": Vector2(0.3, 3.3), "turn": 1})
	sim.command(0, &"place", {"kind": "plant", "pos": Vector2(0.25, 1.75), "turn": 0})
	sim.command(0, &"place", {"kind": "rug", "pos": Vector2(3.5, 2.5), "turn": 0})
	sim.command(0, &"place", {"kind": "clock", "pos": Vector2(4.6, 0), "turn": 0})
	sim.command(0, &"buy", {"items": {"gas": 1}, "kirana": false})
	sim.command(0, &"hire", {"yes": true})
	sim.command(0, &"set_special", {"dish": "chowmein"})
	main._market(false)
	await _shot("04_market9")
	main._menu_board()
	await _shot("05_menu")
	sim.regulars.deepak.merge({"visits": 3, "debt": 150.0, "trust": 0.7}, true)
	sim.regulars.krishna.merge({"visits": 8, "trust": 0.8}, true)
	main._open(func() -> void: Books.khata(main.hud, sim, "People"))
	await _shot("06_people")
	main._open(func() -> void: Books.khata(main.hud, sim, "Money"))
	await _shot("07_money")
	Books.morning(main.hud, sim, ["momo"])
	await _shot("08_news")
	main._on_resume()
	for i in 12:
		sim.command(0, &"fold", {"score": 0.9})
	main._enter("chop")
	await get_tree().create_timer(0.6).timeout
	main.station.press("")
	await get_tree().create_timer(1.2).timeout
	await _shot("09_chop", 0.05)
	main._leave()
	for i in 3:
		sim.command(0, &"chop", {"score": 0.9})
	main._enter("wok")
	sim.wok.temp = 200.0
	sim.command(0, &"wok_flame", {"level": 3})
	for w: String in ["oil", "vegetables", "noodles", "vegetables", "noodles", "sauce"]:
		sim.command(0, &"wok_add", {"what": w})
	sim.wok.cooked = 0.5
	await _shot("10_wok")
	sim.command(0, &"wok_plate")
	sim.command(0, &"wok_flame", {"level": 0})
	main._leave()
	main._enter("steam")
	sim.command(0, &"toggle_lid")
	sim.command(0, &"load_steamer")
	sim.steamer.doneness = 1.1
	sim.command(0, &"plate_momo")
	sim.command(0, &"add_achar")
	await _shot("11_steam")
	main._leave()
	for i in 2:
		sim.cups.append({"kind": ["tea", "black"][i], "score": 0.9, "note": "", "fill": 1.0, "made": 0.0})
	sim.command(0, &"open_shop")
	for i in 60 * 45:
		sim.tick(1.0 / 60.0)
	for c in sim.customers:
		if c.regular != "" or c.id % 2 == 0:
			sim.command(0, &"greet", {"customer": c.id})
	main.at = Vector2(2.4, 1.5)
	await _shot("12_shop")
	main.cam.turn(1)
	await _shot("13_turned")
	main.cam.turn(1)
	await _shot("14_turned2")
	main.cam.turn(1)
	await _shot("15_turned3")
	main.cam.turn(1)
	main.at = Vector2(8.7, 5.7)
	sim.day = 20
	await _shot("16_festival")
	var c := Customer.new()
	c.regular = "deepak"
	c.display_name = "Deepak dai"
	c.price = 180.0
	main._open(func() -> void: Books.credit(main.hud, sim, c))
	await _shot("17_credit")
	sim.day = 21
	main._on_resume()
	for i in 30 * 900:
		if sim.phase == GameSim.Phase.SUMMARY:
			break
		sim.tick(1.0 / 30.0)
	await _shot("18_summary")
	Books.ending(main.hud, sim)
	await _shot("19_ending")
	get_tree().quit()


func _shot(title: String, pause := 0.8) -> void:
	await get_tree().create_timer(pause).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % title)
