extends SceneTree
## Headless checks of the simulation: godot --headless --path . -s tests/run_tests.gd

var _failed := 0
var _step := 1.0 / 30.0
var _count := 0


## With no argument, runs the checks; "rules:1" and "rules:2" run half each. With robot styles after --, plays those instead.
func _init() -> void:
	var styles := OS.get_cmdline_user_args()
	if styles.is_empty() or styles[0].begins_with("rules"):
		var half := 0 if styles.is_empty() else int(styles[0].get_slice(":", 1))
		styles.clear()
		var second := [_test_catalogue, _test_company, _test_save, _test_furniture]
		for test: Callable in [_test_tea, _test_black_tea, _test_momo, _test_leftovers, _test_chowmein, _test_paths, _test_service, _test_stock,
				_test_menu, _test_new_saves, _test_catalogue, _test_recipes, _test_places, _test_company, _test_festivals, _test_gas, _test_regulars, _test_helper, _test_rent, _test_furniture, _test_save]:
			if half == 0 or (half == 2) == (test in second):
				test.call()
	for style in styles:
		_step = 1.0 / 15.0
		_test_robot(style.get_slice(":", 0), int(style.get_slice(":", 1)))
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
	teach(sim, ["tea", "momo"])
	return sim


func teach(sim: GameSim, dishes: Array) -> void:
	for dish: String in dishes:
		sim.menu[dish] = {"on": true, "price": float(Dishes.ALL[dish].price)}


func run(sim: GameSim, seconds: float) -> void:
	for i in int(seconds / _step + 0.01):
		sim.tick(_step)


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
	heat(sim, 3, func() -> bool: return sim.pot.is_boiling())
	heat(sim, 1, func() -> bool: return sim.pot.strength >= 1.0)
	sim.command(0, &"set_tea_flame", {"level": 1})


## Keeps the tea on this flame until done, changing the cylinder if it must. Gives up when there is no gas.
func heat(sim: GameSim, level: int, done: Callable) -> void:
	sim.command(0, &"set_tea_flame", {"level": level})
	for i in 3000:
		if done.call():
			return
		if sim.pot.flame_level == 0:
			sim.command(0, &"swap_gas")
			if not sim.command(0, &"set_tea_flame", {"level": level}).ok:
				return
		sim.tick(_step)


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
		sim.tick(_step)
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
	check(not l.find_path(ShopLayout.QUEUE_SPOT, l.street_out()).is_empty(), "people can leave")
	check(not l.is_walkable(l.objects[0].pos), "tables block")


func _test_service() -> void:
	var sim := stocked(3)
	sim.command(0, &"open_shop")
	run(sim, 20.0)
	check(not sim.customers.is_empty(), "a customer arrives")
	var c := sim.customers[0]
	check(c.state == Customer.State.WAITING, "the first customer sits and orders")
	sim.hands[0] = {"kind": "momo", "fold": 1.0, "achar": true, "raw": 0.0, "torn": 0.0, "made": sim.clock}
	c.order = "tea"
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
	teach(sim, ["momo"])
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
		for i in 27000:
			if sim.phase != GameSim.Phase.OPEN:
				break
			sim.tick(_step)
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
			var kind: String = Furniture.KINDS.keys()[rng.randi() % Furniture.KINDS.size()]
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
	_robot_day(sim, "momo")
	check(sim.can_save(), "the closing screen can be saved")
	var text := JSON.stringify(sim.to_data())
	var back := GameSim.new(8)
	check(back.from_data(JSON.parse_string(text)), "a save loads")
	check(JSON.stringify(back.to_data()) == JSON.stringify(sim.to_data()) or _same(back.to_data(), sim.to_data()), "and is the same shop")
	check(back.phase == GameSim.Phase.SUMMARY and back.day == 1, "on the same screen")
	back.command(0, &"next_day")
	back.command(0, &"place", {"kind": "plant", "pos": Vector2(0.5, 1.75), "turn": 0})
	_robot_day(back, "momo")
	check(back.day == 2 and back.phase == GameSim.Phase.SUMMARY and back.stats.served > 0, "a loaded shop plays on")
	check(_ledger_ok(back), "with an honest ledger")
	var fresh := GameSim.new(9)
	var cash := fresh.cash
	check(not fresh.from_data({"version": GameSim.SAVE_VERSION, "cash": 5}) and fresh.cash == cash, "a broken save is refused and harms nothing")
	check(not fresh.from_data({"version": 99}), "a save from the future is refused")


## Compares after a trip through JSON, where 1 and 1.0 are the same number.
func _same(a: Dictionary, b: Dictionary) -> bool:
	return JSON.parse_string(JSON.stringify(a)) == JSON.parse_string(JSON.stringify(b))


