class_name ShopLayout
extends RefCounted
## The room, its furniture and a 25 cm walking grid. Coordinates are metres: x across, y is depth (3D z).

const CELL := 0.25
const ROOM := Vector2(7.0, 5.0)
const DOOR := Vector2(5.0, 6.5)  ## x range of the opening in the front wall
const COUNTER_DEPTH := 0.65
const BODY := 0.18  ## half the width of a person
const ROOM_WIDTH := 6.0  ## each neighbouring room that is bought
const QUEUE_SPOT := Vector2(5.75, 5.9)
const REGION := Rect2i(-44, 0, 128, 32)
const RACK := Rect2(0.03, 3.85, 0.42, 1.0)  ## the supply shelf
const RACK_SPOT := Vector2(0.9, 4.35)
const SERVICE := Rect2(0, 0, 7.0, 1.4)  ## the counter and the space to stand at it
const DOORWAY := Rect2(4.95, 4.1, 1.6, 0.9)
const WOK := Rect2(6.36, 1.5, 0.64, 2.2)  ## the side counter for chopping and frying, once bought
const CHOP_SPOT := Vector2(6.05, 3.1)
const WOK_SPOT := Vector2(6.05, 2.1)
const COUNTER_SPOTS: Array[float] = [1.15, 2.0, 3.0, 4.05, 4.95, 6.25]
const START: Array = [["table", Vector2(1.25, 2.5), 0], ["table", Vector2(3.5, 2.5), 0], ["table", Vector2(2.5, 4.0), 0]]
## Walls for hanging things: 0 back, 1 left, 2 right, 3 front. taken: already in use by signs or the door.
const TAKEN := [[Vector2(2.4, 4.6)], [Vector2(1.9, 3.3)], [Vector2(4.1, 4.6)], [Vector2(4.8, 6.7)]]

var objects: Array[Dictionary] = []  ## id, kind, pos, turn, color. For wall things pos.x runs along wall number turn.
var seats: Array[Dictionary] = []  ## pos, table, approach, object
var wok_counter := false
var x0 := 0.0  ## the left and right walls. They move out when a neighbouring room is bought.
var x1 := ROOM.x
var look := Finishes.fresh()  ## part of the room to finish
var sign_text := "पसल"
var version := 0  ## goes up when anything moves, so the view knows to redraw

var _next_id := 1
var _grid := AStarGrid2D.new()


func _init() -> void:
	_grid.region = REGION
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	furnish_start()


func furnish_start() -> void:
	wok_counter = false
	x0 = 0.0
	x1 = ROOM.x
	objects.clear()
	for o: Array in START:
		objects.append({"id": _next_id, "kind": o[0], "pos": o[1], "turn": o[2], "color": 0})
		_next_id += 1
	_rebuild()
	version += 1


# --- Changing the room ------------------------------------------------------

func find(id: int) -> Dictionary:
	for o in objects:
		if o.id == id:
			return o
	return {}


func count(kind: String) -> int:
	return objects.filter(func(o: Dictionary) -> bool: return o.kind == kind).size()


## Nearest sensible place for something held over a floor point. Returns {pos, turn}.
func snap(kind: String, p: Vector2, turn: int) -> Dictionary:
	if not Furniture.is_wall(kind):
		return {"pos": p.snapped(Vector2(CELL, CELL) / 2.0), "turn": turn}
	var gaps: Array[float] = [p.y, p.x - x0, x1 - p.x, ROOM.y - p.y]
	var wall := gaps.find(gaps.min())
	var along := p.x if wall in [0, 3] else p.y
	var half: float = Furniture.KINDS[kind].size.x / 2.0
	along = clampf(snappedf(along, CELL / 2.0), wall_from(wall) + half, wall_to(wall) - half)
	return {"pos": Vector2(along, 0), "turn": wall}


