extends SceneTree
## Headless checks of the simulation: godot --headless --path . -s tests/run_tests.gd

var _failed := 0
var _count := 0


func _init() -> void:
	_test_tea()
	_test_momo()
	_test_paths()
	_test_service()
	for s in [11, 22, 33, 44, 55]:
		_test_robot(s)
	_test_leftovers()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
		print("FAIL  ", what)


func run(sim: GameSim, seconds: float) -> void:
	for i in int(seconds * 30.0):
		sim.tick(1.0 / 30.0)


func brew(sim: GameSim) -> void:
	sim.command(0, &"hold", {"what": "water"})
	run(sim, 1.6)
	sim.command(0, &"release")
	sim.command(0, &"hold", {"what": "milk"})
	run(sim, 1.7)
	sim.command(0, &"release")
	for i in 3:
		sim.command(0, &"add_leaves")
	for i in 6:
		sim.command(0, &"add_sugar")
	sim.command(0, &"set_tea_flame", {"level": 3})
	while not sim.pot.is_boiling():
		sim.tick(1.0 / 30.0)
	sim.command(0, &"set_tea_flame", {"level": 1})
	while sim.pot.strength < 1.0:
		sim.tick(1.0 / 30.0)
	sim.command(0, &"set_tea_flame", {"level": 0})


func pour(sim: GameSim) -> void:
	sim.command(0, &"hold", {"what": "pour"})
	run(sim, 1.45)
	sim.command(0, &"release")


func _test_tea() -> void:
	var sim := GameSim.new(1)
	check(not sim.command(0, &"add_leaves").ok, "leaves need water first")
	brew(sim)
	var took := sim.clock
	check(took > 15.0 and took < 45.0, "tea takes a sensible time (%.1f s)" % took)
	check(sim.pot.judge().score > 0.88, "careful tea is excellent (%.2f)" % sim.pot.judge().score)
	for i in 5:
		pour(sim)
	check(sim.cups.size() == 5, "five cups poured (%d)" % sim.cups.size())
	check(sim.cups[4].score > 0.8, "the fifth cup is still good")

	var bad := GameSim.new(1)
	brew(bad)
	bad.command(0, &"set_tea_flame", {"level": 3})
	var before := bad.pot.volume()
	run(bad, 12.0)
	check(bad.stats.boil_overs >= 1, "high flame boils over")
	check(bad.pot.volume() < before, "boiling over loses tea")
	check(bad.pot.flame_level == 0, "boiling over puts out the flame")

	var weak := TeaPot.new()
	weak.add_water(0.5)
	weak.add_milk(0.5)
	weak.leaves = 3
	weak.sugar = 6
	check(weak.judge().score < 0.45 and "watery" in weak.judge().note, "unbrewed tea is poor and says why")


func _test_momo() -> void:
	var sim := GameSim.new(2)
	for i in 5:
		sim.command(0, &"fold", {"score": 0.95})
	check(sim.raw_momo.size() == 5, "five folds make five momo")
	check(not sim.command(0, &"load_steamer").ok, "the lid must be lifted")
	sim.command(0, &"toggle_lid")
	check(sim.command(0, &"load_steamer").ok, "momo go in the steamer")
	sim.command(0, &"toggle_lid")
	sim.command(0, &"set_steam_flame", {"level": 3})
	while sim.steamer.doneness < 1.05:
		sim.tick(1.0 / 30.0)
	check(sim.clock < 50.0, "steaming takes a sensible time (%.1f s)" % sim.clock)
	sim.command(0, &"toggle_lid")
	check(sim.command(0, &"plate_momo").ok, "momo can be plated")
	check(sim.judge_item(sim.plates[0]).score < 0.8, "momo without achar is not good")
	sim.command(0, &"add_achar")
	check(sim.judge_item(sim.plates[0]).score > 0.88, "good momo with achar is excellent")
	var raw := Steamer.judge_plate(1.0, 0.8, 0.0, true, 0.0)
	check(raw.score < 0.6 and "raw" in raw.note, "raw momo is caught")
	for i in 12:
		sim.command(0, &"fold", {"score": 0.9})
	check(sim.fold_yield() == 2, "practice makes folding faster")


func _test_paths() -> void:
	var l := ShopLayout.new()
	for s in l.seats:
		check(not l.find_path(ShopLayout.QUEUE_SPOT, s.approach).is_empty(), "every seat can be reached")
		check(l.is_walkable(s.approach), "the spot beside each seat is free")
	check(not l.find_path(ShopLayout.QUEUE_SPOT, ShopLayout.STREET_OUT).is_empty(), "people can leave")
	check(not l.is_walkable(ShopLayout.TABLES[0]), "tables block")