func _test_new_saves() -> void:
	var sim := stocked(9)
	sim.day = 9
	sim.cash = 9000.0
	sim.command(0, &"equip", {"what": "wok"})
	sim.command(0, &"hire", {"yes": true})
	sim.command(0, &"set_menu", {"dish": "momo", "on": false, "price": 200.0})
	sim.command(0, &"set_special", {"dish": "chowmein"})
	sim.command(0, &"repay", {"amount": 1000.0})
	sim.gas = [321.0, 1500.0]
	sim.regulars.deepak.debt = 180.0
	var text := JSON.stringify(sim.to_data())
	var back := GameSim.new(1)
	check(back.from_data(JSON.parse_string(text)), "a day 9 shop loads")
	var again: Dictionary = JSON.parse_string(JSON.stringify(back.to_data()))
	var first: Dictionary = JSON.parse_string(text)
	for k: String in first:
		check(first[k] == again[k], "%s survives saving (%s, %s)" % [k, str(first[k]).left(90), str(again[k]).left(90)])
	check(back.layout.wok_counter and back.helper.hired and back.offered() == sim.offered(), "with counter, helper and menu")
	# A shop saved by the first version of the game has none of this.
	var old: Dictionary = JSON.parse_string(text)
	old.version = 1
	old.loan = 500.0
	for k: String in ["menu", "special", "gas", "equipment", "regulars", "chopped", "ending", "_wages_due", "helper"]:
		old.erase(k)
	old.layout.erase("wok")
	var moved := GameSim.new(2)
	check(moved.from_data(old), "a save from the first version still opens")
	# And one from the second, which knew nothing of rooms, paint, waiters or licences.
	var second := GameSim.new(8).to_data()
	second.version = 2
	for k: String in ["owned", "smoking", "waiters"]:
		second.erase(k)
	for k: String in ["fun", "smoke"]:
		second.stats.erase(k)
	for k: String in ["x0", "x1", "look", "sign"]:
		second.layout.erase(k)
	second.layout.objects = second.layout.objects.map(func(o: Array) -> Array: return o.slice(0, 5))
	var later := GameSim.new(1)
	check(later.from_data(JSON.parse_string(JSON.stringify(second))), "a save from the second version opens too")
	check(later.layout.look == Finishes.fresh() and later.layout.rooms() == 0 and later.loan == second.loan and later.stats.has("fun"), "as a plain shop, with the same loan")
	check(moved.loan == 5500.0 and moved.offered().has("momo") and moved.gas[0] > 0.0, "and gets a menu, gas and the family loan")
	check(moved.command(0, &"open_shop").ok, "and can be played")


## A rich shop on day 10, with room to put things.
func rich(seed_value: int) -> GameSim:
	var sim := stocked(seed_value)
	sim.day = 10
	sim._book("test", 250000.0)
	return sim


## Puts a piece wherever it first fits. Returns false if it fits nowhere.
func put(sim: GameSim, kind: String) -> bool:
	for turn in ([1, 0, 2, 3] if not Furniture.is_wall(kind) else [0, 1, 2, 3]):
		for y in range(2, 40):
			for x in range(floori(sim.layout.x0 * 8.0) + 2, floori(sim.layout.x1 * 8.0)):
				var p := Vector2(x, y) / 8.0
				if Furniture.is_wall(kind) and y > 2:
					break
				if sim.layout.problem(kind, p, turn) == "":
					return sim.command(0, &"place", {"kind": kind, "pos": p, "turn": turn}).ok
	return false


func _test_catalogue() -> void:
	var sim := rich(3)
	check(sim.command(0, &"expand", {"side": "left"}).ok and sim.command(0, &"expand", {"side": "right"}).ok, "both neighbours can be bought")
	check(not sim.command(0, &"expand", {"side": "left"}).ok, "but only once")
	check(sim.rent() == GameSim.RENT + 1400.0, "and the rent follows")
	check(sim.layout.bounds().size.x == 19.0 and sim.layout._blockage() == "", "one big room, all of it reachable")
	for kind: String in Furniture.KINDS:
		check(put(sim, kind), "%s can be bought and placed" % kind)
	check(not sim.layout.find_path(ShopLayout.QUEUE_SPOT, Vector2(-4, 3)).is_empty(), "guests can walk into the left room")
	check(not sim.command(0, &"place", {"kind": "tv", "pos": Vector2(1, 0), "turn": 3}).ok, "one television is enough")
	var o: Dictionary = sim.layout.objects[0]
	check(sim.command(0, &"recolor", {"id": o.id, "color": 3}).ok and o.color == 3, "furniture can be repainted")
	for part: String in Finishes.PARTS:
		for id: String in Finishes.PARTS[part].from:
			check(sim.command(0, &"finish", {"part": part, "id": id}).ok, "%s in %s" % [part, id])
	var cash := sim.cash
	sim.command(0, &"finish", {"part": "floor", "id": "marble"})
	check(sim.cash == cash, "a finish is paid for once")
	check(sim.command(0, &"rename", {"text": "Didi ko Chiya"}).ok and sim.layout.sign_text == "Didi ko Chiya", "the sign can be rewritten")
	var back := GameSim.new(1)
	check(back.from_data(JSON.parse_string(JSON.stringify(sim.to_data()))), "it all saves")
	check(back.layout.look == sim.layout.look and back.layout.objects.size() == sim.layout.objects.size() and back.layout.x1 == 13.0 and back.layout.sign_text == "Didi ko Chiya", "and comes back")


