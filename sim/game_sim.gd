class_name GameSim
extends RefCounted
## Owns the whole game state. The view sends commands and listens to events; it never edits state.
## Every command names a player, so a second player can be added later without a rewrite.

signal event(kind: StringName, data: Dictionary)

enum Phase { PREP, OPEN, SUMMARY }

const PLATE := 5
const RAW_MAX := 20
const SHELF_MAX := 6
const WALK_SPEED := 1.7
const SERVICE_SECONDS := 210.0  ## arrivals are spread over this, so a busier day is a tighter one
const COST_MOMO := 13.0  ## rough ingredient value, for naming what was wasted
const COST_CUP := 8.0
const START_CASH := 800.0
const RENT := 2100.0  ## for seven days
const WEEK := 7
const KIRANA := 1.25  ## the corner shop costs this much more than the market
const UNCLE := 500.0  ## what the family lends when the cash box is empty
const SAVE_VERSION := 3
const GAS_FULL := 1500.0  ## seconds of one burner on full
const GAS_PRICE := 650.0
const FAMILY_LOAN := 5000.0
const LOAN_DAY := 21
const EQUIPMENT := {
	"wok": {"name": "Wok and chopping counter", "price": 2500, "from": 6, "help": "For chowmein and fried rice. Stands to the right of the counter."},
	"induction": {"name": "Induction stove for tea", "price": 2200, "from": 1, "help": "Tea no longer needs gas."},
	"licence": {"name": "Liquor licence", "price": 2500, "from": 3, "help": "A stamped paper from the ward office. Without it, no raksi, beer or cocktails."},
}

var layout := ShopLayout.new()
var rng := RandomNumberGenerator.new()
var day := 1
var phase := Phase.PREP
var cash := START_CASH
var ledger: Array[Dictionary] = []  ## day, what, amount: every rupee in or out, one line per kind per day
var history: Array[Dictionary] = []  ## one line for each finished day
var stock := Stock.new()
var prices := {}  ## what a pack costs at the market today
var last_order := {}
var arrears := 0.0
var missed_rents := 0
var loan := FAMILY_LOAN
var menu := {}  ## dish to {on, price}, for every dish that has been taught
var special := ""
var gas: Array[float] = [GAS_FULL]  ## the cylinder in use, then the spare
var equipment: Array[String] = []
var regulars := Regulars.fresh()
var helper := Helper.new()
var wok := Wok.new()
var chopped: Array[float] = []
var waiters: Array[Helper] = [Helper.waiter(0), Helper.waiter(1)]
var coffee := Coffee.new()
var grill := Grill.new()
var bar := {"kind": "", "fill": 0.0, "shake": 0.0}  ## the glass being poured, and how well the shaker was shaken
var owned: Array[String] = []  ## finishes already paid for
var smoking := "outside"  ## where guests may smoke: inside, outside or no
var game := {"on": false, "score": [0, 0], "next": 30.0}  ## the football on television
var ending := {}  ## filled when the family loan falls due
var reputation := 0.5
var pace := 1.0  ## above 1 spreads customers out
var clock := 0.0

var pot := TeaPot.new()
var steamer := Steamer.new()
var raw_momo: Array[float] = []
var cups: Array[Dictionary] = []
var plates: Array[Dictionary] = []
var part_plate: Array[Dictionary] = []  ## fewer than five cooked momo, waiting for the next batch
var cup_fill := 0.0  ## the cup being poured
var folds_done := 0  ## lifetime good folds: mastery
var customers: Array[Customer] = []
var dirty_seats: Dictionary[int, String] = {}  ## seat index to dish kind
var hands: Dictionary[int, Dictionary] = {}
var to_arrive := 0
var stats := {}

var _holding := {}  ## player id to "water", "milk" or "pour"
var _next_arrival := 0.0
var _gap := 20.0
var _coming := {}  ## how many are still to arrive when each regular turns up
var _wages_due := 0.0
var _next_id := 1
var _pour_tea := {"score": 0.0, "note": "", "kind": "tea"}  ## judged while pouring, as the pot may run dry


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	hands[0] = {}
	_reset_stats()
	_teach()
	_drift_prices()
	# The last tenant left some dry goods behind.
	for item: String in ["leaves", "sugar", "flour"]:
		stock.add(item, 1, 0.0, 1)


func tick(dt: float) -> void:
	if phase == Phase.SUMMARY:
		return
	clock += dt
	_tick_holding(dt)
	if pot.tick(dt):
		stats.boil_overs += 1
		event.emit(&"boil_over", {})
	steamer.tick(dt)
	wok.tick(dt)
	coffee.tick(dt)
	grill.tick(dt)
	_tick_bar(dt)
	_tick_gas(dt)
	if phase == Phase.OPEN:
		_tick_arrivals(dt)
		for c in customers:
			_tick_customer(c, dt)
		for h in crew():
			h.tick(self, dt)
		_tick_match(dt)
		customers = customers.filter(func(c: Customer) -> bool: return c.state != Customer.State.GONE)
		if to_arrive == 0 and customers.is_empty():
			_close_day()


## The one way to change the game. Returns {"ok": bool, "why": String}.
func command(player: int, action: StringName, args := {}) -> Dictionary:
	if phase == Phase.SUMMARY and action != &"next_day":
		return _no("the shop is closed")
	match action:
		&"open_shop":
			return _open_shop()
		&"next_day":
			return _next_day()
		&"hold":
			return _start_hold(player, args.what)
		&"release":
			return _stop_hold(player)
		&"add_leaves":
			return _add_spoon("leaves", Stock.SPOON_LEAVES)
		&"add_sugar":
			return _add_spoon("sugar", Stock.SPOON_SUGAR)
		&"set_tea_flame":
			if args.level > 0 and gas[0] <= 0.0 and not equipment.has("induction"):
				return _no_gas()
			pot.flame_level = clampi(args.level, 0, 3)
			event.emit(&"flame", {"level": pot.flame_level})
			return _yes()
		&"empty_pot":
			if pot.volume() <= 0.02:
				return _no("the pot is already empty")
			pot.empty()
			event.emit(&"splash", {})
			return _yes()
		&"fold":
			return _fold(args.score)
		&"load_steamer":
			return _load_steamer()
		&"set_steam_flame":
			if args.level > 0 and gas[0] <= 0.0:
				return _no_gas()
			steamer.flame_level = clampi(args.level, 0, 3)
			event.emit(&"flame", {"level": steamer.flame_level})
			return _yes()
		&"toggle_lid":
			steamer.lid = not steamer.lid
			event.emit(&"lid", {})
			return _yes()
		&"plate_momo":
			return _plate_momo()
		&"add_achar":
			return _add_achar()
		&"take":
			return _take(player, args.kind)
		&"put_back":
			return _put_back(player)
		&"collect":
			return _collect(player, args.seat)
		&"basin":
			return _basin(player)
		&"serve":
			return _serve(player, args.customer)
		&"buy":
			return _buy(args.items, args.kirana)
		&"place":
			return _place(args.kind, args.pos, args.turn, args.get("color", 0))
		&"move":
			return _move(args.id, args.pos, args.turn)
		&"sell":
			return _sell(args.id)
		&"set_menu":
			return _set_menu(args.dish, args.on, args.price)
		&"set_special":
			return _set_special(args.dish)
		&"equip":
			return _equip(args.what)
		&"swap_gas":
			return _swap_gas()
		&"hire":
			return _hire(args.yes, args.get("who", 0))
		&"duties":
			var h := worker(args.get("who", 0))
			h.serves = args.serves
			h.clears = args.clears
			return _yes()
		&"learn":
			return _learn(args.dish)
		&"expand":
			return _expand(args.side)
		&"finish":
			return _finish(args.part, args.id)
		&"recolor":
			var o := layout.find(args.id)
			if o.is_empty():
				return _no("it is gone")
			o.color = posmod(args.color, Furniture.COLORS.size())
			layout.version += 1
			event.emit(&"painted", {})
			return _yes()
		&"rename":
			var text: String = args.text.strip_edges().left(14)
			if text == "":
				return _no("write something on the sign")
			layout.sign_text = text
			event.emit(&"painted", {})
			return _yes()
		&"smoking":
			smoking = args.rule
			event.emit(&"menu", {})
			return _yes()
		&"coffee_hold":
			return _coffee_hold(args.what)
		&"coffee_release":
			coffee.holding = ""
			event.emit(&"release", {})
			return _yes()
		&"coffee_serve":
			return _coffee_serve(args.kind)
		&"coffee_empty":
			coffee.empty()
			event.emit(&"splash", {})
			return _yes()
		&"grill_put":
			return _grill_put()
		&"grill_turn":
			if args.i >= grill.skewers.size():
				return _no("there is no skewer there")
			grill.turn(args.i)
			event.emit(&"turned", {})
			return _yes()
		&"grill_plate":
			return _grill_plate()
		&"bar_hold":
			return _bar_hold(args.kind)
		&"bar_release":
			return _bar_release()
		&"bar_shake":
			bar.shake = minf(bar.shake + 0.08, 1.0)
			event.emit(&"shaken", {})
			return _yes()
		&"repay":
			return _repay(args.amount)
		&"greet":
			return _greet(args.customer)
		&"credit":
			return _answer_credit(args.customer, args.yes)
		&"remind":
			return _remind(args.customer)
		&"chop":
			return _chop(args.score)
		&"wok_add":
			return _wok_add(args.what)
		&"wok_stir":
			wok.stir()
			return _yes()
		&"wok_flame":
			if args.level > 0 and gas[0] <= 0.0:
				return _no_gas()
			wok.flame_level = clampi(args.level, 0, 3)
			event.emit(&"flame", {"level": wok.flame_level})
			return _yes()
		&"wok_plate":
			return _wok_plate()
		&"wok_empty":
			wok.empty()
			event.emit(&"splash", {})
			return _yes()
	return _no("unknown action")