func _test_service() -> void:
	var sim := GameSim.new(3)
	sim.command(0, &"open_shop")
	run(sim, 20.0)
	check(not sim.customers.is_empty(), "a customer arrives")
	var c := sim.customers[0]
	check(c.state == Customer.State.WAITING, "the first customer sits and orders")
	sim.hands[0] = {"kind": "momo", "fold": 1.0, "achar": true, "raw": 0.0, "torn": 0.0, "made": sim.clock}
	check(not sim.command(0, &"serve", {"customer": c.id}).ok, "the wrong dish is refused")
	sim.hands[0] = {"kind": "tea", "score": 0.95, "note": "", "fill": 1.0, "made": sim.clock}
	var cash := sim.cash
	check(sim.command(0, &"serve", {"customer": c.id}).ok, "the right dish is accepted")
	run(sim, 10.0)
	check(sim.cash >= cash + 30.0, "they pay")
	check(sim.dirty_seats.size() == 1, "they leave a dirty cup")
	var seat: int = sim.dirty_seats.keys()[0]
	check(sim.command(0, &"collect", {"seat": seat}).ok, "the cup can be cleared")
	check(sim.command(0, &"basin").ok, "and washed")
	run(sim, 400.0)
	check(sim.phase == GameSim.Phase.SUMMARY, "ignored customers leave and the day ends")
	check(sim.stats.lost == sim.stats.expected - 1, "everyone ignored is counted as lost")


## A competent player: one action at a time, with walking and handling delays.
## Reported by the first player: nine momo left four stuck in the steamer for good.
func _test_leftovers() -> void:
	for first in range(1, 21):
		var sim := GameSim.new(1)
		for batch: int in [first, 7]:
			for i in batch:
				sim.raw_momo.append(0.9)
			if sim.steamer.lid:
				sim.command(0, &"toggle_lid")
			check(sim.command(0, &"load_steamer").ok, "%d momo: the next batch goes in" % first)
			check(not sim.command(0, &"plate_momo").ok, "raw momo stay in the steamer")
			sim.steamer.doneness = 1.1
			while not sim.steamer.folds.is_empty():
				if not sim.command(0, &"plate_momo").ok:
					check(false, "%d momo: the steamer empties" % first)
					break
			sim.tick(0.1)
		check(sim.plates.size() * 5 + sim.part_plate.size() == first + 7, "%d momo: none lost" % first)
		check(sim.plates[0].raw == 0.0 and absf(sim.plates[0].fold - 0.9) < 0.01, "a topped-up plate is judged fairly")


func _test_robot(seed_value: int) -> void:
	var sim := GameSim.new(seed_value)
	var line := "seed %d:" % seed_value
	for d in 4:
		while sim.raw_momo.size() < 10:
			sim.command(0, &"fold", {"score": 0.85})
			run(sim, 3.5)
		brew(sim)
		sim.command(0, &"open_shop")
		var guard := 0
		while sim.phase == GameSim.Phase.OPEN and guard < 4000:
			guard += 1
			_robot_step(sim)
		check(sim.phase == GameSim.Phase.SUMMARY, "robot day %d ends" % sim.day)
		line += "  day %d served %d/%d profit %d" % [sim.day, sim.stats.served, sim.stats.expected, sim.stats.profit]
		check(sim.stats.served + sim.stats.lost == sim.stats.expected, "every customer is counted")
		sim.command(0, &"next_day")
	print(line, "  reputation %.2f" % sim.reputation)
	check(sim.cash > 500.0, "a competent player makes money")


func _robot_step(sim: GameSim) -> void:
	var s := sim.steamer
	if s.doneness > 1.0 and not s.folds.is_empty():
		if s.lid:
			sim.command(0, &"toggle_lid")
		while s.folds.size() >= 5 and sim.plates.size() < 6:
			sim.command(0, &"plate_momo")
			sim.command(0, &"add_achar")
		s.folds.clear()
		sim.command(0, &"set_steam_flame", {"level": 0})
		run(sim, 4.0)
		return
	for c in sim.customers:
		if c.state != Customer.State.WAITING:
			continue
		var shelf := sim.cups if c.order == "tea" else sim.plates
		if not shelf.is_empty():
			sim.command(0, &"take_cup" if c.order == "tea" else &"take_plate")
			run(sim, 3.0)
			if not sim.command(0, &"serve", {"customer": c.id}).ok:
				sim.command(0, &"put_back")
			return
		if c.order == "tea":
			if sim.pot.volume() < 0.15:
				sim.pot.empty()
				brew(sim)
			pour(sim)
			return
	if not sim.dirty_seats.is_empty():
		sim.command(0, &"collect", {"seat": sim.dirty_seats.keys()[0]})
		run(sim, 3.0)
		sim.command(0, &"basin")
		return
	if s.folds.is_empty() and sim.raw_momo.size() >= 5 and sim.plates.is_empty():
		if not s.lid:
			sim.command(0, &"toggle_lid")
		sim.command(0, &"toggle_lid")
		sim.command(0, &"load_steamer")
		sim.command(0, &"toggle_lid")
		sim.command(0, &"set_steam_flame", {"level": 3})
		run(sim, 3.0)
		return
	if sim.raw_momo.size() < 5:
		sim.command(0, &"fold", {"score": 0.85})
		run(sim, 3.5)
		return
	run(sim, 0.5)