func _test_recipes() -> void:
	var sim := rich(4)
	sim.command(0, &"expand", {"side": "left"})
	check(not sim.command(0, &"set_menu", {"dish": "beer", "on": true, "price": 300.0}).ok, "no beer before it is learned")
	for dish: String in Dishes.ALL:
		if Dishes.ALL[dish].has("learn"):
			check(sim.command(0, &"learn", {"dish": dish}).ok, "%s can be learned" % dish)
	check("beer" not in sim.offered(), "a bar is needed")
	for kind: String in ["bar", "coffee_machine", "grill", "display"]:
		put(sim, kind)
	check("beer" not in sim.offered() and "soda" in sim.offered(), "and a licence for alcohol")
	sim.command(0, &"equip", {"what": "licence"})
	sim.command(0, &"equip", {"what": "wok"})
	check(sim.offered().size() == Dishes.ALL.size(), "then everything is on the board (%s)" % [sim.offered()])
	for kind: String in sim.offered():
		if kind not in ["tea", "black", "momo", "chowmein"]:
			make(sim, kind)
			check(sim.ready(kind), "%s can be made" % kind)
			sim.command(0, &"take", {"kind": kind})
			var q := sim.judge_item(sim.held(0))
			check(q.score > 0.8, "%s made with care is good (%.2f %s)" % [kind, q.score, q.note])
			sim.hands[0] = {}
	sim.command(0, &"grill_put")
	run(sim, 20.0)
	sim.command(0, &"grill_turn", {"i": 0})
	sim.command(0, &"grill_plate")
	check(sim.plates.is_empty(), "raw on one side is refused")
	for i in 3:
		sim.command(0, &"grill_turn", {"i": i})
	for i in 3:
		check(Dishes.TASTE.student.get(["raksi", "beer", "cocktail"][i], 0.0) == 0.0, "students are never sold alcohol")


## Makes one of something the careful way.
func make(sim: GameSim, kind: String) -> void:
	match kind:
		"coffee", "latte":
			sim.command(0, &"coffee_hold", {"what": "shot"})
			run(sim, 5.0)
			sim.command(0, &"coffee_release")
			if kind == "latte":
				sim.command(0, &"coffee_hold", {"what": "milk"})
				run(sim, 4.5)
				sim.command(0, &"coffee_release")
			sim.command(0, &"coffee_serve", {"kind": kind})
		"sekuwa":
			sim.command(0, &"grill_put")
			run(sim, 8.0)
			for i in sim.grill.skewers.size():
				sim.command(0, &"grill_turn", {"i": i})
			run(sim, 8.0)
			sim.command(0, &"grill_plate")
		"soda", "raksi", "beer", "cocktail":
			if kind == "cocktail":
				for i in 13:
					sim.command(0, &"bar_shake")
				run(sim, 2.0)
			sim.command(0, &"bar_hold", {"kind": kind})
			for i in 120:
				if sim.bar.fill >= 0.94:
					break
				sim.tick(_step)
			sim.command(0, &"bar_release")
		"fried_rice":
			while not sim.wok.is_hot():
				sim.command(0, &"wok_flame", {"level": 3})
				run(sim, 0.5)
				if sim.gas[0] <= 0.0:
					return
			if sim.chopped.is_empty():
				sim.command(0, &"chop", {"score": 0.9})
				run(sim, 4.0)
			for w: String in ["oil", "vegetables", "rice", "sauce"]:
				sim.command(0, &"wok_add", {"what": w})
			for i in 60:
				if sim.wok.cooked >= 1.0:
					break
				run(sim, 0.5)
				sim.command(0, &"wok_stir")
			sim.command(0, &"wok_flame", {"level": 0})
			sim.command(0, &"wok_plate")