func held(player: int) -> Dictionary:
	return hands.get(player, {})


func fold_yield() -> int:
	if folds_done >= 24:
		return 5
	if folds_done >= 10:
		return 2
	return 1


func find_customer(id: int) -> Customer:
	for c in customers:
		if c.id == id:
			return c
	return null


## Current quality of a finished item, including how long it has been standing.
func judge_item(item: Dictionary) -> Dictionary:
	var age: float = clock - item.made
	if item.kind == "momo":
		return Steamer.judge_plate(item.fold, item.raw, item.torn, item.achar, age)
	if item.kind in ["chowmein", "fried_rice"]:
		return Wok.judge(item.fry, age)
	var score: float = item.score
	var note: String = item.note
	if Dishes.ALL[item.kind].shelf == "display":
		return {"score": score, "note": note}
	var cold := clampf((age - 60.0) / 140.0, 0.0, 0.6)
	if cold > 0.15:
		note = "gone warm" if Dishes.ALL[item.kind].get("cold", false) else "gone cold"
	return {"score": clampf(score - cold, 0.0, 1.0), "note": note}


# --- Day flow ---------------------------------------------------------------

func _open_shop() -> Dictionary:
	if phase != Phase.PREP:
		return _no("already open")
	phase = Phase.OPEN
	to_arrive = expected_visitors()
	stats.expected = to_arrive
	_next_arrival = 2.0
	_gap = SERVICE_SECONDS * (1.0 + 0.25 * layout.rooms()) / to_arrive
	game = {"on": has_match(), "score": [0, 0], "next": rng.randf_range(20.0, 40.0)}
	_plan_regulars()
	event.emit(&"opened", {})
	return _yes()


## About how many people will come today, from the shop's name, its looks and its age.
func expected_visitors() -> int:
	var n := 6.0 + 1.3 * minf(day - 1, 7) + (reputation - 0.5) * 10.0 + layout.comfort() * 0.35
	n += 1.2 * minf(offered().size() - 2, 6) + 4.0 * layout.rooms()
	# A place that only does tea is quick, and people drop in without thinking about it.
	if day > 3 and offered().all(func(d: String) -> bool: return d in ["tea", "black"]):
		n *= 1.35
	else:
		n *= PlaceStyle.ALL[PlaceStyle.of(self)].crowd
	if has_match():
		n *= 1.25
	return clampi(roundi(n * Calendar.crowd(day)), 4, 28 + 10 * layout.rooms())


func has_match() -> bool:
	return Calendar.match_day(day) and layout.count("tv") > 0


## Rent for the week. Every room next door adds to it.
func rent() -> float:
	return RENT + 700.0 * layout.rooms()


## Everyone on the payroll.
func crew() -> Array[Helper]:
	var out: Array[Helper] = []
	for i in 3:
		if worker(i).hired:
			out.append(worker(i))
	return out


## 0 is Maya, 1 and 2 are the waiters.
func worker(i: int) -> Helper:
	return helper if i == 0 else waiters[i - 1]


func days_to_rent() -> int:
	return WEEK - 1 - (day - 1) % WEEK


func has_fridge() -> bool:
	return layout.count("fridge") > 0


func _close_day() -> void:
	phase = Phase.SUMMARY
	for h in crew():
		stats.wages += h.wage
		_wages_due += h.wage
	var momo := raw_momo.size() + steamer.folds.size() + part_plate.size() + plates.filter(func(p: Dictionary) -> bool: return p.kind == "momo").size() * PLATE
	var noodles := plates.filter(func(p: Dictionary) -> bool: return p.kind in ["chowmein", "fried_rice"]).size() + wok.noodles
	var tea := cups.filter(func(c: Dictionary) -> bool: return c.kind in ["tea", "black"]).size() + floori(pot.volume() * TeaPot.CUPS)
	var others := 0
	var other_cost := 0.0
	for item: Dictionary in cups + plates:
		if item.kind not in ["tea", "black", "momo", "chowmein", "fried_rice"]:
			others += 1
			other_cost += cost_of(item.kind)
	stats.waste = roundf(minf(momo * COST_MOMO + tea * COST_CUP + noodles * 27.0 + other_cost, stats.costs))
	var left: Array[String] = []
	if momo > 0:
		left.append("%d momo" % momo)
	if tea > 0:
		left.append("%d cup%s of tea" % [tea, "" if tea == 1 else "s"])
	if noodles > 0:
		left.append("%d plates from the wok" % noodles)
	if others > 0:
		left.append("%d other things" % others)
	stats.leftover = ", ".join(left)
	var gone := stock.spoil(day, has_fridge())
	stats.spoiled = roundf(gone.value)
	stats.spoiled_names = gone.names
	# Credit is income once it is paid, so today it only shows as food given out.
	stats.profit = roundf(stats.revenue + stats.fun - stats.credit + stats.tips - stats.costs - stats.spoiled - stats.wages - stats.gas)
	if stats.served + stats.lost > 0:
		var today: float = stats.satisfaction / (stats.served + stats.lost)
		reputation = clampf(lerpf(reputation, today, 0.35), 0.0, 1.0)
	if days_to_rent() == 0:
		_pay_rent()
	stats.lever = _biggest_lever()
	if day == LOAN_DAY:
		ending = _judge_run()
	history.append({"day": day, "served": stats.served, "expected": stats.expected, "profit": stats.profit,
		"wanted": stats.wanted.duplicate(), "rent": stats.rent_paid})
	event.emit(&"closed", stats)


func _pay_rent() -> void:
	stats.rent = rent() + arrears + _wages_due
	_wages_due = 0.0
	stats.rent_paid = minf(stats.rent, maxf(floorf(cash), 0.0))
	_book("Rent", -stats.rent_paid)
	arrears = stats.rent - stats.rent_paid
	missed_rents = 0 if arrears <= 0.0 else missed_rents + 1
	stats.evicted = missed_rents >= 2


## The landlord takes the room back. Skill and name survive; the furniture does not.
func _start_over() -> void:
	_book("Left the old shop", START_CASH - cash)
	arrears = 0.0
	missed_rents = 0
	stock = Stock.new()
	gas = [GAS_FULL]
	equipment.assign(equipment.filter(func(e: String) -> bool: return e == "licence"))
	owned.clear()
	helper = Helper.new()
	waiters = [Helper.waiter(0), Helper.waiter(1)]
	_teach()
	for item: String in ["leaves", "sugar", "flour"]:
		stock.add(item, 1, 0.0, day)
	layout.look = Finishes.fresh()
	layout.furnish_start()


func _next_day() -> Dictionary:
	if phase != Phase.SUMMARY:
		return _no("today is not over")
	var evicted: bool = stats.evicted
	day += 1
	phase = Phase.PREP
	pot = TeaPot.new()
	steamer = Steamer.new()
	raw_momo.clear()
	cups.clear()
	plates.clear()
	part_plate.clear()
	dirty_seats.clear()
	cup_fill = 0.0
	_holding.clear()
	for p in hands:
		hands[p] = {}
	wok = Wok.new()
	chopped.clear()
	coffee = Coffee.new()
	grill = Grill.new()
	bar = {"kind": "", "fill": 0.0, "shake": 0.0}
	game.on = false
	for i in 3:
		worker(i).reset()
	_reset_stats()
	_teach()
	_drift_prices()
	if evicted:
		_start_over()
	# Nobody should be stuck with an empty shelf and an empty cash box.
	if cash < 180.0 and stock.portions(Stock.TEA_POT) < 1:
		_book("Loan from uncle", UNCLE)
		loan += UNCLE
		event.emit(&"loan", {"amount": UNCLE})
	event.emit(&"new_day", {"day": day})
	return _yes()