## Why something cannot go here, or "". ignore: the object being moved.
func problem(kind: String, pos: Vector2, turn: int, ignore := -1) -> String:
	if Furniture.is_wall(kind):
		return _wall_problem(kind, pos.x, turn, ignore)
	var r := Furniture.rect_of(kind, pos, turn)
	if Furniture.KINDS[kind].get("single", false) and ignore < 0 and count(kind) > 0:
		return "one is enough"
	if not bounds().grow(0.01).encloses(r):
		return "outside the room"
	var flat := Furniture.is_flat(kind)
	for o in objects:
		if o.id != ignore and not Furniture.is_wall(o.kind) and Furniture.is_flat(o.kind) == flat:
			if Furniture.rect_of(o.kind, o.pos, o.turn).intersects(r):
				return "something is already there"
	if flat:
		return "too close to the counter" if r.position.y < COUNTER_DEPTH and r.end.x > 0.0 and r.position.x < ROOM.x else ""
	if r.intersects(SERVICE):
		return "leave room to work at the counter"
	if r.intersects(DOORWAY):
		return "that blocks the door"
	if r.intersects(RACK):
		return "the supply shelf is there"
	if wok_counter and r.intersects(WOK.grow_individual(0.6, 0, 0, 0)):
		return "leave room at the wok counter"
	# Try it out, and see whether everyone can still get everywhere.
	var before := objects
	objects = before.filter(func(o: Dictionary) -> bool: return o.id != ignore)
	objects.append({"id": 0, "kind": kind, "pos": pos, "turn": turn, "color": 0})
	_rebuild()
	var why := _blockage()
	objects = before
	_rebuild()
	return why


func place(kind: String, pos: Vector2, turn: int, color := 0) -> int:
	objects.append({"id": _next_id, "kind": kind, "pos": pos, "turn": turn, "color": color})
	_next_id += 1
	_rebuild()
	version += 1
	return _next_id - 1


func move(id: int, pos: Vector2, turn: int) -> void:
	var o := find(id)
	o.pos = pos
	o.turn = turn
	_rebuild()
	version += 1


func remove(id: int) -> void:
	objects = objects.filter(func(o: Dictionary) -> bool: return o.id != id)
	_rebuild()
	version += 1


func bounds() -> Rect2:
	return Rect2(x0, 0, x1 - x0, ROOM.y)


## Neighbouring rooms bought so far.
func rooms() -> int:
	return int(x0 < 0.0) + int(x1 > ROOM.x)


func wall_from(wall: int) -> float:
	return x0 if wall in [0, 3] else 0.0


func wall_to(wall: int) -> float:
	return x1 if wall in [0, 3] else ROOM.y


func kirana_spot() -> Vector2:
	return Vector2(x1 + 1.9, 5.65)


func bazaar_spot() -> Vector2:
	return Vector2(x0 - 1.9, 5.65)


func street_in() -> Vector2:
	return Vector2(x1 + 3.5, 6.9)


func street_out() -> Vector2:
	return Vector2(x0 - 3.5, 6.9)


func expand(side: String) -> void:
	if side == "left":
		x0 = -ROOM_WIDTH
	else:
		x1 = ROOM.x + ROOM_WIDTH
	_rebuild()
	version += 1


## The first piece of this kind, or {}.
func first(kind: String) -> Dictionary:
	for o in objects:
		if o.kind == kind:
			return o
	return {}


## A point given in the piece's own directions.
static func point_at(o: Dictionary, local: Vector2) -> Vector2:
	return o.pos + local.rotated(-o.turn * PI / 2)


## Where to stand to work at a station.
static func front(o: Dictionary) -> Vector2:
	return point_at(o, Vector2(0, Furniture.KINDS[o.kind].size.y / 2 + 0.33))


## How pleasant the room is, 0 to 10. Repeats of one thing count for less and less.
func comfort() -> float:
	var total := 0.0
	var seen := {}
	for o in objects:
		seen[o.kind] = seen.get(o.kind, 0) + 1
		total += Furniture.KINDS[o.kind].comfort / seen[o.kind]
	for part: String in Finishes.PARTS:
		if look[part] != Finishes.PARTS[part].start:
			total += Finishes.info(part, look[part]).price / 900.0
	return 10.0 * (1.0 - exp(-total / 9.0))