func _test_places() -> void:
	var sim := rich(5)
	check(PlaceStyle.of(sim) == "pasal", "a new shop is just a pasal")
	for dish: String in ["momo"]:
		sim.command(0, &"set_menu", {"dish": dish, "on": false, "price": 180.0})
	for kinds: Array in [["cafe", ["coffee_machine", "display", "cafe_table", "sofa", "bookshelf"], ["coffee", "latte", "cake"], "wood"],
			["bhatti", ["grill", "bench_table", "barrel", "madal", "bar"], ["sekuwa", "raksi"], "flagstone"],
			["bar", ["bar", "pool_table", "neon", "high_table"], ["beer", "cocktail"], "dark_wood"]]:
		var one := rich(6)
		one.command(0, &"expand", {"side": "left"})
		one.command(0, &"equip", {"what": "licence"})
		for k: String in kinds[1]:
			check(put(one, k), "%s fits" % k)
		for d: String in kinds[2]:
			one.command(0, &"learn", {"dish": d})
		one.command(0, &"finish", {"part": "floor", "id": kinds[3]})
		check(PlaceStyle.of(one) == kinds[0], "that makes a %s (%s)" % [kinds[0], PlaceStyle.points(one)])
	check(Dishes.accepts("latte", 230.0, "office", 0.5, 1.2) > Dishes.accepts("latte", 230.0, "office", 0.5), "the right place can charge more")


func _test_company() -> void:
	var sim := rich(7)
	sim.day = 12
	sim.command(0, &"expand", {"side": "left"})
	for k: String in ["tv", "pool_table", "table", "table"]:
		put(sim, k)
	check(sim.has_match(), "day 12 has football")
	for who in 3:
		check(sim.command(0, &"hire", {"yes": true, "who": who}).ok, "worker %d is hired" % who)
	var seen := {"smoke": 0, "pool": 0, "goal": 0}
	sim.event.connect(func(kind: StringName, _d: Dictionary) -> void:
		if seen.has(String(kind)):
			seen[String(kind)] += 1)
	sim.command(0, &"open_shop")
	var smokers := {}
	for i in 40000:
		if sim.phase != GameSim.Phase.OPEN:
			break
		sim.tick(1.0 / 20.0)
		for c in sim.customers:
			if c.state == Customer.State.SMOKING_OUT:
				smokers[c.group] = true
		for kind: String in ["tea", "momo"]:
			if not sim.ready(kind):
				sim._shelf_of(kind).append({"kind": kind, "score": 0.95, "note": "", "fill": 1.0, "made": sim.clock, "fold": 1.0, "raw": 0.0, "torn": 0.0, "achar": true})
	check(sim.phase == GameSim.Phase.SUMMARY, "the day ends, with nobody left behind")
	check(sim.stats.served + sim.stats.lost == sim.stats.expected and sim.stats.served > sim.stats.expected * 0.85, "three workers keep up (%d of %d)" % [sim.stats.served, sim.stats.expected])
	check(seen.goal > 0 and seen.pool > 0, "goals were scored and pool was played (%s)" % [seen])
	check(sim.stats.fun == seen.pool * 40.0, "and paid for")
	check(not smokers.is_empty() and not smokers.has("student"), "smokers went outside, students never smoke (%s)" % [smokers.keys()])
	check(_ledger_ok(sim), "the ledger still adds up")


func _test_festivals() -> void:
	var names := {}
	for day in range(1, 57):
		if Calendar.festival(day):
			names[Calendar.festival_name(day)] = true
	check(names.size() == 6, "six festivals in eight weeks")
	check(Calendar.gas_short(10) and not Calendar.gas_short(14) and Calendar.festival_name(20) == "jatra", "the first weeks are as they were")
	check(Calendar.festival_name(56 + 9) == "holi", "and it comes round again")


func _test_menu() -> void:
	check(Dishes.accepts("momo", 180.0, "student", 0.0) == 1.0, "a fair price is accepted")
	check(Dishes.accepts("momo", 260.0, "student", 0.0) < 0.35, "a steep one mostly not")
	check(Dishes.accepts("momo", 230.0, "student", 1.0) > 0.99, "a famous shop can ask more")
	var sim := stocked(3)
	check(sim.command(0, &"set_menu", {"dish": "tea", "on": true, "price": 38.0}).ok and sim.menu.tea.price == 40.0, "prices go in fives")
	check(sim.command(0, &"set_menu", {"dish": "momo", "on": false, "price": 180.0}).ok, "a dish can come off")
	check(not sim.command(0, &"set_menu", {"dish": "tea", "on": false, "price": 40.0}).ok, "but not the last one")
	check(not sim.command(0, &"set_menu", {"dish": "chowmein", "on": true, "price": 100.0}).ok, "nor one you never learned")
	# Greedy prices must show up as people leaving the board.
	var dear := stocked(3)
	dear.command(0, &"set_menu", {"dish": "momo", "on": true, "price": 400.0})
	dear.command(0, &"set_menu", {"dish": "tea", "on": true, "price": 90.0})
	dear.command(0, &"open_shop")
	run(dear, 900.0)
	check(dear.stats.too_dear >= 3 and "steep" in dear.stats.lever or dear.stats.too_dear >= 3, "steep prices send people away (%d)" % dear.stats.too_dear)


