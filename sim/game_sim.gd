class_name GameSim
extends RefCounted
## Owns the whole game state. The view sends commands and listens to events; it never edits state.
## Every command names a player, so a second player can be added later without a rewrite.

signal event(kind: StringName, data: Dictionary)

enum Phase { PREP, OPEN, SUMMARY }

const PRICES := {"tea": 30, "momo": 180}
const DISH_NAMES := {"tea": "Milk tea", "momo": "Chicken momo"}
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
const SAVE_VERSION := 1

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
var loan := 0.0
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
var _next_id := 1
var _pour_tea := {"score": 0.0, "note": ""}  ## judged while pouring, as the pot may run dry


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	hands[0] = {}
	_reset_stats()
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
	if phase == Phase.OPEN:
		_tick_arrivals(dt)
		for c in customers:
			_tick_customer(c, dt)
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
		&"take_cup":
			return _take(player, cups)
		&"take_plate":
			return _take(player, plates)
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
			return _place(args.kind, args.pos, args.turn)
		&"move":
			return _move(args.id, args.pos, args.turn)
		&"sell":
			return _sell(args.id)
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
	var score: float = item.score
	var note: String = item.note
	var cold := clampf((age - 60.0) / 140.0, 0.0, 0.6)
	if cold > 0.15:
		note = "gone cold"
	return {"score": clampf(score - cold, 0.0, 1.0), "note": note}


# --- Day flow ---------------------------------------------------------------

func _open_shop() -> Dictionary:
	if phase != Phase.PREP:
		return _no("already open")
	phase = Phase.OPEN
	to_arrive = expected_visitors()
	stats.expected = to_arrive
	_next_arrival = 2.0
	_gap = SERVICE_SECONDS / to_arrive
	event.emit(&"opened", {})
	return _yes()


## About how many people will come today, from the shop's name, its looks and its age.
func expected_visitors() -> int:
	var n := 6.0 + 1.3 * minf(day - 1, 7) + (reputation - 0.5) * 10.0 + layout.comfort() * 0.35
	return clampi(roundi(n), 4, 24)


func days_to_rent() -> int:
	return WEEK - 1 - (day - 1) % WEEK


func has_fridge() -> bool:
	return layout.count("fridge") > 0


func _close_day() -> void:
	phase = Phase.SUMMARY
	var momo := raw_momo.size() + steamer.folds.size() + part_plate.size() + plates.size() * PLATE
	var tea := cups.size() + floori(pot.volume() * TeaPot.CUPS)
	stats.waste = roundf(minf(momo * COST_MOMO + tea * COST_CUP, stats.costs))
	var left: Array[String] = []
	if momo > 0:
		left.append("%d momo" % momo)
	if tea > 0:
		left.append("%d cup%s of tea" % [tea, "" if tea == 1 else "s"])
	stats.leftover = " and ".join(left)
	var gone := stock.spoil(day, has_fridge())
	stats.spoiled = roundf(gone.value)
	stats.spoiled_names = gone.names
	stats.profit = roundf(stats.revenue + stats.tips - stats.costs - stats.spoiled)
	if stats.served + stats.lost > 0:
		var today: float = stats.satisfaction / (stats.served + stats.lost)
		reputation = clampf(lerpf(reputation, today, 0.35), 0.0, 1.0)
	if days_to_rent() == 0:
		_pay_rent()
	if loan > 0.0 and cash > loan + 900.0:
		_book("Paid back uncle", -loan)
		loan = 0.0
	stats.lever = _biggest_lever()
	history.append({"day": day, "served": stats.served, "expected": stats.expected, "profit": stats.profit,
		"tea": stats.wanted.tea, "momo": stats.wanted.momo, "rent": stats.rent_paid})
	event.emit(&"closed", stats)