## What stands in the way of the side counter, or "".
func wok_problem() -> String:
	for o in objects:
		if not Furniture.is_wall(o.kind) and not Furniture.is_flat(o.kind):
			if Furniture.rect_of(o.kind, o.pos, o.turn).intersects(WOK.grow_individual(0.6, 0, 0, 0)):
				return "clear the right wall first, the counter goes there"
	return ""


func add_wok_counter() -> void:
	wok_counter = true
	_rebuild()
	version += 1


func to_data() -> Dictionary:
	var out: Array = []
	for o in objects:
		out.append([o.id, o.kind, o.pos.x, o.pos.y, o.turn, o.color])
	return {"objects": out, "next": _next_id, "wok": wok_counter, "x0": x0, "x1": x1, "look": look.duplicate(), "sign": sign_text}


func from_data(d: Dictionary) -> void:
	objects.clear()
	for o: Array in d.objects:
		if Furniture.KINDS.has(o[1]):
			objects.append({"id": int(o[0]), "kind": String(o[1]), "pos": Vector2(o[2], o[3]), "turn": int(o[4]), "color": int(o[5]) if o.size() > 5 else 0})
	_next_id = int(d.next)
	wok_counter = d.get("wok", false)
	x0 = d.get("x0", 0.0)
	x1 = d.get("x1", ROOM.x)
	look = Finishes.fresh()
	look.merge(d.get("look", {}), true)
	sign_text = d.get("sign", "पसल")
	_rebuild()
	version += 1


# --- Walking ----------------------------------------------------------------

func to_world(id: Vector2i) -> Vector2:
	return (Vector2(id) + Vector2(0.5, 0.5)) * CELL


func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func is_walkable(p: Vector2) -> bool:
	return _grid.is_in_boundsv(to_cell(p)) and not _blocked(p)


func nearest_walkable(p: Vector2) -> Vector2:
	return p if is_walkable(p) else to_world(_nearest_free(p))


func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id in _grid.get_id_path(_nearest_free(from), _nearest_free(to)):
		out.append(to_world(id))
	if not out.is_empty():
		out[out.size() - 1] = to
	return out


func _reaches(p: Vector2) -> bool:
	if not is_walkable(p):
		return false
	var c := _nearest_free(p)
	return to_world(c).distance_to(p) < 0.6 and not _grid.get_id_path(to_cell(QUEUE_SPOT), c).is_empty()


func _nearest_free(p: Vector2) -> Vector2i:
	var c := to_cell(p)
	if _grid.is_in_boundsv(c) and not _grid.is_point_solid(c):
		return c
	var best := c
	var best_d := INF
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var q := c + Vector2i(dx, dy)
			if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
				var d := to_world(q).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = q
	return best


func _blocked(p: Vector2) -> bool:
	if p.y < ROOM.y + 0.15 and (p.x < x0 + 0.2 or p.x > x1 - 0.2 or p.y < 0.2):
		return true
	if p.y < COUNTER_DEPTH + 0.2 and p.x > -BODY and p.x < ROOM.x + BODY:
		return true
	if absf(p.y - ROOM.y) < 0.2 and (p.x < DOOR.x + 0.15 or p.x > DOOR.y - 0.15):
		return true
	if RACK.grow(BODY).has_point(p):
		return true
	if wok_counter and WOK.grow(BODY).has_point(p):
		return true
	for o in objects:
		if Furniture.is_wall(o.kind) or Furniture.is_flat(o.kind):
			continue
		if Furniture.rect_of(o.kind, o.pos, o.turn).grow(BODY - 0.03).has_point(p):
			return true
	return false