func _test_black_tea() -> void:
	var sim := stocked(4)
	teach(sim, ["black"])
	sim.command(0, &"hold", {"what": "water"})
	run(sim, 1.9)
	sim.command(0, &"release")
	for i in 3:
		sim.command(0, &"add_leaves")
	for i in 4:
		sim.command(0, &"add_sugar")
	sim.command(0, &"set_tea_flame", {"level": 3})
	while sim.pot.strength < 1.0:
		sim.tick(_step)
	sim.command(0, &"set_tea_flame", {"level": 1})
	pour(sim)
	check(sim.ready("black") and not sim.ready("tea"), "tea without milk is black tea")
	check(sim.cups[0].score > 0.8, "and good (%.2f %s)" % [sim.cups[0].score, sim.cups[0].note])
	sim.command(0, &"hold", {"what": "milk"})
	run(sim, 1.4)
	sim.command(0, &"release")
	for i in 2:
		sim.command(0, &"add_sugar")
	run(sim, 8.0)
	pour(sim)
	check(sim.ready("tea") and sim.cups[1].score > 0.7, "milk in the same pot makes milk tea (%.2f %s)" % [sim.cups[1].score, sim.cups[1].note])
	check(sim.command(0, &"take", {"kind": "tea"}).ok and sim.held(0).kind == "tea" and sim.ready("black"), "you pick the cup you want")


func _fry(sim: GameSim, lazy: bool) -> Dictionary:
	sim.command(0, &"wok_flame", {"level": 3})
	run(sim, 9.0)
	sim.command(0, &"wok_add", {"what": "oil"})
	for i in 2:
		sim.command(0, &"wok_add", {"what": "vegetables"})
		sim.command(0, &"wok_add", {"what": "noodles"})
	sim.command(0, &"wok_add", {"what": "sauce"})
	while sim.wok.cooked < 1.0:
		run(sim, 0.5)
		if not lazy:
			sim.command(0, &"wok_stir")
	sim.command(0, &"wok_flame", {"level": 0})
	check(sim.command(0, &"wok_plate").ok, "chowmein is plated")
	return sim.judge_item(sim.plates[-1])


func _test_chowmein() -> void:
	var sim := stocked(5)
	sim.cash = 9000.0
	check(not sim.command(0, &"equip", {"what": "wok"}).ok, "no wok on day one")
	sim.day = 6
	check(sim.command(0, &"equip", {"what": "wok"}).ok and sim.menu.has("chowmein"), "the counter brings chowmein")
	check(sim.layout._blockage() == "", "and still leaves room to move")
	check(sim.layout.problem("plant", Vector2(6.0, 2.5), 0) != "", "nothing may block it")
	for i in 4:
		sim.command(0, &"chop", {"score": 0.95})
	var good := _fry(sim, false)
	check(good.score > 0.88, "chowmein kept moving is excellent (%.2f %s)" % [good.score, good.note])
	check(sim.plates.size() == 2, "one wok makes two plates")
	var bad := _fry(sim, true)
	check(bad.score < 0.6 and "burnt" in bad.note, "left alone it burns (%.2f %s)" % [bad.score, bad.note])


func _test_gas() -> void:
	var sim := stocked(6)
	sim.gas = [30.0]
	sim.command(0, &"set_steam_flame", {"level": 3})
	run(sim, 40.0)
	check(sim.gas[0] == 0.0 and sim.steamer.flame_level == 0, "gas runs out and the flames die")
	check(not sim.command(0, &"set_tea_flame", {"level": 1}).ok, "no gas, no flame")
	check(sim.command(0, &"buy", {"items": {"gas": 1}, "kirana": false}).ok, "a cylinder can be bought")
	check(not sim.command(0, &"buy", {"items": {"gas": 1}, "kirana": false}).ok, "one spare only")
	check(sim.command(0, &"swap_gas").ok and sim.command(0, &"set_tea_flame", {"level": 1}).ok, "and changed")
	sim.day = 11
	sim.cash = 5000.0
	sim.command(0, &"buy", {"items": {"gas": 1}, "kirana": false})
	check(sim.gas[1] == GameSim.GAS_FULL * 0.5, "in the shortage it is half full")
	sim.equipment.append("induction")
	sim.gas = [0.0]
	check(sim.command(0, &"set_tea_flame", {"level": 3}).ok, "an induction stove needs none")