func _reset_stats() -> void:
	stats = {
		"served": 0, "lost": 0, "revenue": 0.0, "tips": 0.0, "costs": 0.0, "waste": 0.0,
		"boil_overs": 0, "satisfaction": 0.0, "lost_value": 0.0, "poor": 0, "comments": [],
		"expected": 0, "profit": 0.0, "lever": "", "wanted": {}, "spoiled": 0.0,
		"spoiled_names": [], "bought": 0.0, "rent": 0.0, "rent_paid": 0.0, "evicted": false, "leftover": "",
		"no_stock": 0, "wages": 0.0, "gas": 0.0, "too_dear": 0, "credit": 0.0, "fun": 0.0, "smoke": 0,
	}


## Names the one thing that cost most today, with its price.
func _biggest_lever() -> String:
	var hungry: String = "%d %s left without eating. That is Rs%d walking down the street." % [
		stats.lost, "person" if stats.lost == 1 else "people", stats.lost_value]
	if stats.no_stock * 2 > stats.lost:
		hungry = "You ran out of supplies, and %d %s left hungry. That is Rs%d lost." % [
			stats.no_stock, "person" if stats.no_stock == 1 else "people", stats.lost_value]
	var options: Array[Dictionary] = [
		{"value": stats.lost_value * 0.7, "text": hungry},
		{"value": stats.waste, "text": "Rs%d of cooked food went in the bin: %s." % [stats.waste, stats.leftover]},
		{"value": stats.spoiled, "text": "Rs%d of %s went bad overnight. Buy a little less%s." % [
			stats.spoiled, " and ".join(stats.spoiled_names), "" if has_fridge() else ", or get a fridge"]},
		{"value": stats.poor * 60.0, "text": "%d %s unhappy with the food. Fewer will come tomorrow." % [
			stats.poor, "person was" if stats.poor == 1 else "people were"]},
		{"value": stats.too_dear * 70.0, "text": "%d %s at the menu board and left. The prices are steep for this street." % [
			stats.too_dear, "person looked" if stats.too_dear == 1 else "people looked"]},
		{"value": stats.smoke * 30.0, "text": "%d %s minded the smoke. You can send smokers outside, in your notebook under People." % [
			stats.smoke, "guest" if stats.smoke == 1 else "guests"]},
		{"value": stats.boil_overs * 45.0, "text": "The tea boiled over %s. Listen for the milk rising." % [
			"once" if stats.boil_overs == 1 else "%d times" % stats.boil_overs]},
	]
	var best := {"value": 40.0, "text": "A clean day. The street is starting to talk about you."}
	for o in options:
		if o.value > best.value:
			best = o
	return best.text


# --- Buying and furnishing --------------------------------------------------

func _drift_prices() -> void:
	for item: String in Stock.ITEMS:
		prices[item] = roundf(Stock.ITEMS[item].price * rng.randf_range(0.92, 1.1) * Calendar.price_factor(item, day))
	prices.gas = roundf(GAS_PRICE * Calendar.price_factor("gas", day) / 10.0) * 10.0


func price_of(item: String, kirana: bool) -> float:
	return roundf(prices[item] * (KIRANA if kirana else 1.0))


func _buy(items: Dictionary, kirana: bool) -> Dictionary:
	if not kirana and phase != Phase.PREP:
		return _no("the market is only open in the morning")
	var total := 0.0
	var packs := 0
	for item: String in items:
		if not (Stock.ITEMS.has(item) or item == "gas") or items[item] < 0:
			return _no("they do not sell that")
		total += price_of(item, kirana) * items[item]
		packs += items[item]
	if packs == 0:
		return _no("choose something first")
	if total > cash:
		return _no("you do not have enough cash")
	if items.get("gas", 0) > 2 - gas.size():
		return _no("there is only room for one spare cylinder")
	if items.get("gas", 0) > 0 and kirana and Calendar.gas_short(day):
		return _no("the kirana has no gas this week. Try the market in the morning")
	for item: String in items:
		if item == "gas":
			if items[item] > 0:
				gas.append(GAS_FULL * (0.5 if Calendar.gas_short(day) else 1.0))
				stats.gas += price_of("gas", kirana)
		elif items[item] > 0:
			stock.add(item, items[item], price_of(item, kirana), day)
	_book("Kirana" if kirana else "Market", -total)
	stats.bought += total
	if not kirana:
		last_order = items.duplicate()
		last_order.erase("gas")
	event.emit(&"bought", {"total": total})
	return _yes()


func _may_furnish() -> Dictionary:
	return _yes() if phase == Phase.PREP else _no("furniture moves only while the shop is closed")


func _place(kind: String, pos: Vector2, turn: int, color := 0) -> Dictionary:
	var may := _may_furnish()
	if not may.ok:
		return may
	if not Furniture.KINDS.has(kind):
		return _no("nobody sells that")
	var price: float = Furniture.KINDS[kind].price
	if price > cash:
		return _no("you do not have enough cash")
	var why := layout.problem(kind, pos, turn)
	if why != "":
		return _no(why)
	layout.place(kind, pos, turn, color)
	_book("Furniture", -price)
	event.emit(&"furnished", {"kind": kind})
	return _yes()


func _move(id: int, pos: Vector2, turn: int) -> Dictionary:
	var may := _may_furnish()
	if not may.ok:
		return may
	var o := layout.find(id)
	if o.is_empty():
		return _no("it is gone")
	var why := layout.problem(o.kind, pos, turn, id)
	if why != "":
		return _no(why)
	layout.move(id, pos, turn)
	event.emit(&"furnished", {"kind": o.kind})
	return _yes()


func _sell(id: int) -> Dictionary:
	var may := _may_furnish()
	if not may.ok:
		return may
	var o := layout.find(id)
	if o.is_empty():
		return _no("it is gone")
	if Furniture.KINDS[o.kind].has("seats") and layout.seats.size() <= Furniture.KINDS[o.kind].seats.size():
		return _no("keep at least one table")
	layout.remove(id)
	_book("Furniture", Furniture.resale(o.kind))
	event.emit(&"sold", {"kind": o.kind})
	return _yes()


## The shop next door on either side: a bigger room, more guests, more rent.
const ROOMS := {
	"left": {"name": "The room on the left", "price": 6000, "help": "Six metres of empty room, once a tailor's. The menu board moves to the far wall."},
	"right": {"name": "The room on the right", "price": 7500, "help": "Six metres of empty room beyond the basin. The kirana moves one door down."},
}


func has_room(side: String) -> bool:
	return layout.x0 < 0.0 if side == "left" else layout.x1 > ShopLayout.ROOM.x


func _expand(side: String) -> Dictionary:
	var may := _may_furnish()
	if not may.ok:
		return may
	if has_room(side):
		return _no("it is already yours")
	if ROOMS[side].price > cash:
		return _no("you do not have enough cash")
	layout.expand(side)
	_book("Rooms", -ROOMS[side].price)
	event.emit(&"furnished", {"kind": "room"})
	return _yes()


func finish_price(part: String, id: String) -> float:
	return 0.0 if id == Finishes.PARTS[part].start or part + ":" + id in owned else float(Finishes.info(part, id).price)


func _finish(part: String, id: String) -> Dictionary:
	var may := _may_furnish()
	if not may.ok:
		return _no("the painters come only while the shop is closed")
	var cost := finish_price(part, id)
	if cost > cash:
		return _no("you do not have enough cash")
	layout.look[part] = id
	if cost > 0.0:
		owned.append(part + ":" + id)
		_book("Paint and tiles", -cost)
	layout.version += 1
	event.emit(&"painted", {})
	return _yes()


# --- Saving -----------------------------------------------------------------

const _SAVED: Array[String] = ["day", "phase", "cash", "reputation", "pace", "clock", "folds_done", "arrears",
	"missed_rents", "loan", "menu", "special", "gas", "equipment", "regulars", "chopped", "owned", "smoking", "ending", "_wages_due", "cup_fill", "prices", "last_order", "stats", "ledger", "history", "cups", "plates", "part_plate", "raw_momo"]
const _SAVED_POT: Array[String] = ["water", "milk", "leaves", "sugar", "flame_level", "temp", "foam", "strength", "boil_overs", "age"]
const _SAVED_HELPER: Array[String] = ["hired", "serves", "clears"]
const _SAVED_STEAMER: Array[String] = ["folds", "flame_level", "temp", "lid", "doneness"]


## Only between services: with the shop open there are people in the middle of things.
func can_save() -> bool:
	return phase != Phase.OPEN


