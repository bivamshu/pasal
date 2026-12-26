extends SceneTree
## Headless checks of the simulation: godot --headless --path . -s tests/run_tests.gd

var _failed := 0
var _count := 0


func _init() -> void:
	_test_tea()
	_test_momo()
	_test_paths()
	_test_service()
	_test_stock()
	_test_rent()
	_test_furniture()
	_test_save()
	for style: String in ["steady", "tea", "greedy", "sloppy"]:
		for seed_value in [11, 22]:
			_test_robot(style, seed_value)
	_test_leftovers()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
		print("FAIL  ", what)


## A shop with plenty on the shelf, for tests about something else.
func stocked(seed_value: int) -> GameSim:
	var sim := GameSim.new(seed_value)
	for item: String in Stock.ITEMS:
		sim.stock.add(item, 20, Stock.ITEMS[item].price, 1)
	return sim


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
	var sim := stocked(1)
	check(not sim.command(0, &"add_leaves").ok, "leaves need water first")
	brew(sim)
	var took := sim.clock
	check(took > 15.0 and took < 45.0, "tea takes a sensible time (%.1f s)" % took)
	check(sim.pot.judge().score > 0.88, "careful tea is excellent (%.2f)" % sim.pot.judge().score)
	for i in 5:
		pour(sim)
	check(sim.cups.size() == 5, "five cups poured (%d)" % sim.cups.size())
	check(sim.cups[4].score > 0.8, "the fifth cup is still good")

	var bad := stocked(1)
	brew(bad)
	bad.command(0, &"set_tea_flame", {"level": 3})
	var before := bad.pot.volume()
	run(bad, 12.0)
	check(bad.stats.boil_overs >= 1, "high flame boils over")
	check(bad.pot.volume() < before, "boiling over loses tea")
	check(bad.pot.flame_level == 0, "boiling over puts out the flame")

	for warm: bool in [true, false]:
		var kept := stocked(1)
		brew(kept)
		kept.command(0, &"set_tea_flame", {"level": 1 if warm else 0})
		run(kept, 100.0 if warm else 170.0)
		check((kept.pot.judge().score > 0.8) == warm, "tea keeps on a low flame, not on a cold stove (%.2f %s)" % [kept.pot.judge().score, kept.pot.judge().note])
		check(kept.pot.volume() > 0.8, "and does not boil over")

	var weak := TeaPot.new()
	weak.add_water(0.5)
	weak.add_milk(0.5)
	weak.leaves = 3
	weak.sugar = 6
	check(weak.judge().score < 0.45 and "watery" in weak.judge().note, "unbrewed tea is poor and says why")


func _test_momo() -> void:
	var sim := stocked(2)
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
	check(not l.is_walkable(l.objects[0].pos), "tables block")


func _test_service() -> void:
	var sim := stocked(3)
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


## Reported by the first player: nine momo left four stuck in the steamer for good.
func _test_leftovers() -> void:
	for first in range(1, 21):
		var sim := stocked(1)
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


func _test_stock() -> void:
	var s := Stock.new()
	s.add("milk", 1, 50.0, 1)
	s.add("milk", 1, 100.0, 2)
	var got := s.take("milk", 600.0)
	check(is_equal_approx(got.cost, 50.0 + 20.0), "the oldest batch is used first, at its own price")
	check(is_equal_approx(s.amount("milk"), 400.0), "the rest stays")
	check(is_equal_approx(s.take("milk", 900.0).qty, 400.0), "you cannot use more than there is")
	s.add("chicken", 1, 100.0, 3)
	check(s.days_left("chicken", 3, false) == 0, "chicken is for today only")
	check(s.days_left("chicken", 3, true) == 2, "a fridge adds two days")
	check(s.spoil(3, true).value == 0.0, "nothing spoils in the fridge today")
	var gone := s.spoil(3, false)
	check(gone.value == 100.0 and gone.names == ["chicken mince"], "without one, the chicken is thrown out")

	var sim := GameSim.new(4)
	check(not sim.can_fold().ok and "chicken" in sim.can_fold().why, "no chicken, no momo, and it says so")
	check(not sim.command(0, &"buy", {"items": {"chicken": 99}, "kirana": false}).ok, "you cannot overspend")
	check(sim.command(0, &"buy", {"items": {"chicken": 1, "vegetables": 1, "milk": 1}, "kirana": false}).ok, "the market sells")
	for i in 10:
		check(sim.command(0, &"fold", {"score": 0.9}).ok, "one pack of chicken makes ten momo")
	check(not sim.command(0, &"fold", {"score": 0.9}).ok, "and not eleven")
	sim.command(0, &"open_shop")
	check(not sim.command(0, &"buy", {"items": {"milk": 1}, "kirana": false}).ok, "the market closes when you open")
	var before := sim.cash
	check(sim.command(0, &"buy", {"items": {"milk": 1}, "kirana": true}).ok, "the kirana is always open")
	check(before - sim.cash > sim.prices.milk * 1.2, "and dearer")