func _test_regulars() -> void:
	var sim := stocked(7)
	sim.day = 4
	sim.command(0, &"open_shop")
	var asked := 0
	var guard := 0
	var greeted := false
	while sim.phase == GameSim.Phase.OPEN and guard < 20000:
		guard += 1
		sim.tick(1.0 / 20.0)
		sim.dirty_seats.clear()
		for c in sim.customers:
			if c.state == Customer.State.WAITING:
				if not greeted:
					greeted = sim.command(0, &"greet", {"customer": c.id}).ok
				sim.hands[0] = {"kind": c.order, "score": 0.95, "note": "", "fill": 1.0, "made": sim.clock, "fold": 1.0, "raw": 0.0, "torn": 0.0, "achar": true}
				sim.command(0, &"serve", {"customer": c.id})
			elif c.state == Customer.State.ASKING:
				asked += 1
				check(c.regular == "sanu", "Sanu asks on the first visit")
				var cash := sim.cash
				check(sim.command(0, &"credit", {"customer": c.id, "yes": true}).ok, "you can agree")
				check(sim.cash == cash and sim.regulars.sanu.debt > 0.0, "then it is owed, not paid")
	check(greeted, "people can be greeted")
	check(asked == 1, "one request that day (%d)" % asked)
	check(sim.stats.served == sim.stats.expected, "everyone was served")
	check(sim.regulars.krishna.visits == 1 and sim.regulars.krishna.trust > 0.4, "good service builds trust")
	check(_ledger_ok(sim), "credit never touches the cash")


func _test_helper() -> void:
	var sim := stocked(8)
	check(not sim.command(0, &"hire", {"yes": true}).ok, "nobody to hire in week one")
	sim.day = 8
	check(sim.command(0, &"hire", {"yes": true}).ok, "Maya starts on day 8")
	sim.command(0, &"open_shop")
	var guard := 0
	while sim.phase == GameSim.Phase.OPEN and guard < 20000:
		guard += 1
		sim.tick(1.0 / 20.0)
		for kind: String in ["tea", "momo"]:
			if not sim.ready(kind):
				var item := {"kind": kind, "score": 0.95, "note": "", "fill": 1.0, "made": sim.clock, "fold": 1.0, "raw": 0.0, "torn": 0.0, "achar": true}
				sim._shelf_of(kind).append(item)
	check(sim.stats.served >= sim.stats.expected - 1, "with food on the counter she serves alone (%d of %d)" % [sim.stats.served, sim.stats.expected])
	check(sim.dirty_seats.size() <= 4, "and clears the tables")
	check(sim.stats.wages == Helper.WAGE, "for a wage")


# --- Robot shopkeepers ------------------------------------------------------
# momo: tea and momo. noodles: tea and chowmein once possible. tea: teas only, dearer. all: milk tea and both foods, with a helper.
# greedy: buys double. sloppy: slow and careless.

func _can_brew(sim: GameSim) -> bool:
	return sim.stock.has(Stock.TEA_POT)


func _setup(sim: GameSim, style: String) -> void:
	for dish: String in sim.menu:
		var on := true
		match style:
			"tea":
				on = Dishes.ALL[dish].shelf == "cups"
			"noodles":
				on = dish != "black" and (dish != "momo" or not sim.menu.has("chowmein"))
			"all":
				on = dish != "black"
			"cafe":
				on = dish != "black" and (dish != "momo" or "latte" not in sim.offered())
			"bhatti", "bar":
				on = dish not in ["black"]
			"momo", "greedy", "sloppy":
				on = dish in ["tea", "momo"]
		sim.command(0, &"set_menu", {"dish": dish, "on": on, "price": Dishes.ALL[dish].price * (1.15 if style == "tea" else 1.0)})
	if style in ["cafe", "bhatti", "bar"]:
		_invest(sim, style)
	if style in ["noodles", "all"] and sim.cash > 3600.0:
		sim.command(0, &"equip", {"what": "wok"})
	if style == "all" and sim.day >= 8 and not sim.helper.hired:
		sim.command(0, &"hire", {"yes": true})
	if style in ["noodles", "all", "momo", "tea", "cafe", "bhatti", "bar"]:
		if sim.cash > 2600.0 and sim.days_to_rent() > 2:
			sim.command(0, &"place", {"kind": "photo", "pos": Vector2(1.0, 0), "turn": 1})
			sim.command(0, &"place", {"kind": "clock", "pos": Vector2(1.0, 0), "turn": 0})
		if sim.cash > 1500.0 + GameSim.RENT and sim.loan > 0.0 and (style not in ["cafe", "bhatti", "bar"] or sim.day > 24):
			sim.command(0, &"repay", {"amount": minf(sim.cash - 1500.0 - GameSim.RENT, 1000.0)})
		if sim.day == GameSim.LOAN_DAY and sim.cash - sim.loan > 700.0:
			sim.command(0, &"repay", {"amount": sim.loan})