func _pay_rent() -> void:
	stats.rent = RENT + arrears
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
	loan = 0.0
	stock = Stock.new()
	for item: String in ["leaves", "sugar", "flour"]:
		stock.add(item, 1, 0.0, day)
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
	_reset_stats()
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
		"expected": 0, "profit": 0.0, "lever": "", "wanted": {"tea": 0, "momo": 0}, "spoiled": 0.0,
		"spoiled_names": [], "bought": 0.0, "rent": 0.0, "rent_paid": 0.0, "evicted": false, "leftover": "",
		"no_stock": 0,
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
		prices[item] = roundf(Stock.ITEMS[item].price * rng.randf_range(0.92, 1.1))


func price_of(item: String, kirana: bool) -> float:
	return roundf(prices[item] * (KIRANA if kirana else 1.0))


func _buy(items: Dictionary, kirana: bool) -> Dictionary:
	if not kirana and phase != Phase.PREP:
		return _no("the market is only open in the morning")
	var total := 0.0
	var packs := 0
	for item: String in items:
		if not Stock.ITEMS.has(item) or items[item] < 0:
			return _no("they do not sell that")
		total += price_of(item, kirana) * items[item]
		packs += items[item]
	if packs == 0:
		return _no("choose something first")
	if total > cash:
		return _no("you do not have enough cash")
	for item: String in items:
		if items[item] > 0:
			stock.add(item, items[item], price_of(item, kirana), day)
	_book("Kirana" if kirana else "Market", -total)
	stats.bought += total
	if not kirana:
		last_order = items.duplicate()
	event.emit(&"bought", {"total": total})
	return _yes()


func _may_furnish() -> Dictionary:
	return _yes() if phase == Phase.PREP else _no("furniture moves only while the shop is closed")


func _place(kind: String, pos: Vector2, turn: int) -> Dictionary:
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
	layout.place(kind, pos, turn)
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


# --- Saving -----------------------------------------------------------------

const _SAVED: Array[String] = ["day", "phase", "cash", "reputation", "pace", "clock", "folds_done", "arrears",
	"missed_rents", "loan", "cup_fill", "prices", "last_order", "stats", "ledger", "history", "cups", "plates", "part_plate", "raw_momo"]
const _SAVED_POT: Array[String] = ["water", "milk", "leaves", "sugar", "flame_level", "temp", "foam", "strength", "boil_overs", "age"]
const _SAVED_STEAMER: Array[String] = ["folds", "flame_level", "temp", "lid", "doneness"]


## Only between services: with the shop open there are people in the middle of things.
func can_save() -> bool:
	return phase != Phase.OPEN


func to_data() -> Dictionary:
	var d := {"version": SAVE_VERSION, "layout": layout.to_data(), "stock": stock.batches.duplicate(true),
		"next_id": _next_id, "pot": {}, "steamer": {}}
	for k in _SAVED:
		d[k] = get(k)
	for k in _SAVED_POT:
		d.pot[k] = pot.get(k)
	for k in _SAVED_STEAMER:
		d.steamer[k] = steamer.get(k)
	return d.duplicate(true)