func _ledger_ok(sim: GameSim) -> bool:
	var total := GameSim.START_CASH
	for e in sim.ledger:
		total += e.amount
	return absf(total - sim.cash) < 0.01


func _test_rent() -> void:
	var sim := GameSim.new(5)
	sim.cash = 0.0
	sim.ledger.append({"day": 1, "what": "test", "amount": -GameSim.START_CASH})
	for d in 14:
		sim.command(0, &"open_shop")
		run(sim, 900.0)
		check(sim.phase == GameSim.Phase.SUMMARY, "an idle day still ends (%d)" % sim.day)
		if sim.day == 7:
			check(sim.stats.rent == GameSim.RENT and sim.arrears > 0.0 and not sim.stats.evicted, "the first missed rent is a warning")
		if sim.day == 14:
			check(sim.stats.evicted, "the second loses the room")
		sim.command(0, &"next_day")
		check(sim.cash >= 180.0 or sim.stock.portions(Stock.TEA_POT) > 0, "there is always enough to start again")
	check(sim.arrears == 0.0 and sim.cash == GameSim.START_CASH, "a new room is a clean start")
	check(_ledger_ok(sim), "the ledger explains every rupee, even then")


func _test_furniture() -> void:
	var sim := GameSim.new(6)
	sim.cash = 20000.0
	var l := sim.layout
	check(l.problem("table", Vector2(3.5, 2.5), 0) != "", "no stacking tables")
	check(l.problem("fridge", Vector2(3.0, 0.9), 0) != "", "the counter stays free")
	check(l.problem("plant", Vector2(5.75, 4.75), 0) != "", "the door stays free")
	check(l.problem("rug", Vector2(3.5, 2.5), 0) == "", "a rug goes under a table")
	check(l.problem("photo", Vector2(2.5, 0), 1) != "", "not over the menu board")
	check(l.problem("photo", Vector2(1.0, 0), 1) == "", "but beside it")
	check(sim.command(0, &"place", {"kind": "long_table", "pos": Vector2(5.0, 3.0), "turn": 0}).ok, "a long table fits")
	check(l.seats.size() == 10, "and adds four seats")
	var id: int = l.objects[0].id
	check(sim.command(0, &"move", {"id": id, "pos": Vector2(1.25, 2.25), "turn": 1}).ok, "tables turn and move")
	check(sim.command(0, &"sell", {"id": id}).ok and l.seats.size() == 8, "and can be sold")
	check(l.comfort() == 0.0, "bare room")
	sim.command(0, &"place", {"kind": "photo", "pos": Vector2(1.0, 0), "turn": 1})
	var one := l.comfort()
	sim.command(0, &"place", {"kind": "photo", "pos": Vector2(4.0, 0), "turn": 1})
	check(one > 0.0 and l.comfort() - one < one, "the second photo pleases less than the first")
	# Random rooms: whatever the game accepts must leave every seat and station reachable.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var placed := 0
	for room in 12:
		var r := ShopLayout.new()
		for tries in 25:
			var kind: String = Furniture.KINDS.keys()[rng.randi() % 5]
			var spot := r.snap(kind, Vector2(rng.randf() * 7.0, rng.randf() * 5.0), rng.randi() % 4)
			if r.problem(kind, spot.pos, spot.turn) == "":
				r.place(kind, spot.pos, spot.turn)
				placed += 1
		check(r._blockage() == "", "random room %d works" % room)
		for s in r.seats:
			var path := r.find_path(ShopLayout.QUEUE_SPOT, s.approach)
			check(not path.is_empty() and path[-1].distance_to(s.approach) < 0.01, "a guest can walk to each seat")
	check(placed > 30, "random rooms really were furnished (%d)" % placed)


func _test_save() -> void:
	var sim := GameSim.new(7)
	_robot_day(sim, "steady")
	check(sim.can_save(), "the closing screen can be saved")
	var text := JSON.stringify(sim.to_data())
	var back := GameSim.new(8)
	check(back.from_data(JSON.parse_string(text)), "a save loads")
	check(JSON.stringify(back.to_data()) == JSON.stringify(sim.to_data()) or _same(back.to_data(), sim.to_data()), "and is the same shop")
	check(back.phase == GameSim.Phase.SUMMARY and back.day == 1, "on the same screen")
	back.command(0, &"next_day")
	back.command(0, &"place", {"kind": "plant", "pos": Vector2(0.5, 1.75), "turn": 0})
	_robot_day(back, "steady")
	check(back.day == 2 and back.phase == GameSim.Phase.SUMMARY and back.stats.served > 0, "a loaded shop plays on")
	check(_ledger_ok(back), "with an honest ledger")
	var fresh := GameSim.new(9)
	var cash := fresh.cash
	check(not fresh.from_data({"version": 1, "cash": 5}) and fresh.cash == cash, "a broken save is refused and harms nothing")
	check(not fresh.from_data({"version": 99}), "a save from the future is refused")