func _rebuild() -> void:
	# Whole blocks at a time, as this runs on every move of the mouse while arranging.
	_grid.fill_solid_region(REGION, false)
	var inside := Rect2(REGION.position.x * CELL, 0, REGION.size.x * CELL, ROOM.y + 0.15)
	_fill(Rect2(inside.position.x, 0, x0 + 0.2 - inside.position.x, inside.size.y))
	_fill(Rect2(x1 - 0.2, 0, inside.end.x - x1 + 0.2, inside.size.y))
	_fill(Rect2(x0, 0, x1 - x0, 0.2))
	_fill(Rect2(-BODY, 0, ROOM.x + BODY * 2, COUNTER_DEPTH + 0.2))
	_fill(Rect2(inside.position.x, ROOM.y - 0.2, DOOR.x + 0.15 - inside.position.x, 0.4))
	_fill(Rect2(DOOR.y - 0.15, ROOM.y - 0.2, inside.end.x - DOOR.y + 0.15, 0.4))
	_fill(RACK.grow(BODY))
	if wok_counter:
		_fill(WOK.grow(BODY))
	for o in objects:
		if not Furniture.is_wall(o.kind) and not Furniture.is_flat(o.kind):
			_fill(Furniture.rect_of(o.kind, o.pos, o.turn).grow(BODY - 0.03))
	seats.clear()
	for o in objects:
		for local: Vector2 in Furniture.KINDS[o.kind].get("seats", []):
			var out := Vector2(signf(local.x), 0).rotated(-o.turn * PI / 2)
			var side := Vector2(0, 1 if local.y >= 0.0 else -1).rotated(-o.turn * PI / 2)
			var p: Vector2 = o.pos + local.rotated(-o.turn * PI / 2)
			var seat := {"pos": p, "table": p - out * 0.6, "object": o.id, "approach": Vector2.INF,
				"top": Furniture.KINDS[o.kind].get("top", 0.73), "rise": Furniture.KINDS[o.kind].get("rise", 0.0)}
			for way: Vector2 in [side * 0.55, side * 0.7, -side * 0.55, -side * 0.7, out * 0.4, out * 0.5]:
				if _reaches(p + way):
					seat.approach = p + way
					break
			seats.append(seat)


## Marks every cell whose middle lies in the rectangle.
func _fill(r: Rect2) -> void:
	var a := Vector2i(ceili(r.position.x / CELL - 0.5), ceili(r.position.y / CELL - 0.5))
	var b := Vector2i(ceili(r.end.x / CELL - 0.5), ceili(r.end.y / CELL - 0.5))
	_grid.fill_solid_region(Rect2i(a, b - a).intersection(REGION), true)


func _blockage() -> String:
	for o in objects:
		var info: Dictionary = Furniture.KINDS[o.kind]
		if info.has("station") and not _reaches(front(o)):
			return "nobody could work at the %s" % info.name.to_lower()
		for local: Vector2 in info.get("spots", []):
			if not _reaches(point_at(o, local)):
				return "players need room at both ends of the table"
	for s in seats:
		if s.approach == Vector2.INF:
			return "a seat could not be reached"
	for x in COUNTER_SPOTS:
		if not _reaches(Vector2(x, 1.1)):
			return "you could not get to the counter"
	if not _reaches(RACK_SPOT):
		return "you could not get to the supplies"
	return ""


func _wall_problem(kind: String, along: float, wall: int, ignore: int) -> String:
	var half: float = Furniture.KINDS[kind].size.x / 2.0
	if Furniture.KINDS[kind].get("single", false) and ignore < 0 and count(kind) > 0:
		return "one is enough"
	if along - half < wall_from(wall) - 0.01 or along + half > wall_to(wall) + 0.01:
		return "outside the wall"
	for t: Vector2 in TAKEN[wall]:
		if along + half > t.x and along - half < t.y:
			return "that spot is taken"
	for o in objects:
		if o.id != ignore and Furniture.is_wall(o.kind) and o.turn == wall:
			if absf(o.pos.x - along) < half + Furniture.KINDS[o.kind].size.x / 2.0:
				return "something already hangs there"
	return ""