func to_data() -> Dictionary:
	var d := {"version": SAVE_VERSION, "layout": layout.to_data(), "stock": stock.batches.duplicate(true),
		"next_id": _next_id, "pot": {}, "steamer": {}, "helper": {}, "waiters": waiters.map(func(h: Helper) -> bool: return h.hired)}
	for k in _SAVED_HELPER:
		d.helper[k] = helper.get(k)
	for k in _SAVED:
		d[k] = get(k)
	for k in _SAVED_POT:
		d.pot[k] = pot.get(k)
	for k in _SAVED_STEAMER:
		d.steamer[k] = steamer.get(k)
	return d.duplicate(true)


## Returns false, and changes nothing, if the data is not a save this version understands.
func from_data(d: Dictionary) -> bool:
	var version := int(d.get("version", 0))
	if version < 1 or version > SAVE_VERSION or not d.has_all(["layout", "stock", "loan", "day"]):
		return false
	if version < SAVE_VERSION:
		# A shop from an earlier version of the game: give it what a new one starts with.
		d = d.duplicate(true)
		if version == 1:
			d.loan += FAMILY_LOAN
		var fresh := GameSim.new().to_data()
		for k: String in fresh:
			if not d.has(k):
				d[k] = fresh[k]
		for k: String in fresh.stats:
			if not d.stats.has(k):
				d.stats[k] = fresh.stats[k]
		for k: String in fresh.prices:
			if not d.prices.has(k):
				d.prices[k] = fresh.prices[k]
	for k in _SAVED + ["layout", "stock", "next_id", "pot", "steamer", "helper"]:
		if not d.has(k):
			return false
	for k in _SAVED:
		_restore(self, k, d[k])
	for k in _SAVED_HELPER:
		_restore(helper, k, d.helper.get(k, helper.get(k)))
	for k in _SAVED_POT:
		_restore(pot, k, d.pot.get(k, pot.get(k)))
	for k in _SAVED_STEAMER:
		_restore(steamer, k, d.steamer.get(k, steamer.get(k)))
	stock.batches.assign(d.stock.duplicate(true))
	for b in stock.batches:
		b.day = int(b.day)
	_next_id = int(d.next_id)
	for i in 2:
		waiters[i].hired = d.waiters[i]
	layout.from_data(d.layout)
	_teach()
	# A save file sorts its entries, so put the board back in its own order.
	var board := menu
	menu = {}
	for dish: String in Dishes.ALL:
		if board.has(dish):
			menu[dish] = board[dish]
	return true


## JSON turns whole numbers into decimals and forgets array types; this puts them back.
static func _restore(target: Object, key: String, value: Variant) -> void:
	var now: Variant = target.get(key)
	if now is Array:
		now.assign(value.duplicate(true))
	elif now is int:
		target.set(key, int(value))
	elif value is Dictionary:
		target.set(key, value.duplicate(true))
	else:
		target.set(key, value)


# --- Menu -------------------------------------------------------------------

## Dishes on the board right now.
func offered() -> Array[String]:
	var out: Array[String] = []
	for dish: String in menu:
		if menu[dish].on and missing_for(dish) == "":
			out.append(dish)
	if out.is_empty() and not menu.is_empty():
		out.append("tea")
	return out


## What a known dish still needs before it can be made, or "".
func missing_for(dish: String) -> String:
	var info: Dictionary = Dishes.ALL[dish]
	var with: String = info.get("with", "")
	if EQUIPMENT.has(with) and not equipment.has(with):
		return EQUIPMENT[with].name
	if Furniture.KINDS.has(with) and layout.count(with) == 0:
		return Furniture.KINDS[with].name
	if info.get("alcohol", false) and not equipment.has("licence"):
		return EQUIPMENT.licence.name
	return ""


func cost_of(dish: String) -> float:
	var total := 0.0
	for item: String in Dishes.ALL[dish].needs:
		total += Dishes.ALL[dish].needs[item] * Stock.ITEMS[item].price / Stock.ITEMS[item].pack
	return total


func _learn(dish: String) -> Dictionary:
	if not Dishes.ALL.has(dish) or menu.has(dish):
		return _no("you already know that one")
	if phase == Phase.OPEN:
		return _no("learn new dishes before you open")
	var info: Dictionary = Dishes.ALL[dish]
	if not info.has("learn") or day < info.from:
		return _no("not yet")
	if info.learn > cash:
		return _no("you do not have enough cash")
	menu[dish] = {"on": true, "price": float(info.price)}
	_book("Recipes", -info.learn)
	event.emit(&"learned", {"dish": dish})
	return _yes()


## New dishes arrive one at a time, each once its day has come and its equipment is there.
func _teach() -> void:
	if not equipment.has("wok"):
		menu.erase("chowmein")
	for dish: String in Dishes.ALL:
		var d: Dictionary = Dishes.ALL[dish]
		if menu.has(dish) or d.has("learn") or day < d.from or (dish == "chowmein" and not equipment.has("wok")):
			continue
		menu[dish] = {"on": true, "price": float(d.price)}
		event.emit(&"taught", {"dish": dish})


func _set_menu(dish: String, on: bool, price: float) -> Dictionary:
	if not menu.has(dish):
		return _no("you do not know that dish")
	if phase == Phase.OPEN and price != menu[dish].price:
		return _no("prices stay as they are while people are eating")
	if not on and offered() == [dish]:
		return _no("leave something on the board")
	menu[dish] = {"on": on, "price": clampf(roundf(price / 5.0) * 5.0, 5.0, 900.0)}
	if not on and special == dish:
		special = ""
	event.emit(&"menu", {})
	return _yes()


## Today's special: ten percent off, and most people look at it first.
func _set_special(dish: String) -> Dictionary:
	if phase == Phase.OPEN:
		return _no("choose the special before you open")
	special = dish if menu.has(dish) and menu[dish].on else ""
	event.emit(&"menu", {})
	return _yes()


func price_on_board(dish: String) -> float:
	return roundf(menu[dish].price * (0.9 if special == dish else 1.0))


func _order(c: Customer) -> void:
	var _place_price := PlaceStyle.price(self)
	var wish: Array[String] = []
	if c.regular != "":
		for dish: String in Regulars.CAST[c.regular].likes:
			if dish in offered():
				wish.append(dish)
	else:
		wish = _wishes(c.group)
	for dish in wish:
		if rng.randf() <= Dishes.accepts(dish, price_on_board(dish), c.group, reputation, _place_price):
			c.order = dish
			c.price = price_on_board(dish)
			c.state = Customer.State.WAITING
			stats.wanted[dish] = stats.wanted.get(dish, 0) + 1
			event.emit(&"ordered", {"customer": c.id})
			return
	c.satisfaction = 0.2
	c.comment = "Too dear for me." if not wish.is_empty() else "Nothing here for me."
	stats.lost += 1
	if not wish.is_empty():
		stats.too_dear += 1
	stats.satisfaction += 0.2
	_record(c)
	event.emit(&"walked_out", {"customer": c.id, "why": c.comment})
	_send_home(c)


## Up to two dishes this person would like, in order.
func _wishes(group: String) -> Array[String]:
	var out: Array[String] = []
	var left: Array = offered().filter(func(d: String) -> bool: return Dishes.TASTE[group].has(d))
	while out.size() < 2 and not left.is_empty():
		var weights: Array = left.map(func(d: String) -> float:
			return Dishes.TASTE[group][d] * (1.7 if d == special else 1.0) * Calendar.craving(d, day))
		var pick: float = rng.randf() * weights.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		for i in left.size():
			pick -= weights[i]
			if pick <= 0.0 or i == left.size() - 1:
				out.append(left[i])
				left.remove_at(i)
				break
	return out


# --- Gas and equipment ------------------------------------------------------

func _tick_gas(dt: float) -> void:
	var use := steamer.flame() + wok.flame()
	if not equipment.has("induction"):
		use += pot.flame()
	if use <= 0.0 or gas[0] <= 0.0:
		return
	gas[0] = maxf(gas[0] - use * dt, 0.0)
	if gas[0] <= 0.0:
		steamer.flame_level = 0
		wok.flame_level = 0
		if not equipment.has("induction"):
			pot.flame_level = 0
		event.emit(&"gas_out", {"spare": gas.size() > 1})


func _no_gas() -> Dictionary:
	return _no("the gas has run out. " + ("Change the cylinder by the basin" if gas.size() > 1 else
		("Buy a cylinder at the market" if phase == Phase.PREP or Calendar.gas_short(day) else "The kirana sells cylinders")))