## Returns false, and changes nothing, if the data is not a save this version understands.
func from_data(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != SAVE_VERSION:
		return false
	for k in _SAVED + ["layout", "stock", "next_id", "pot", "steamer"]:
		if not d.has(k):
			return false
	for k in _SAVED:
		_restore(self, k, d[k])
	for k in _SAVED_POT:
		_restore(pot, k, d.pot.get(k, pot.get(k)))
	for k in _SAVED_STEAMER:
		_restore(steamer, k, d.steamer.get(k, steamer.get(k)))
	stock.batches.assign(d.stock.duplicate(true))
	for b in stock.batches:
		b.day = int(b.day)
	_next_id = int(d.next_id)
	layout.from_data(d.layout)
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
	cups.append({"kind": "tea", "score": clampf(score, 0.0, 1.0), "note": note,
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
		if not p.achar:
			if stock.amount("vegetables") < Stock.ACHAR:
				return _short("vegetables")
			_use({"vegetables": Stock.ACHAR})
			p.achar = true
			event.emit(&"spoon", {"what": "achar"})
			return _yes()
	return _no("no plate is waiting for achar")


# --- Hands and tables -------------------------------------------------------

func _take(player: int, shelf: Array[Dictionary]) -> Dictionary:
	if not held(player).is_empty():
		return _no("your hands are full")
	if shelf.is_empty():
		return _no("nothing is ready")
	hands[player] = shelf.pop_front()
	event.emit(&"picked", {"kind": hands[player].kind})
	return _yes()


func _put_back(player: int) -> Dictionary:
	var item := held(player)
	if item.is_empty():
		return _no("your hands are empty")
	if item.kind == "dirty":
		return _no("take it to the basin")
	var shelf := cups if item.kind == "tea" else plates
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
		return _no("they ordered %s" % DISH_NAMES[c.order].to_lower())
	var q := judge_item(item)
	hands[player] = {}
	var wait := c.patience_left()
	c.satisfaction = clampf(0.65 * q.score + 0.35 * clampf(wait * 1.6, 0.0, 1.0), 0.0, 1.0)
	c.comment = _comment(q, wait)
	c.state = Customer.State.EATING
	c.timer = 9.0 if c.order == "tea" else 13.0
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
	# The first visitor is always an elder who wants tea and has all the time in the world.
	c.group = "elder" if c.id == 1 else Customer.GROUPS.keys()[rng.randi() % 4]
	var g: Dictionary = Customer.GROUPS[c.group]
	c.display_name = g.names[rng.randi() % 4]
	c.look = rng.randi() % 6
	c.order = "tea" if c.id == 1 or rng.randf() < g.tea else "momo"
	c.patience_max = g.patience * (2.0 if c.id == 1 else 1.0) * lerpf(1.0, pace, 0.5) * (1.0 + 0.03 * layout.comfort())
	c.patience = c.patience_max
	c.pos = ShopLayout.STREET_IN
	c.path = layout.find_path(c.pos, ShopLayout.QUEUE_SPOT)
	stats.wanted[c.order] += 1
	customers.append(c)
	event.emit(&"arrived", {"customer": c.id})


func _tick_customer(c: Customer, dt: float) -> void:
	var arrived := _walk(c, dt)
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
				c.state = Customer.State.WAITING
				event.emit(&"ordered", {"customer": c.id})
		Customer.State.WAITING:
			_lose_patience(c, dt)
		Customer.State.EATING:
			c.timer -= dt
			if c.timer <= 0.0:
				_pay(c)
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
	stats.lost_value += PRICES[c.order]
	if c.seat >= 0 and not _could_make(c.order):
		stats.no_stock += 1
	_record(c)
	event.emit(&"walked_out", {"customer": c.id})
	_send_home(c)


func _pay(c: Customer) -> void:
	var price: int = PRICES[c.order]
	var tip := 0.0
	if c.satisfaction >= 0.85:
		tip = roundf(price * 0.1 / 5.0) * 5.0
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
	event.emit(&"paid", {"customer": c.id, "amount": price + tip, "tip": tip})
	_send_home(c)


func _record(c: Customer) -> void:
	stats.comments.append({"name": c.display_name, "text": c.comment, "score": c.satisfaction})


func _send_home(c: Customer) -> void:
	if c.seat >= 0 and c.is_seated():
		c.pos = layout.seats[c.seat].approach
	c.state = Customer.State.LEAVING
	c.path = layout.find_path(c.pos, ShopLayout.STREET_OUT)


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
	if order == "tea":
		return not cups.is_empty() or pot.volume() > 0.15 or stock.amount("milk") > 50.0
	return not plates.is_empty() or raw_momo.size() + steamer.folds.size() + part_plate.size() >= PLATE \
		or stock.portions(Stock.MOMO) >= PLATE


func _yes() -> Dictionary:
	return {"ok": true, "why": ""}


func _no(why: String) -> Dictionary:
	return {"ok": false, "why": why}