## Buys the next thing on the way to the kind of place it wants to be, keeping the rent aside.
func _invest(sim: GameSim, style: String) -> void:
	var steps: Array = [["coffee_machine", 5200, ["coffee", "latte"]], ["display", 2300, ["cake"]], ["cafe_table", 1900, []], ["bookshelf", 1500, []]]
	if style == "bhatti":
		steps = [["grill", 2400, ["sekuwa"]], ["bar", 4200, ["raksi"]], ["licence", 2500, []], ["bench_table", 1450, []]]
	elif style == "bar":
		steps = [["bar", 4200, ["beer"]], ["licence", 2500, []], ["high_table", 1700, ["cocktail"]], ["neon", 1400, []], ["tv", 4800, ["soda"]]]
	for step: Array in steps:
		var kind: String = step[0]
		var cost: float = step[1]
		var have: bool = kind in sim.equipment or sim.layout.count(kind) > 0
		if not have:
			if sim.cash < cost + 900.0 + (GameSim.RENT if sim.days_to_rent() < 3 else 0.0):
				return
			if kind == "licence":
				sim.command(0, &"equip", {"what": kind})
			else:
				put(sim, kind)
		for dish: String in step[2]:
			if not sim.menu.has(dish) and sim.cash > Dishes.ALL[dish].learn + 500.0:
				sim.command(0, &"learn", {"dish": dish})


func _shop_for(sim: GameSim, style: String) -> void:
	var guests := sim.expected_visitors()
	var on := sim.offered()
	var tea_share := 0.5 if on.size() > 1 and style != "tea" else 1.0
	var pots := ceilf(guests * tea_share / 5.0) + 1.0
	var food := guests * (1.0 - tea_share) + 1.0
	var kinds := int("momo" in on) + int("chowmein" in on)
	var momo := ceilf(food / maxi(kinds, 1) / 2.0) * 10.0 if "momo" in on else 0.0
	var plates := ceilf(food / maxi(kinds, 1)) + 1.0 if "chowmein" in on else 0.0
	var extra := on.filter(func(d: String) -> bool: return d not in ["tea", "black", "momo", "chowmein"])
	if style == "greedy":
		momo = momo * 2.0 + 10.0
		pots += 2.0
	var need := {"milk": pots * 300.0, "leaves": pots * 12.0, "sugar": pots * 60.0,
		"chicken": momo * 20.0, "flour": momo * 12.0, "vegetables": momo * 14.0 + plates * 60.0,
		"noodles": plates * 100.0, "oil": plates * 10.0}
	for dish: String in extra:
		for item: String in Dishes.ALL[dish].needs:
			need[item] = need.get(item, 0.0) + Dishes.ALL[dish].needs[item] * ceilf(guests * 0.3)
	var order := {}
	var total := 0.0
	if sim.gas.size() < 2 and sim.gas[0] < GameSim.GAS_FULL * 0.4 and sim.cash > sim.prices.gas + 250.0:
		order.gas = 1
		total += sim.prices.gas
	for item: String in need:
		var packs := ceili(maxf(need[item] - sim.stock.amount(item), 0.0) / Stock.ITEMS[item].pack)
		while packs > 0 and total + packs * sim.prices[item] > sim.cash:
			packs -= 1
		order[item] = packs
		total += packs * sim.prices[item]
	sim.command(0, &"buy", {"items": order, "kirana": false})


func _robot_day(sim: GameSim, style: String) -> void:
	_setup(sim, style)
	_shop_for(sim, style)
	var score := 0.55 if style == "sloppy" else 0.85
	var want := mini(sim.expected_visitors() * 2, 20) if "momo" in sim.offered() else 0
	while sim.raw_momo.size() < want and sim.can_fold().ok:
		sim.command(0, &"fold", {"score": score})
		run(sim, 3.5)
	while "chowmein" in sim.offered() and sim.chopped.size() < 6 and sim.can_chop().ok:
		sim.command(0, &"chop", {"score": score})
		run(sim, 4.0)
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
	check(sim.stats.served + sim.stats.lost == sim.stats.expected, "every customer is counted (%d + %d of %d)" % [sim.stats.served, sim.stats.lost, sim.stats.expected])


func _test_robot(style: String, seed_value: int) -> void:
	var sim := GameSim.new(seed_value)
	var line := "%-7s %d:" % [style, seed_value]
	var evicted := false
	var t0 := Time.get_ticks_msec()
	# Changing what the shop is costs money first, so those are given six weeks.
	var days := 42 if style in ["cafe", "bhatti", "bar"] else 21
	for d in days:
		_robot_day(sim, style)
		line += " %d/%d:%d" % [sim.stats.served, sim.stats.expected, sim.stats.profit]
		if sim.days_to_rent() == 0:
			line += " [rent %d/%d cash %d]" % [sim.stats.rent_paid, sim.stats.rent, sim.cash]
		if sim.stats.evicted:
			line += " EVICTED"
			evicted = true
		if d < days - 1:
			sim.command(0, &"next_day")
	line += "  (%d ms, %d s played)" % [Time.get_ticks_msec() - t0, sim.clock]
	print(line, "  loan left %d, name %.2f, owed %d, '%s' (%s)" % [sim.loan, sim.reputation, sim.debts(), sim.ending.get("title", ""), PlaceStyle.title(sim)])
	check(_ledger_ok(sim), "the ledger explains every rupee")
	check(not sim.ending.is_empty(), "day 21 has an ending")
	if style in ["momo", "noodles", "tea", "all", "cafe", "bhatti", "bar"]:
		check(not evicted, "%s pays its rent" % style)


