extends Node
## Stages moments of the game and saves pictures to shots/. Run: godot --path . tests/shots.tscn

var main: Node3D


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	Store.path = "user://test_shots.json"
	DirAccess.remove_absolute(Store.path)
	main = load("res://view/main.tscn").instantiate()
	add_child(main)
	await _shot("1_start")
	main._on_start(1.0)
	var sim: GameSim = main.sim
	main._market(false)
	await _shot("a_market")
	main._on_resume()
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 2, Stock.ITEMS[item].price, 1)
	sim._book("test", 9000.0)
	sim.command(0, &"place", {"kind": "fridge", "pos": Vector2(6.65, 2.0), "turn": 3})
	sim.command(0, &"place", {"kind": "plant", "pos": Vector2(0.25, 1.75), "turn": 0})
	sim.command(0, &"place", {"kind": "rug", "pos": Vector2(3.5, 2.5), "turn": 0})
	sim.command(0, &"place", {"kind": "photo", "pos": Vector2(1.1, 0), "turn": 1})
	sim.command(0, &"place", {"kind": "clock", "pos": Vector2(5.5, 0), "turn": 0})
	main._arrange()
	main.builder._take_new("long_table")
	main._mouse = main.cam.unproject_position(Vector3(5.2, 0, 3.0))
	await _shot("b_build")
	main.builder.stop()
	main.at = Vector2(8.7, 5.7)
	await _shot("c_kirana")
	main.at = Vector2(4.2, 1.5)
	sim.rng.seed = 5
	for i in 12:
		sim.command(0, &"fold", {"score": 0.9})
	main._enter("fold")
	main.station._next = 5
	await _shot("2_fold")
	main._leave()
	main._enter("steam")
	sim.command(0, &"toggle_lid")
	sim.command(0, &"load_steamer")
	sim.steamer.doneness = 1.1
	sim.steamer.temp = 98.0
	sim.command(0, &"plate_momo")
	await _shot("3_steam")
	sim.command(0, &"add_achar")
	main._leave()
	main._enter("tea")
	sim.pot.add_water(0.48)
	sim.pot.add_milk(0.48)
	sim.pot.leaves = 3
	sim.pot.sugar = 6
	sim.pot.temp = 96.0
	sim.pot.strength = 0.6
	sim.pot.flame_level = 3
	sim.pot.foam = 0.35
	sim.cup_fill = 0.6
	await _shot("4_tea")
	sim.pot.flame_level = 0
	sim.cups.append({"kind": "tea", "score": 0.9, "note": "", "fill": 1.0, "made": 0.0})
	main._leave()
	sim.command(0, &"open_shop")
	for i in 60 * 40:
		sim.tick(1.0 / 60.0)
	sim.dirty_seats[3] = "momo"
	sim.command(0, &"take_cup")
	main.at = Vector2(2.4, 1.5)
	main.facing = Vector2(-1, 1).normalized()
	await _shot("5_shop")
	main.cam.turn(1)
	await _shot("6_turned")
	for i in 60 * 600:
		if sim.phase == GameSim.Phase.SUMMARY:
			break
		sim.tick(1.0 / 60.0)
	await _shot("7_summary")
	for d in 6:
		sim.command(0, &"next_day")
		sim.command(0, &"open_shop")
		for i in 60 * 600:
			if sim.phase == GameSim.Phase.SUMMARY:
				break
			sim.tick(1.0 / 30.0)
	await _shot("d_week")
	main._on_next_day()
	main._open(func() -> void: Books.khata(main.hud, sim))
	await _shot("e_khata")
	get_tree().quit()


func _shot(title: String) -> void:
	await get_tree().create_timer(0.9).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % title)
