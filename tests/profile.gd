extends Node
## Times the parts of one frame in the biggest shop. Run: godot --headless --path . tests/profile.tscn (needs shots/bar.json)


func _ready() -> void:
	Store.path = "user://test_profile.json"
	var main: Node3D = load("res://view/main.tscn").instantiate()
	add_child(main)
	var sim: GameSim = main.sim
	main._on_continue(JSON.parse_string(FileAccess.get_file_as_string("res://shots/bar.json")))
	main._on_resume()
	sim.command(0, &"open_shop")
	for i in 1500:
		sim.tick(1.0 / 30.0)
	await get_tree().process_frame
	await get_tree().process_frame
	print(sim.customers.size(), " guests")
	if DisplayServer.get_name() != "headless":
		main.at = Vector2(4.0, 4.0)
		main.cam.zoom = 8.0
		await _count(main, "everything")
		for part: Array in [["furniture", main.room._merged], ["walls", main.room._shell], ["houses", main.room._around], ["shelf", main.room._goods]] + main.stations.values().map(func(s: Station) -> Array: return [s.title, s]):
			part[1].visible = false
			await _count(main, "without " + part[0])
		for a: Actor in main._people.values() + main._crew.values():
			a.scale = Vector3.ONE * 0.001
			a.position.y = -90.0
		get_tree().quit()
		return
	var parts := {
		"whole frame": func() -> void: main._process(0.016),
		"sim.tick": func() -> void: sim.tick(0.016),
		"people": func() -> void: main._show_people(0.016),
		"stations": func() -> void:
			for s: Station in main.stations.values():
				s.show_state(0.016),
		"menu text": func() -> void: main.room.show_menu(sim),
		"stock": func() -> void: main.room.show_stock(sim.stock),
		"tv and pool": func() -> void: main.room.play(sim, 0.016),
		"choices": func() -> void: main._best_choice(Vector2(600, 300)),
		"style title": func() -> void: PlaceStyle.title(sim),
		"shelves": func() -> void: main._show_shelves(),
		"offered": func() -> void: sim.offered(),
	}
	for name: String in parts:
		var t := Time.get_ticks_usec()
		for i in 200:
			parts[name].call()
		print("%-12s %6.0f us" % [name, (Time.get_ticks_usec() - t) / 200.0])
	get_tree().quit()


func _count(main: Node3D, what: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	print("%-28s %d draw calls" % [what, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