func _swap_gas() -> Dictionary:
	if gas.size() < 2:
		return _no("there is no spare cylinder")
	if gas[0] > GAS_FULL * 0.08:
		return _no("there is still gas in this one")
	gas.remove_at(0)
	event.emit(&"gas_changed", {})
	return _yes()


## There is no gauge. You lift it and guess.
func gas_feel() -> String:
	var k := gas[0] / GAS_FULL
	if k <= 0.0:
		return "empty"
	return "nearly empty" if k < 0.12 else ("light" if k < 0.35 else ("half full, perhaps" if k < 0.7 else "heavy"))


func _equip(what: String) -> Dictionary:
	var may := _may_furnish()
	if not may.ok:
		return may
	if not EQUIPMENT.has(what) or equipment.has(what):
		return _no("you already have it")
	if day < EQUIPMENT[what].from:
		return _no("not before day %d" % EQUIPMENT[what].from)
	if EQUIPMENT[what].price > cash:
		return _no("you do not have enough cash")
	if what == "wok":
		var why := layout.wok_problem()
		if why != "":
			return _no(why)
		layout.add_wok_counter()
		stock.add("oil", 1, 0.0, day)
	equipment.append(what)
	_book("Equipment", -EQUIPMENT[what].price)
	_teach()
	event.emit(&"furnished", {"kind": what})
	return _yes()


# --- Chowmein ---------------------------------------------------------------

func can_chop() -> Dictionary:
	if chopped.size() >= 8:
		return _no("the bowl is full")
	return _yes() if stock.has(Stock.CHOP) else _short("vegetables")


func _chop(score: float) -> Dictionary:
	var can := can_chop()
	if not can.ok:
		return can
	_use(Stock.CHOP)
	chopped.append(clampf(score, 0.0, 1.0))
	event.emit(&"chopped", {"score": score})
	return _yes()


func _wok_add(what: String) -> Dictionary:
	match what:
		"oil":
			if wok.oil:
				return _no("that is enough oil")
			if stock.amount("oil") < Stock.OIL:
				return _short("oil")
			_use({"oil": Stock.OIL})
			wok.oil = true
		"vegetables":
			if chopped.is_empty():
				return _no("cut some vegetables first")
			if wok.chops.size() >= Wok.PLATES:
				return _no("the wok is full")
			wok.chops.append(chopped.pop_back())
		"noodles", "rice":
			if wok.noodles >= Wok.PLATES:
				return _no("the wok is full")
			if wok.noodles > 0 and wok.rice != (what == "rice"):
				return _no("noodles or rice, not both")
			var amount: float = Dishes.ALL["fried_rice" if what == "rice" else "chowmein"].needs[what]
			if stock.amount(what) < amount:
				return _short(what)
			_use({what: amount})
			wok.rice = what == "rice"
			wok.noodles += 1
			wok.cooked *= 0.6
		"sauce":
			if not wok.has_food():
				return _no("put some food in first")
			if wok.sauce:
				return _no("that is enough sauce")
			wok.sauce = true
	wok.stir()
	event.emit(&"wok_in", {"what": what})
	return _yes()


func _wok_plate() -> Dictionary:
	if wok.noodles == 0:
		return _no("there is nothing to plate yet")
	if plates.size() + wok.noodles > SHELF_MAX:
		return _no("no room for more plates")
	var fry := wok.result()
	for i in wok.noodles:
		plates.append({"kind": "fried_rice" if wok.rice else "chowmein", "fry": fry.duplicate(), "made": clock})
	wok.empty()
	event.emit(&"plated", {"kind": "chowmein"})
	return _yes()


# --- Coffee, grill and bar --------------------------------------------------

func _coffee_hold(what: String) -> Dictionary:
	if (coffee.shot if what == "shot" else coffee.milk) <= 0.0:
		var needs := {"beans": 16.0} if what == "shot" else {"milk": 120.0}
		var short := stock.missing(needs)
		if short != "":
			return _short(short)
		_use(needs)
	coffee.holding = what
	event.emit(&"hold", {})
	return _yes()


func _coffee_serve(kind: String) -> Dictionary:
	if not menu.has(kind):
		return _no("you have not learned that yet")
	if coffee.shot < 0.2:
		return _no("pull a shot of coffee first")
	if kind == "latte" and coffee.milk < 0.2:
		return _no("steam some milk first")
	if cups.size() >= SHELF_MAX:
		return _no("no room for more cups")
	var q := coffee.judge(kind == "latte")
	cups.append({"kind": kind, "score": q.score, "note": q.note, "fill": 1.0, "made": clock})
	coffee.empty()
	event.emit(&"cup_ready", {"score": q.score})
	return _yes()


func _grill_put() -> Dictionary:
	if grill.skewers.size() + Grill.PER_PLATE > Grill.SLOTS:
		return _no("the grill is full")
	var short := stock.missing(Dishes.ALL.sekuwa.needs)
	if short != "":
		return _short(short)
	_use(Dishes.ALL.sekuwa.needs)
	for i in Grill.PER_PLATE:
		grill.skewers.append({"a": 0.0, "b": 0.0, "down": "a"})
	event.emit(&"wok_in", {"what": "meat"})
	return _yes()


## Takes the three skewers that are furthest along.
func _grill_plate() -> Dictionary:
	if grill.skewers.size() < Grill.PER_PLATE:
		return _no("there is nothing on the grill")
	if plates.size() >= SHELF_MAX:
		return _no("no room for more plates")
	var best: Array = grill.skewers.duplicate()
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return minf(a.a, a.b) > minf(b.a, b.b))
	best = best.slice(0, Grill.PER_PLATE)
	if minf(best[0].a, best[0].b) < 0.3:
		return _no("they are still raw")
	for s: Dictionary in best:
		grill.skewers.remove_at(grill.skewers.find_custom(func(o: Dictionary) -> bool: return is_same(o, s)))
	var q := Grill.judge(best)
	plates.append({"kind": "sekuwa", "score": q.score, "note": q.note, "made": clock})
	event.emit(&"plated", {"kind": "sekuwa"})
	return _yes()


func _bar_hold(kind: String) -> Dictionary:
	if not menu.has(kind):
		return _no("you have not learned that yet")
	if missing_for(kind) != "":
		return _no("you need this first: %s" % missing_for(kind).to_lower())
	if cups.size() >= SHELF_MAX:
		return _no("no room for more glasses")
	if kind == "cocktail" and bar.shake < 0.3:
		return _no("shake it first")
	if bar.kind != kind or bar.fill <= 0.0:
		var short := stock.missing(Dishes.ALL[kind].needs)
		if short != "":
			return _short(short)
		_use(Dishes.ALL[kind].needs)
		bar.fill = 0.0
	bar.kind = kind
	bar.pouring = true
	event.emit(&"hold", {})
	return _yes()


func _tick_bar(dt: float) -> void:
	if not bar.get("pouring", false):
		return
	# Beer rises faster at the top, because of the foam.
	bar.fill += dt / 1.9 * (1.7 if bar.kind == "beer" and bar.fill > 0.65 else 1.0)
	if bar.fill > 1.25:
		event.emit(&"spill", {})
		_bar_release()


func _bar_release() -> Dictionary:
	if not bar.get("pouring", false):
		return _yes()
	bar.pouring = false
	event.emit(&"release", {})
	if bar.fill < 0.6:
		return _yes()  # they can go on pouring
	var off := clampf(absf(bar.fill - 0.96) - 0.06, 0.0, 1.0)
	var score := 1.0 - off * 2.0
	var note := "" if off < 0.08 else ("a short glass" if bar.fill < 0.96 else "all over the counter")
	if bar.kind == "cocktail":
		score = minf(score, 0.35 + 0.65 * bar.shake)
		if bar.shake < 0.85:
			note = "hardly shaken"
		bar.shake = 0.0
	cups.append({"kind": bar.kind, "score": clampf(score, 0.0, 1.0), "note": note, "fill": 1.0, "made": clock})
	bar.fill = 0.0
	event.emit(&"cup_ready", {"score": clampf(score, 0.0, 1.0)})
	return _yes()


# --- Football ---------------------------------------------------------------

func _tick_match(dt: float) -> void:
	if not game.on:
		return
	game.next -= dt
	if game.next > 0.0:
		return
	game.next = rng.randf_range(25.0, 60.0)
	var team := rng.randi() % 2
	game.score[team] += 1
	for c in customers:
		if c.is_seated() or c.state == Customer.State.PLAYING:
			c.cheer = 2.5
			c.patience = minf(c.patience + 8.0, c.patience_max)
	event.emit(&"goal", {"team": team, "score": game.score})


# --- Regulars and credit ----------------------------------------------------

