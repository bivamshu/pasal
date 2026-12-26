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
const ARRIVAL_GAP := 21.0
const COST_MILK := 68.0  ## a full pot of milk, 600 ml at Rs114 a litre
const COST_LEAVES := 2.5
const COST_SUGAR := 1.0
const COST_MOMO := 15.0

var layout := ShopLayout.new()
var rng := RandomNumberGenerator.new()
var day := 1
var phase := Phase.PREP
var cash := 500.0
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
var _next_id := 1
var _pour_tea := {"score": 0.0, "note": ""}  ## judged while pouring, as the pot may run dry


func _init(seed_value := 0) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	hands[0] = {}
	_reset_stats()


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
			return _add_spoon("leaves", COST_LEAVES)
		&"add_sugar":
			return _add_spoon("sugar", COST_SUGAR)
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
	var cold := clampf((age - 40.0) / 90.0, 0.0, 0.6)
	if cold > 0.15:
		note = "gone cold"
	return {"score": clampf(score - cold, 0.0, 1.0), "note": note}


# --- Day flow ---------------------------------------------------------------

func _open_shop() -> Dictionary:
	if phase != Phase.PREP:
		return _no("already open")
	phase = Phase.OPEN
	to_arrive = clampi(6 + 2 * (day - 1) + roundi((reputation - 0.5) * 4.0), 4, 16)
	stats.expected = to_arrive
	_next_arrival = 2.0
	event.emit(&"opened", {})
	return _yes()


func _close_day() -> void:
	phase = Phase.SUMMARY
	var waste := 0.0
	waste += raw_momo.size() * COST_MOMO + (steamer.folds.size() + part_plate.size()) * COST_MOMO
	waste += plates.size() * PLATE * COST_MOMO + cups.size() * 12.0
	waste += pot.milk * COST_MILK
	stats.waste = roundf(waste)
	stats.profit = stats.revenue + stats.tips - stats.costs
	if stats.served + stats.lost > 0:
		var today: float = stats.satisfaction / (stats.served + stats.lost)
		reputation = clampf(lerpf(reputation, today, 0.5), 0.0, 1.0)
	stats.lever = _biggest_lever()
	event.emit(&"closed", stats)


func _next_day() -> Dictionary:
	if phase != Phase.SUMMARY:
		return _no("today is not over")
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
	event.emit(&"new_day", {"day": day})
	return _yes()


func _reset_stats() -> void:
	stats = {
		"served": 0, "lost": 0, "revenue": 0.0, "tips": 0.0, "costs": 0.0, "waste": 0.0,
		"boil_overs": 0, "satisfaction": 0.0, "lost_value": 0.0, "poor": 0, "comments": [],
		"expected": 0, "profit": 0.0, "lever": "",
	}


func _biggest_lever() -> String:
	var options: Array[Dictionary] = [
		{"value": stats.lost_value, "text": "%d customers left hungry. That is Rs%d walking down the street." % [stats.lost, stats.lost_value]},
		{"value": stats.waste, "text": "Rs%d of food was left over at closing." % stats.waste},
		{"value": stats.poor * 60.0, "text": "%d customers were unhappy with the food." % stats.poor},
		{"value": stats.boil_overs * 45.0, "text": "The tea boiled over %d times. Listen for the milk rising." % stats.boil_overs},
	]
	var best := {"value": 40.0, "text": "A clean day. The street is starting to talk about you."}
	for o in options:
		if o.value > best.value:
			best = o
	return best.text


# --- Tea --------------------------------------------------------------------

func _start_hold(player: int, what: String) -> Dictionary:
	if what in ["water", "milk"] and pot.volume() >= 0.999:
		return _no("the pot is full")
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
				var added := pot.add_milk(0.3 * dt)
				_spend(added * COST_MILK)
				if added <= 0.0:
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


func _add_spoon(what: String, cost: float) -> Dictionary:
	if pot.volume() <= 0.02:
		return _no("put some water in first")
	if what == "leaves":
		pot.leaves += 1.0
	else:
		pot.sugar += 1.0
	_spend(cost)
	event.emit(&"spoon", {"what": what})
	return _yes()


# --- Momo -------------------------------------------------------------------

func _fold(score: float) -> Dictionary:
	if raw_momo.size() >= RAW_MAX:
		return _no("the tray is full")
	var made := mini(fold_yield(), RAW_MAX - raw_momo.size())
	for i in made:
		raw_momo.append(clampf(score, 0.0, 1.0))
	_spend(made * COST_MOMO)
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
	var busier := 1.0 - 0.05 * minf(day - 1, 7)
	_next_arrival = ARRIVAL_GAP * pace * busier * rng.randf_range(0.75, 1.25)
	var c := Customer.new()
	c.id = _next_id
	_next_id += 1
	# The first visitor is always an elder who wants tea and has all the time in the world.
	c.group = "elder" if c.id == 1 else Customer.GROUPS.keys()[rng.randi() % 4]
	var g: Dictionary = Customer.GROUPS[c.group]
	c.display_name = g.names[rng.randi() % 4]
	c.look = rng.randi() % 6
	c.order = "tea" if c.id == 1 or rng.randf() < g.tea else "momo"
	c.patience_max = g.patience * (2.0 if c.id == 1 else 1.0) * lerpf(1.0, pace, 0.5)
	c.patience = c.patience_max
	c.pos = ShopLayout.STREET_IN
	c.path = layout.find_path(c.pos, ShopLayout.QUEUE_SPOT)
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
	_record(c)
	event.emit(&"walked_out", {"customer": c.id})
	_send_home(c)


func _pay(c: Customer) -> void:
	var price: int = PRICES[c.order]
	var tip := 0.0
	if c.satisfaction >= 0.85:
		tip = roundf(price * 0.1 / 5.0) * 5.0
	cash += price + tip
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

func _spend(amount: float) -> void:
	cash -= amount
	stats.costs += amount


func _yes() -> Dictionary:
	return {"ok": true, "why": ""}


func _no(why: String) -> Dictionary:
	return {"ok": false, "why": why}
