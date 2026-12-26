class_name Helper
extends RefCounted
## Someone you hire: Maya first, then waiters. They use the same commands as a player.

const ID := 9  ## the helper's player number
const NAME := "Maya"
const WAGE := 110.0  ## a day, paid with the rent
const FROM := 8
const SPEED := 1.45

## Waiters are quicker than Maya, look after the guests, and cost more.
const WAITERS := [
	{"id": 10, "name": "Bikash", "wage": 160.0, "speed": 1.8, "from": 5},
	{"id": 11, "name": "Sunita", "wage": 160.0, "speed": 1.8, "from": 5},
]

var id := ID
var name := NAME
var wage := WAGE
var speed := SPEED
var is_waiter := false
var home := Vector2(5.6, 1.6)
var hired := false
var pos := Vector2(5.6, 1.6)
var facing := Vector2(0, 1)
var path := PackedVector2Array()
var serves := true
var clears := true

var _next := ""  ## what to do on arrival: take, serve, collect, basin
var _target := 0
var _kind := ""
var _pause := 0.0


static func waiter(i: int) -> Helper:
	var h := Helper.new()
	var w: Dictionary = WAITERS[i]
	h.id = w.id
	h.name = w.name
	h.wage = w.wage
	h.speed = w.speed
	h.is_waiter = true
	h.home = Vector2(2.4 + i * 1.2, 1.6)
	h.pos = h.home
	return h


func reset() -> void:
	path.clear()
	_next = ""
	_target = 0
	pos = home


func tick(sim: GameSim, dt: float) -> void:
	if not path.is_empty():
		var to := path[0] - pos
		var step := speed * dt
		if to.length() > 0.001:
			facing = to.normalized()
		if to.length() <= step:
			pos = path[0]
			path.remove_at(0)
		else:
			pos += to.normalized() * step
		return
	_pause -= dt
	if _pause > 0.0:
		return
	_pause = 0.7 if not is_waiter else 0.45
	match _next:
		"take":
			_next = ""
			if _wants(sim, _target, _kind) and sim.command(id, &"take", {"kind": _kind}).ok:
				_go(sim, "serve", _target, sim.layout.seats[sim.find_customer(_target).seat].approach)
		"serve":
			_next = ""
			if not sim.command(id, &"serve", {"customer": _target}).ok:
				_go(sim, "return", 0, sim.pickup(sim.held(id).kind))
		"return":
			_next = ""
			if not sim.command(id, &"put_back").ok:
				sim.command(id, &"basin")
		"greet":
			_next = ""
			sim.command(id, &"greet", {"customer": _target})
		"collect":
			_next = ""
			if sim.command(id, &"collect", {"seat": _target}).ok:
				_go(sim, "basin", 0, Vector2(6.0, 1.1))
		"basin":
			_next = ""
			sim.command(id, &"basin")
		_:
			_choose(sim)


## The most useful thing: food that is ready first, then tables.
func _choose(sim: GameSim) -> void:
	if serves:
		var best: Customer = null
		for c in sim.customers:
			if _wants(sim, c.id, c.order) and not _taken(sim, "serve", c.id) and sim.ready(c.order) and (best == null or c.patience < best.patience):
				best = c
		if best != null:
			_kind = best.order
			_go(sim, "take", best.id, sim.pickup(best.order))
			return
	if clears:
		for seat: int in sim.dirty_seats:
			if not _taken(sim, "collect", seat):
				_go(sim, "collect", seat, sim.layout.seats[seat].approach)
				return
	if is_waiter:
		for c in sim.customers:
			if c.state == Customer.State.WAITING and not c.greeted and c.regular == "" and not _taken(sim, "greet", c.id):
				_go(sim, "greet", c.id, sim.layout.seats[c.seat].approach)
				return


## Whether a colleague is already on it.
func _taken(sim: GameSim, what: String, target: int) -> bool:
	for h in sim.crew():
		if h != self and h._target == target and (h._next == what or (what == "serve" and h._next == "take")):
			return true
	return false


func _wants(sim: GameSim, who: int, kind: String) -> bool:
	var c := sim.find_customer(who)
	return c != null and c.state == Customer.State.WAITING and c.order == kind and c.seat < sim.layout.seats.size()


func _go(sim: GameSim, what: String, target: int, to: Vector2) -> void:
	_next = what
	_target = target
	path = sim.layout.find_path(pos, to)