func _plan_regulars() -> void:
	_coming.clear()
	var ids := Regulars.coming(day)
	# Room for them first, then for the friends they bring.
	for i in ids.size():
		_coming[ids[i]] = maxi(to_arrive - 1 - (0 if ids[i] == "krishna" else rng.randi_range(1, maxi(to_arrive - 2, 1))), 0)
	var used := {}
	for id in ids:
		while used.has(_coming[id]) and _coming[id] > 0:
			_coming[id] -= 1
		used[_coming[id]] = true
	for id in ids:
		if Regulars.FRIENDS.has(id) and regulars[id].trust >= 0.65 and (id != "sarita" or day % WEEK == 6):
			to_arrive += Regulars.FRIENDS[id]
			for other: String in _coming:
				_coming[other] += Regulars.FRIENDS[id]
			event.emit(&"friends", {"name": Regulars.CAST[id].name})
	stats.expected = to_arrive


## A word costs nothing, and makes the wait shorter. Regulars say something back.
func _greet(id: int) -> Dictionary:
	var c := find_customer(id)
	if c == null or not c.is_seated():
		return _no("they are not sitting down")
	if c.greeted:
		return _no("you have already talked")
	c.greeted = true
	c.patience = minf(c.patience + 10.0, c.patience_max)
	var line: String = ["Namaste!", "Namaste, bhai.", "Smells good in here."][rng.randi() % 3]
	if c.regular != "":
		var r: Dictionary = regulars[c.regular]
		var lines: Array = Regulars.CAST[c.regular].talk
		line = lines[int(r.talks) % lines.size()]
		r.talks += 1
		r.trust = minf(r.trust + 0.04, 1.0)
	event.emit(&"said", {"customer": id, "text": line})
	return _yes()


func _asks_credit(c: Customer) -> bool:
	return c.regular != "" and int(regulars[c.regular].visits) + 1 in Regulars.CAST[c.regular].asks


func _answer_credit(id: int, yes: bool) -> Dictionary:
	var c := find_customer(id)
	if c == null or c.state != Customer.State.ASKING:
		return _no("they are not asking")
	var r: Dictionary = regulars[c.regular]
	r.trust = clampf(r.trust + (0.18 if yes else -0.2), 0.0, 1.0)
	if not yes:
		# They pay, but word gets around.
		c.satisfaction *= 0.7
		reputation = maxf(reputation - 0.02, 0.0)
	event.emit(&"credit_answered", {"customer": id, "yes": yes})
	_pay(c, yes)
	return _yes()


func _remind(id: int) -> Dictionary:
	var c := find_customer(id)
	if c == null or c.regular == "" or not c.is_seated():
		return _no("they are not here")
	var r: Dictionary = regulars[c.regular]
	if r.debt <= 0.0:
		return _no("they owe you nothing")
	if r.get("reminded", 0) == day:
		return _no("once a day is enough")
	r.reminded = day
	r.trust = maxf(r.trust - 0.12, 0.0)
	var chance: float = minf(Regulars.CAST[c.regular].pays + 0.35, 1.0)
	var pays: float = 0.0
	if rng.randf() < chance:
		pays = r.debt if chance > 0.8 else ceilf(r.debt / 2.0)
		_settle(c.regular, pays)
	event.emit(&"said", {"customer": id, "text": "Of course, of course. Here is Rs%d." % pays if pays > 0.0 else "Next week, for certain. You know me."})
	return _yes()


func _settle(id: String, amount: float) -> void:
	regulars[id].debt -= amount
	_book("Debts paid to you", amount)
	event.emit(&"debt_paid", {"name": Regulars.CAST[id].name, "amount": amount})


func _remember(c: Customer) -> void:
	var r: Dictionary = regulars[c.regular]
	var owed: float = r.debt
	r.visits += 1
	r.trust = clampf(r.trust + (c.satisfaction - 0.55) * 0.18, 0.0, 1.0)
	if owed > 0.0 and int(r.visits) not in Regulars.CAST[c.regular].asks and rng.randf() < Regulars.CAST[c.regular].pays:
		_settle(c.regular, owed)


func debts() -> float:
	var total := 0.0
	for id: String in regulars:
		total += regulars[id].debt
	return total


# --- Helper, loan and the end of the story ----------------------------------

func _hire(yes: bool, who := 0) -> Dictionary:
	if yes and day < (Helper.FROM if who == 0 else Helper.WAITERS[who - 1].from):
		return _no("nobody is looking for work yet")
	if phase == Phase.OPEN:
		return _no("talk about work before you open")
	var h := worker(who)
	h.hired = yes
	hands[h.id] = {}
	h.reset()
	event.emit(&"hired", {"yes": yes})
	return _yes()


func _repay(amount: float) -> Dictionary:
	amount = minf(amount, loan)
	if amount <= 0.0:
		return _no("you owe nothing")
	if amount > cash:
		return _no("you do not have enough cash")
	loan -= amount
	_book("Paid back uncle", -amount)
	if not ending.is_empty() and phase == Phase.SUMMARY:
		ending = _judge_run()
	event.emit(&"repaid", {"left": loan})
	return _yes()


## Day 21: the shop, the money and the people, looked at together.
func _judge_run() -> Dictionary:
	var friends: Array[String] = []
	var cold: Array[String] = []
	for id: String in regulars:
		if regulars[id].trust >= 0.65:
			friends.append(Regulars.CAST[id].name)
		elif regulars[id].trust < 0.35:
			cold.append(Regulars.CAST[id].name)
	var paid := loan <= 0.0
	var title := "A shop that belongs here"
	if not paid and friends.size() < 2:
		title = "Still finding your feet"
	elif not paid:
		title = "Rich in friends"
	elif friends.size() < 2:
		title = "A good business"
	return {"title": title, "paid": paid, "left": loan, "friends": friends, "cold": cold,
		"earned": history.reduce(func(a: float, h: Dictionary) -> float: return a + h.profit, 0.0) + stats.profit,
		"room": layout.comfort(), "name": reputation, "kind": PlaceStyle.title(self)}


# --- Tea --------------------------------------------------------------------

func _start_hold(player: int, what: String) -> Dictionary:
	if what in ["water", "milk"] and pot.volume() >= 0.999:
		return _no("the pot is full")
	if what == "milk" and stock.amount("milk") < 1.0:
		return _short("milk")
	if what == "pour":
		if pot.volume() <= 0.02:
			return _no("the pot is empty")
		if cups.size() >= SHELF_MAX:
			return _no("no room for more cups")
	_holding[player] = what
	event.emit(&"hold", {"what": what})
	return _yes()


func _stop_hold(player: int) -> Dictionary:
	var what: String = _holding.get(player, "")
	_holding.erase(player)
	if what != "":
		event.emit(&"release", {"what": what})
	if what == "pour" and cup_fill >= 0.7:
		_finish_cup()
	return _yes()


func _tick_holding(dt: float) -> void:
	for player: int in _holding.keys():
		match _holding[player]:
			"water":
				if pot.add_water(0.3 * dt) <= 0.0:
					_stop_hold(player)
			"milk":
				var room := minf(0.3 * dt, 1.0 - pot.volume())
				var got := stock.take("milk", maxf(room, 0.0) * Stock.POT_MILK)
				stats.costs += got.cost
				var added := pot.add_milk(got.qty / Stock.POT_MILK)
				if added <= 0.0:
					if stock.amount("milk") < 1.0:
						event.emit(&"ran_out", {"item": "milk"})
					_stop_hold(player)
			"pour":
				if pot.volume() > 0.02:
					_pour_tea = pot.judge()
					_pour_tea.kind = "black" if pot.is_black() else "tea"
				var taken := pot.take(0.65 * dt / TeaPot.CUPS)
				cup_fill += taken * TeaPot.CUPS
				if cup_fill >= 1.2 or taken <= 0.0:
					_stop_hold(player)


func _finish_cup() -> void:
	var score: float = _pour_tea.score
	var note: String = _pour_tea.note
	if cup_fill > 1.04:
		score -= 0.12
		note = "spilled over the saucer" if note == "" else note
		event.emit(&"spill", {})
	elif cup_fill < 0.82:
		score -= 0.08
		note = "a short cup" if note == "" else note
	cups.append({"kind": _pour_tea.kind, "score": clampf(score, 0.0, 1.0), "note": note,
		"fill": minf(cup_fill, 1.0), "made": clock})
	cup_fill = 0.0
	event.emit(&"cup_ready", {"score": score})


func _add_spoon(what: String, amount: float) -> Dictionary:
	if pot.volume() <= 0.02:
		return _no("put some water in first")
	if stock.amount(what) < amount:
		return _short(what)
	if what == "leaves":
		pot.leaves += 1.0
	else:
		pot.sugar += 1.0
	_use({what: amount})
	event.emit(&"spoon", {"what": what})
	return _yes()