func _robot_brew(sim: GameSim, black: bool) -> void:
	sim.pot.empty()
	if not black:
		brew(sim)
		return
	sim.command(0, &"hold", {"what": "water"})
	run(sim, 2.0)
	sim.command(0, &"release")
	for i in 2:
		sim.command(0, &"add_leaves")
	for i in 4:
		sim.command(0, &"add_sugar")
	heat(sim, 3, func() -> bool: return sim.pot.strength >= 1.0)
	sim.command(0, &"set_tea_flame", {"level": 1})
	# A few black cups first, then milk for the rest.
	for i in 3:
		pour(sim)
	if sim.stock.amount("milk") > 250.0:
		sim.command(0, &"hold", {"what": "milk"})
		run(sim, 1.6)
		sim.command(0, &"release")
		for i in 2:
			sim.command(0, &"add_sugar")
		sim.command(0, &"add_leaves")
		heat(sim, 2, func() -> bool: return sim.pot.is_boiling())
		sim.command(0, &"set_tea_flame", {"level": 1})


func _robot_step(sim: GameSim) -> void:
	if sim.gas[0] <= 0.0 and sim.gas.size() > 1:
		sim.command(0, &"swap_gas")
		run(sim, 5.0)
	var s := sim.steamer
	if s.doneness > 1.0 and not s.folds.is_empty():
		if s.lid:
			sim.command(0, &"toggle_lid")
		while not s.folds.is_empty() and sim.plates.size() < 6:
			if not sim.command(0, &"plate_momo").ok:
				break
			sim.command(0, &"add_achar")
		sim.command(0, &"set_steam_flame", {"level": 0})
		run(sim, 4.0)
		return
	for c in sim.customers:
		if c.state == Customer.State.ASKING:
			sim.command(0, &"credit", {"customer": c.id, "yes": true})
			run(sim, 2.0)
			return
	for c in sim.customers:
		if c.state != Customer.State.WAITING:
			continue
		if sim.ready(c.order):
			if sim.helper.hired:
				continue
			sim.command(0, &"take", {"kind": c.order})
			run(sim, 3.0)
			if not sim.command(0, &"serve", {"customer": c.id}).ok:
				sim.command(0, &"put_back")
			return
		if c.order in ["tea", "black"]:
			var black := c.order == "black"
			if sim.pot.volume() < 0.15 or sim.pot.is_black() != black:
				if sim.gas[0] <= 0.0 or (not black and not _can_brew(sim)) or sim.stock.amount("leaves") < 12.0:
					continue
				_robot_brew(sim, black)
			pour(sim)
			return
		if Dishes.ALL[c.order].has("learn") and sim.stock.has(Dishes.ALL[c.order].needs):
			make(sim, c.order)
			run(sim, 1.5)
			return
		if c.order == "chowmein" and sim.gas[0] > 0.0 and sim.plates.size() <= 4:
			if sim.chopped.is_empty() and sim.can_chop().ok:
				sim.command(0, &"chop", {"score": 0.8})
				run(sim, 4.0)
				return
			if not sim.chopped.is_empty() and sim.stock.portions({"noodles": 100.0, "oil": 20.0}) > 0:
				sim.command(0, &"wok_flame", {"level": 3})
				for i in 24:
					if not sim.wok.is_hot():
						run(sim, 0.5)
				sim.command(0, &"wok_add", {"what": "oil"})
				for i in mini(sim.chopped.size(), 2):
					sim.command(0, &"wok_add", {"what": "vegetables"})
					sim.command(0, &"wok_add", {"what": "noodles"})
				sim.command(0, &"wok_add", {"what": "sauce"})
				var guard := 0
				while sim.wok.cooked < 1.0 and guard < 80:
					guard += 1
					run(sim, 0.5)
					sim.command(0, &"wok_stir")
				sim.command(0, &"wok_flame", {"level": 0})
				sim.command(0, &"wok_plate")
				return
	if not sim.dirty_seats.is_empty() and not sim.helper.hired:
		sim.command(0, &"collect", {"seat": sim.dirty_seats.keys()[0]})
		run(sim, 3.0)
		sim.command(0, &"basin")
		return
	if s.folds.is_empty() and sim.raw_momo.size() >= 5 and not sim.ready("momo") and sim.gas[0] > 0.0:
		if s.lid:
			sim.command(0, &"toggle_lid")
		sim.command(0, &"load_steamer")
		sim.command(0, &"toggle_lid")
		sim.command(0, &"set_steam_flame", {"level": 3})
		run(sim, 3.0)
		return
	if sim.raw_momo.size() < 5 and "momo" in sim.offered() and sim.can_fold().ok:
		sim.command(0, &"fold", {"score": 0.85})
		run(sim, 3.5)
		return
	run(sim, 0.5)
