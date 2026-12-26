extends SceneTree
## Writes shots/late.json: a furnished day 9 shop with everything bought, for the browser checks.


func _init() -> void:
	var sim := GameSim.new(5)
	sim.day = 9
	sim._teach()
	sim._drift_prices()
	sim._book("test", 9000.0)
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 3, Stock.ITEMS[item].price, 9)
	sim.command(0, &"equip", {"what": "wok"})
	for f: Array in [["fridge", Vector2(0.3, 3.3), 1], ["plant", Vector2(0.25, 1.75), 0], ["rug", Vector2(3.5, 2.5), 0], ["clock", Vector2(4.6, 0), 0], ["photo", Vector2(1.1, 0), 0]]:
		print(f[0], " ", sim.command(0, &"place", {"kind": f[0], "pos": f[1], "turn": f[2]}))
	sim.command(0, &"hire", {"yes": true})
	sim.command(0, &"set_special", {"dish": "chowmein"})
	DirAccess.make_dir_absolute("res://shots")
	var out := FileAccess.open("res://shots/late.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(sim.to_data()))
	out.close()
	_big()
	quit()


## shots/bar.json: both rooms bought, a full bar, everyone hired. The heaviest shop there is.
func _big() -> void:
	var sim := GameSim.new(6)
	sim.day = 12
	sim._teach()
	sim._drift_prices()
	sim._book("test", 200000.0)
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 12, Stock.ITEMS[item].price, 12)
	for side: String in ["left", "right"]:
		sim.command(0, &"expand", {"side": side})
	sim.command(0, &"equip", {"what": "licence"})
	for dish: String in ["coffee", "latte", "cake", "samosa", "sekuwa", "beer", "cocktail", "soda"]:
		sim.command(0, &"learn", {"dish": dish})
	for part: Array in [["floor", "checker"], ["low", "charcoal"], ["high", "night"], ["counter", "panel"], ["top", "black_stone"]]:
		sim.command(0, &"finish", {"part": part[0], "id": part[1]})
	for f: Array in [["bar", 9.0, 0.5, 0], ["pool_table", 10.0, 3.1, 0], ["tv", 10.7, 0, 0], ["neon", 8.6, 0, 0], ["high_table", 12.0, 1.2, 0], ["high_table", 7.6, 4.3, 0], ["speaker", 12.6, 4.6, 0], ["coffee_machine", -2.0, 0.5, 0], ["display", -4.2, 0.5, 0], ["sofa", -4.75, 2.75, 0], ["cafe_table", -2.0, 2.25, 0], ["cafe_table", -2.0, 4.0, 0], ["bookshelf", -0.6, 0.3, 0], ["big_plant", -5.5, 0.5, 0], ["lamp", -5.6, 4.6, 0], ["painting", -3.0, 0, 0], ["lights", -4.75, 0, 0]]:
		var r := sim.command(0, &"place", {"kind": f[0], "pos": Vector2(f[1], f[2]), "turn": f[3]})
		if not r.ok:
			print(f[0], ": ", r.why)
	for who in 3:
		sim.command(0, &"hire", {"yes": true, "who": who})
	var out := FileAccess.open("res://shots/bar.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(sim.to_data()))
	out.close()