# --- Momo -------------------------------------------------------------------

## Asked before the hand starts, so nobody traces a whole momo for nothing.
func can_fold() -> Dictionary:
	if not menu.has("momo"):
		return _no("you have not learned momo yet. The neighbour shows you tomorrow")
	if raw_momo.size() >= RAW_MAX:
		return _no("the tray is full, steam these first")
	var gap := stock.missing(Stock.MOMO)
	return _yes() if gap == "" else _short(gap)


func _fold(score: float) -> Dictionary:
	var can := can_fold()
	if not can.ok:
		return can
	var made := mini(mini(fold_yield(), RAW_MAX - raw_momo.size()), stock.portions(Stock.MOMO))
	for i in made:
		raw_momo.append(clampf(score, 0.0, 1.0))
	_use(Stock.MOMO, made)
	var before := fold_yield()
	if score >= 0.6:
		folds_done += 1
	event.emit(&"folded", {"score": score, "made": made, "level_up": fold_yield() > before})
	return _yes()


func _load_steamer() -> Dictionary:
	if raw_momo.is_empty():
		return _no("fold some momo first")
	if steamer.lid:
		return _no("lift the lid first")
	if not steamer.can_load():
		return _no("plate the momo inside first" if steamer.doneness >= 0.92 else "let the batch inside finish first")
	while not raw_momo.is_empty() and steamer.folds.size() < Steamer.CAPACITY:
		steamer.folds.append(raw_momo.pop_back())
	event.emit(&"loaded", {})
	return _yes()


func _plate_momo() -> Dictionary:
	if steamer.lid:
		return _no("lift the lid first")
	if steamer.folds.is_empty():
		return _no("the steamer is empty")
	if steamer.doneness < 0.15:
		return _no("those are raw, steam them first")
	var moving := mini(PLATE - part_plate.size(), steamer.folds.size())
	if part_plate.size() + moving == PLATE and plates.size() >= SHELF_MAX:
		return _no("no room for more plates")
	for i in moving:
		part_plate.append({"fold": steamer.folds.pop_back(), "made": clock,
			"raw": clampf((0.92 - steamer.doneness) * 2.5, 0.0, 1.0),
			"torn": clampf((steamer.doneness - 1.6) * 0.8, 0.0, 0.8)})
	if part_plate.size() < PLATE:
		event.emit(&"part_plated", {"count": part_plate.size()})
		return _yes()
	# The worst momo decides rawness and tearing; folds and warmth are averaged.
	var plate := {"kind": "momo", "fold": 0.0, "achar": false, "made": 0.0, "raw": 0.0, "torn": 0.0}
	for m in part_plate:
		plate.fold += m.fold / PLATE
		plate.made += m.made / PLATE
		plate.raw = maxf(plate.raw, m.raw)
		plate.torn = maxf(plate.torn, m.torn)
	plates.append(plate)
	part_plate.clear()
	event.emit(&"plated", {})
	return _yes()


func _add_achar() -> Dictionary:
	for p in plates:
		if p.kind == "momo" and not p.achar:
			if stock.amount("vegetables") < Stock.ACHAR:
				return _short("vegetables")
			_use({"vegetables": Stock.ACHAR})
			p.achar = true
			event.emit(&"spoon", {"what": "achar"})
			return _yes()
	return _no("no plate is waiting for achar")


# --- Hands and tables -------------------------------------------------------

## Whether one of these stands ready on the counter.
func ready(kind: String) -> bool:
	return _shelf_of(kind).any(func(i: Dictionary) -> bool: return i.kind == kind) or in_display(kind) > 0


## Ready-made things sold straight from the glass case.
func in_display(kind: String) -> int:
	return floori(stock.amount(kind)) if Dishes.ALL[kind].shelf == "display" and layout.count("display") > 0 else 0


## Where to stand to pick this up.
func pickup(kind: String) -> Vector2:
	if in_display(kind) > 0:
		return ShopLayout.front(layout.first("display"))
	return Vector2(2.0 if Dishes.ALL[kind].shelf == "cups" else 4.05, 1.1)


func _shelf_of(kind: String) -> Array[Dictionary]:
	return cups if Dishes.ALL[kind].shelf == "cups" else plates


func _take(player: int, kind: String) -> Dictionary:
	if not held(player).is_empty():
		return _no("your hands are full")
	var shelf := _shelf_of(kind)
	var at := shelf.find_custom(func(i: Dictionary) -> bool: return i.kind == kind)
	if at < 0 and in_display(kind) > 0:
		_use(Dishes.ALL[kind].needs)
		hands[player] = {"kind": kind, "score": 0.86, "note": "", "made": clock}
		event.emit(&"picked", {"player": player})
		return _yes()
	if at < 0:
		return _no("nothing is ready")
	hands[player] = shelf[at]
	shelf.remove_at(at)
	event.emit(&"picked", {"kind": hands[player].kind})
	return _yes()


func _put_back(player: int) -> Dictionary:
	var item := held(player)
	if item.is_empty():
		return _no("your hands are empty")
	if item.kind == "dirty":
		return _no("take it to the basin")
	var shelf := _shelf_of(item.kind)
	if shelf.size() >= SHELF_MAX:
		return _no("no room on the counter")
	shelf.push_front(item)
	hands[player] = {}
	event.emit(&"put", {})
	return _yes()


func _collect(player: int, seat: int) -> Dictionary:
	if not dirty_seats.has(seat):
		return _no("nothing to clear")
	if not held(player).is_empty():
		return _no("your hands are full")
	hands[player] = {"kind": "dirty", "was": dirty_seats[seat]}
	dirty_seats.erase(seat)
	event.emit(&"picked", {"kind": "dirty"})
	return _yes()


func _basin(player: int) -> Dictionary:
	if held(player).is_empty():
		return _no("nothing to wash")
	hands[player] = {}
	event.emit(&"splash", {})
	return _yes()


func _serve(player: int, id: int) -> Dictionary:
	var c := find_customer(id)
	var item := held(player)
	if c == null or c.state != Customer.State.WAITING:
		return _no("they are not waiting for food")
	if item.is_empty():
		return _no("you are not carrying anything")
	if item.kind != c.order:
		return _no("they ordered %s" % Dishes.ALL[c.order].name.to_lower())
	var q := judge_item(item)
	hands[player] = {}
	var wait := c.patience_left()
	c.satisfaction = clampf(0.65 * q.score + 0.35 * clampf(wait * 1.6, 0.0, 1.0) + Dishes.value(c.order, c.price), 0.0, 1.0)
	c.comment = _comment(q, wait)
	c.state = Customer.State.EATING
	c.timer = Dishes.ALL[c.order].eat
	event.emit(&"served", {"customer": id, "score": q.score, "word": Quality.word(q.score), "note": q.note})
	return _yes()


func _comment(q: Dictionary, wait: float) -> String:
	if q.note != "" and q.score < 0.8:
		return q.note.capitalize() if q.note.length() < 2 else q.note[0].to_upper() + q.note.substr(1) + "."
	if wait < 0.25:
		return "Good, but I nearly gave up waiting."
	if q.score >= 0.88:
		return ["Mitho chha!", "Just like home.", "I am bringing my friends."][rng.randi() % 3]
	return ["Not bad at all.", "Good. I will come again."][rng.randi() % 2]


# --- Customers --------------------------------------------------------------

func _tick_arrivals(dt: float) -> void:
	if to_arrive == 0:
		return
	_next_arrival -= dt
	if _next_arrival > 0.0:
		return
	to_arrive -= 1
	_next_arrival = minf(_gap, 26.0) * pace * rng.randf_range(0.7, 1.3)
	var c := Customer.new()
	c.id = _next_id
	_next_id += 1
	c.group = _who_comes()
	c.look = rng.randi() % 6
	c.display_name = Customer.GROUPS[c.group].names[rng.randi() % 4]
	for id: String in _coming:
		if _coming[id] == to_arrive:
			c.regular = id
			c.group = Regulars.CAST[id].group
			c.look = Regulars.CAST[id].look
			c.display_name = Regulars.CAST[id].name
	c.smokes = c.regular == "deepak" or rng.randf() < Customer.SMOKERS[c.group]
	var g: Dictionary = Customer.GROUPS[c.group]
	c.patience_max = g.patience * (2.0 if day == 1 and c.regular != "" else 1.0) * (1.25 if c.regular != "" else 1.0) * lerpf(1.0, pace, 0.5) * (1.0 + 0.03 * layout.comfort())
	c.patience = c.patience_max
	c.pos = layout.street_in()
	c.path = layout.find_path(c.pos, ShopLayout.QUEUE_SPOT)
	customers.append(c)
	event.emit(&"arrived", {"customer": c.id})