## Compares after a trip through JSON, where 1 and 1.0 are the same number.
func _same(a: Dictionary, b: Dictionary) -> bool:
	return JSON.parse_string(JSON.stringify(a)) == JSON.parse_string(JSON.stringify(b))


# --- Robot shopkeepers ------------------------------------------------------
# steady: buys for the expected crowd. tea: sells tea only. greedy: buys double. sloppy: slow and careless.

func _can_brew(sim: GameSim) -> bool:
	return sim.stock.has(Stock.TEA_POT)


func _shop_for(sim: GameSim, style: String) -> void:
	var guests := sim.expected_visitors()
	var pots := ceilf(guests * 0.55 / 5.0) + 1.0
	var momo := ceilf(guests * 0.5 / 2.0) * 10.0
	if style == "tea":
		momo = 0.0
		pots += 1.0
	elif style == "greedy":
		momo = momo * 2.0 + 10.0
		pots += 2.0
	var need := {"milk": pots * 300.0, "leaves": pots * 12.0, "sugar": pots * 60.0,
		"chicken": momo * 20.0, "flour": momo * 12.0, "vegetables": momo * 14.0}
	var order := {}
	var total := 0.0
	for item: String in ["milk", "leaves", "sugar", "chicken", "flour", "vegetables"]:
		var packs := ceili(maxf(need[item] - sim.stock.amount(item), 0.0) / Stock.ITEMS[item].pack)
		while packs > 0 and total + packs * sim.prices[item] > sim.cash:
			packs -= 1
		order[item] = packs
		total += packs * sim.prices[item]
	sim.command(0, &"buy", {"items": order, "kirana": false})


func _robot_day(sim: GameSim, style: String) -> void:
	_shop_for(sim, style)
	var score := 0.55 if style == "sloppy" else 0.85
	var want := mini(sim.expected_visitors() * 2, 20) if style != "tea" else 0
	while sim.raw_momo.size() < want and sim.can_fold().ok:
		sim.command(0, &"fold", {"score": score})
		run(sim, 3.5)
	if _can_brew(sim):
		brew(sim)
	sim.command(0, &"open_shop")
	var guard := 0
	while sim.phase == GameSim.Phase.OPEN and guard < 6000:
		guard += 1
		if style == "sloppy":
			run(sim, 4.0)
		_robot_step(sim)
	check(sim.phase == GameSim.Phase.SUMMARY, "robot day %d ends" % sim.day)
	check(sim.stats.served + sim.stats.lost == sim.stats.expected, "every customer is counted")


func _test_robot(style: String, seed_value: int) -> void:
	var sim := GameSim.new(seed_value)
	var line := "%-7s %d:" % [style, seed_value]
	var kept := 0.0
	for d in 14:
		_robot_day(sim, style)
		line += "  %d/%d %d" % [sim.stats.served, sim.stats.expected, sim.stats.profit]
		if d < 7:
			kept += sim.stats.profit
		if sim.days_to_rent() == 0:
			line += "  [rent %d of %d, cash %d]" % [sim.stats.rent_paid, sim.stats.rent, sim.cash]
			if style == "steady":
				check(sim.arrears == 0.0, "a steady shop pays its rent")
		if sim.stats.evicted:
			line += " EVICTED"
		sim.command(0, &"next_day")
	print(line, "  week 1 kept %d, name %.2f, loan %d" % [kept, sim.reputation, sim.loan])
	check(_ledger_ok(sim), "the ledger explains every rupee")


func _robot_step(sim: GameSim) -> void:
	var s := sim.steamer
	if s.doneness > 1.0 and not s.folds.is_empty():
		if s.lid:
			sim.command(0, &"toggle_lid")
		while s.folds.size() >= 5 and sim.plates.size() < 6:
			sim.command(0, &"plate_momo")
			if not sim.command(0, &"add_achar").ok:
				break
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
				if not _can_brew(sim):
					continue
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
	if sim.raw_momo.size() < 5 and sim.can_fold().ok:
		sim.command(0, &"fold", {"score": 0.85})
		run(sim, 3.5)
		return
	run(sim, 0.5)