func _tick_customer(c: Customer, dt: float) -> void:
	var arrived := _walk(c, dt)
	c.cheer = maxf(c.cheer - dt, 0.0)
	match c.state:
		Customer.State.QUEUE:
			if not arrived:
				return
			var seat := _free_seat()
			if seat >= 0:
				c.seat = seat
				c.state = Customer.State.ENTERING
				c.path = layout.find_path(c.pos, layout.seats[seat].approach)
				event.emit(&"door", {})
			else:
				_lose_patience(c, dt * 1.3)
		Customer.State.ENTERING:
			if arrived:
				c.pos = layout.seats[c.seat].pos
				c.facing = (layout.seats[c.seat].table - c.pos).normalized()
				c.state = Customer.State.ORDERING
				c.timer = 2.0
		Customer.State.ORDERING:
			c.timer -= dt
			if c.timer <= 0.0:
				_order(c)
		Customer.State.WAITING:
			_lose_patience(c, dt)
		Customer.State.EATING:
			c.timer -= dt
			if c.timer <= 0.0:
				if _asks_credit(c):
					c.state = Customer.State.ASKING
					c.timer = 25.0
					event.emit(&"credit_asked", {"customer": c.id})
				elif c.smokes and smoking == "inside":
					c.state = Customer.State.SMOKING
					c.timer = 10.0
					c.satisfaction = minf(c.satisfaction + 0.05, 1.0)
				else:
					_bothered(c)
					_pay(c)
		Customer.State.SMOKING:
			c.timer -= dt
			if c.timer <= 0.0:
				_pay(c)
		Customer.State.SMOKING_OUT:
			if arrived:
				c.facing = Vector2(0.3, 1.0).normalized()
				c.timer -= dt
				if c.timer <= 0.0:
					_send_home(c)
		Customer.State.TO_POOL:
			if arrived:
				c.state = Customer.State.PLAYING
				c.timer = 20.0
				_book("Pool table", POOL_PRICE)
				stats.fun += POOL_PRICE
				event.emit(&"pool", {"customer": c.id, "amount": POOL_PRICE})
		Customer.State.PLAYING:
			c.facing = (layout.find(c.table).pos - c.pos).normalized()
			c.timer -= dt
			if c.timer <= 0.0:
				_send_home(c)
		Customer.State.ASKING:
			c.timer -= dt
			if c.timer <= 0.0:
				_answer_credit(c.id, false)
		Customer.State.LEAVING:
			if arrived:
				c.state = Customer.State.GONE


func _walk(c: Customer, dt: float) -> bool:
	var step := WALK_SPEED * dt
	while step > 0.0 and not c.path.is_empty():
		var to := c.path[0] - c.pos
		var d := to.length()
		if d > 0.001:
			c.facing = to / d
		if d <= step:
			c.pos = c.path[0]
			c.path.remove_at(0)
			step -= d
		else:
			c.pos += to / d * step
			step = 0.0
	return c.path.is_empty()


func _free_seat() -> int:
	var free: Array[int] = []
	for i in layout.seats.size():
		if dirty_seats.has(i):
			continue
		var taken := false
		for c in customers:
			taken = taken or (c.seat == i and c.state != Customer.State.LEAVING)
		if not taken:
			free.append(i)
	return -1 if free.is_empty() else free[rng.randi() % free.size()]


func _lose_patience(c: Customer, dt: float) -> void:
	c.patience -= dt
	if c.patience > 0.0:
		return
	c.satisfaction = 0.0
	c.comment = "I waited and waited." if c.seat >= 0 else "No clean place to sit."
	stats.lost += 1
	stats.lost_value += c.price if c.order != "" else 60.0
	if c.order != "" and c.seat >= 0 and not _could_make(c.order):
		stats.no_stock += 1
	_record(c)
	event.emit(&"walked_out", {"customer": c.id})
	_send_home(c)


func _pay(c: Customer, credit := false) -> void:
	var price := c.price
	var tip := 0.0
	if c.satisfaction >= 0.85 and not credit:
		tip = roundf(price * 0.1 / 5.0) * 5.0 * Calendar.tips(day)
	if credit:
		regulars[c.regular].debt += price
		stats.credit += price
	else:
		_book("Sales", price)
	_book("Tips", tip)
	stats.revenue += price
	stats.tips += tip
	stats.served += 1
	stats.satisfaction += c.satisfaction
	if c.satisfaction < 0.5:
		stats.poor += 1
	dirty_seats[c.seat] = c.order
	_record(c)
	if not credit:
		event.emit(&"paid", {"customer": c.id, "amount": price + tip, "tip": tip})
	if c.regular != "":
		_remember(c)
	_after_meal(c)


const POOL_PRICE := 40.0


## Which kind of person walks in, given what kind of place this is.
func _who_comes() -> String:
	var who: Dictionary = PlaceStyle.ALL[PlaceStyle.of(self)].who
	var on := offered()
	var weights := {}
	var total := 0.0
	for group: String in who:
		if on.any(func(d: String) -> bool: return Dishes.TASTE[group].has(d)):
			weights[group] = who[group]
			total += who[group]
	var pick := rng.randf() * total
	for group: String in weights:
		pick -= weights[group]
		if pick <= 0.0:
			return group
	return "worker"


## Smoke at the next table spoils the meal of someone who does not smoke.
func _bothered(c: Customer) -> void:
	if c.smokes:
		if smoking == "no":
			c.satisfaction = maxf(c.satisfaction - 0.04, 0.0)
	elif customers.any(func(o: Customer) -> bool: return o.state == Customer.State.SMOKING):
		c.satisfaction = maxf(c.satisfaction - 0.08, 0.0)
		stats.smoke += 1


## Some people stay a little: a game of pool, or a cigarette on the pavement.
func _after_meal(c: Customer) -> void:
	if c.satisfaction >= 0.5 and rng.randf() < 0.5:
		for o in layout.objects:
			if o.kind != "pool_table":
				continue
			for side in 2:
				if not customers.any(func(p: Customer) -> bool: return p.table == o.id and p.side == side and p.state in [Customer.State.TO_POOL, Customer.State.PLAYING]):
					_stand_up(c)
					c.table = o.id
					c.side = side
					c.state = Customer.State.TO_POOL
					c.path = layout.find_path(c.pos, ShopLayout.point_at(o, Furniture.KINDS.pool_table.spots[side]))
					return
	if c.smokes and smoking == "outside":
		_stand_up(c)
		c.state = Customer.State.SMOKING_OUT
		c.timer = 10.0
		var spot := Vector2(3.9 - 0.55 * (c.id % 4), 5.5)
		c.path = layout.find_path(c.pos, spot)
		return
	_send_home(c)


func _stand_up(c: Customer) -> void:
	if c.seat >= 0:
		c.pos = layout.seats[c.seat].approach
	c.seat = -1


func _record(c: Customer) -> void:
	stats.comments.append({"name": c.display_name, "text": c.comment, "score": c.satisfaction})


func _send_home(c: Customer) -> void:
	if c.seat >= 0 and c.is_seated():
		c.pos = layout.seats[c.seat].approach
	c.state = Customer.State.LEAVING
	c.path = layout.find_path(c.pos, layout.street_out())


# --- Helpers ----------------------------------------------------------------

## The only place cash changes.
func _book(what: String, amount: float) -> void:
	if amount == 0.0:
		return
	cash += amount
	if not ledger.is_empty() and ledger[-1].day == day:
		for i in range(ledger.size() - 1, -1, -1):
			if ledger[i].day != day:
				break
			if ledger[i].what == what:
				ledger[i].amount += amount
				return
	ledger.append({"day": day, "what": what, "amount": amount})


func _use(needs: Dictionary, times := 1) -> void:
	for item: String in needs:
		stats.costs += stock.take(item, needs[item] * times).cost


func _short(item: String) -> Dictionary:
	return _no("no %s left. Buy more at the supply shelf" % Stock.ITEMS[item].name.to_lower() if phase == Phase.PREP \
		else "no %s left. The kirana next door sells it" % Stock.ITEMS[item].name.to_lower())


func _could_make(order: String) -> bool:
	if ready(order):
		return true
	if order == "tea" and pot.volume() > 0.15:
		return true
	if order != "momo":
		return missing_for(order) == "" and stock.has(Dishes.ALL[order].needs)
	return raw_momo.size() + steamer.folds.size() + part_plate.size() >= PLATE \
		or stock.portions(Stock.MOMO) >= PLATE


func _yes() -> Dictionary:
	return {"ok": true, "why": ""}


func _no(why: String) -> Dictionary:
	return {"ok": false, "why": why}
