class_name ShopLayout
extends RefCounted
## The room, its furniture and a 25 cm walking grid. Coordinates are metres: x across, y is depth (3D z).

const CELL := 0.25
const ROOM := Vector2(7.0, 5.0)
const DOOR := Vector2(5.0, 6.5)  ## x range of the opening in the front wall
const COUNTER_DEPTH := 0.65
const BODY := 0.18  ## half the width of a person
const QUEUE_SPOT := Vector2(5.75, 5.9)
const STREET_IN := Vector2(10.5, 6.9)
const STREET_OUT := Vector2(-3.5, 6.9)
const REGION := Rect2i(-18, 0, 64, 32)
const RACK := Rect2(0.03, 3.85, 0.42, 1.0)  ## the supply shelf
const RACK_SPOT := Vector2(0.9, 4.35)
const KIRANA_SPOT := Vector2(8.9, 5.65)
const SERVICE := Rect2(0, 0, 7.0, 1.4)  ## the counter and the space to stand at it
const DOORWAY := Rect2(4.95, 4.1, 1.6, 0.9)
const COUNTER_SPOTS: Array[float] = [1.15, 2.0, 3.0, 4.05, 4.95, 6.25]
const START: Array = [["table", Vector2(1.25, 2.5), 0], ["table", Vector2(3.5, 2.5), 0], ["table", Vector2(2.5, 4.0), 0]]
## Walls for hanging things: 0 back, 1 left, 2 right, 3 front. taken: already in use by signs or the door.
const WALLS := [
	{"length": 7.0, "taken": [Vector2(2.4, 4.6)]},
	{"length": 5.0, "taken": [Vector2(1.9, 3.3)]},
	{"length": 5.0, "taken": []},
	{"length": 7.0, "taken": [Vector2(4.8, 6.7)]},
]

var objects: Array[Dictionary] = []  ## id, kind, pos, turn. For wall things pos.x runs along wall number turn.
var seats: Array[Dictionary] = []  ## pos, table, approach, object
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
	objects.clear()
	for o: Array in START:
		objects.append({"id": _next_id, "kind": o[0], "pos": o[1], "turn": o[2]})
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
	var gaps: Array[float] = [p.y, p.x, ROOM.x - p.x, ROOM.y - p.y]
	var wall := gaps.find(gaps.min())
	var along := p.x if wall in [0, 3] else p.y
	var half: float = Furniture.KINDS[kind].size.x / 2.0
	along = clampf(snappedf(along, CELL / 2.0), half, WALLS[wall].length - half)
	return {"pos": Vector2(along, 0), "turn": wall}


## Why something cannot go here, or "". ignore: the object being moved.
func problem(kind: String, pos: Vector2, turn: int, ignore := -1) -> String:
	if Furniture.is_wall(kind):
		return _wall_problem(kind, pos.x, turn, ignore)
	var r := Furniture.rect_of(kind, pos, turn)
	if not Rect2(Vector2.ZERO, ROOM).grow(0.01).encloses(r):
		return "outside the room"
	var flat := Furniture.is_flat(kind)
	for o in objects:
		if o.id != ignore and not Furniture.is_wall(o.kind) and Furniture.is_flat(o.kind) == flat:
			if Furniture.rect_of(o.kind, o.pos, o.turn).intersects(r):
				return "something is already there"
	if flat:
		return "too close to the counter" if r.position.y < COUNTER_DEPTH else ""
	if r.intersects(SERVICE):
		return "leave room to work at the counter"
	if r.intersects(DOORWAY):
		return "that blocks the door"
	if r.intersects(RACK):
		return "the supply shelf is there"
	# Try it out, and see whether everyone can still get everywhere.
	var before := objects
	objects = before.filter(func(o: Dictionary) -> bool: return o.id != ignore)
	objects.append({"id": 0, "kind": kind, "pos": pos, "turn": turn})
	_rebuild()
	var why := _blockage()
	objects = before
	_rebuild()
	return why


func place(kind: String, pos: Vector2, turn: int) -> int:
	objects.append({"id": _next_id, "kind": kind, "pos": pos, "turn": turn})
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


## How pleasant the room is, 0 to 10. Repeats of one thing count for less and less.
func comfort() -> float:
	var total := 0.0
	var seen := {}
	for o in objects:
		seen[o.kind] = seen.get(o.kind, 0) + 1
		total += Furniture.KINDS[o.kind].comfort / seen[o.kind]
	return 10.0 * (1.0 - exp(-total / 9.0))


func to_data() -> Dictionary:
	var out: Array = []
	for o in objects:
		out.append([o.id, o.kind, o.pos.x, o.pos.y, o.turn])
	return {"objects": out, "next": _next_id}


func from_data(d: Dictionary) -> void:
	objects.clear()
	for o: Array in d.objects:
		if Furniture.KINDS.has(o[1]):
			objects.append({"id": int(o[0]), "kind": String(o[1]), "pos": Vector2(o[2], o[3]), "turn": int(o[4])})
	_next_id = int(d.next)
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
	return not _grid.get_id_path(to_cell(QUEUE_SPOT), _nearest_free(p)).is_empty()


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
	if p.y < ROOM.y + 0.15 and (p.x < 0.2 or p.x > ROOM.x - 0.2 or p.y < COUNTER_DEPTH + 0.2):
		return true
	if absf(p.y - ROOM.y) < 0.2 and (p.x < DOOR.x + 0.15 or p.x > DOOR.y - 0.15):
		return true
	if RACK.grow(BODY).has_point(p):
		return true
	for o in objects:
		if Furniture.is_wall(o.kind) or Furniture.is_flat(o.kind):
			continue
		if Furniture.rect_of(o.kind, o.pos, o.turn).grow(BODY - 0.03).has_point(p):
			return true
	return false


func _rebuild() -> void:
	for y in range(REGION.position.y, REGION.end.y):
		for x in range(REGION.position.x, REGION.end.x):
			var id := Vector2i(x, y)
			_grid.set_point_solid(id, _blocked(to_world(id)))
	seats.clear()
	for o in objects:
		for local: Vector2 in Furniture.KINDS[o.kind].get("seats", []):
			var out := Vector2(signf(local.x), 0).rotated(-o.turn * PI / 2)
			var side := Vector2(0, 1 if local.y >= 0.0 else -1).rotated(-o.turn * PI / 2)
			var p: Vector2 = o.pos + local.rotated(-o.turn * PI / 2)
			var seat := {"pos": p, "table": p - out * 0.6, "object": o.id, "approach": Vector2.INF}
			for way: Vector2 in [side * 0.55, side * 0.7, -side * 0.55, -side * 0.7, out * 0.4, out * 0.5]:
				if _reaches(p + way):
					seat.approach = p + way
					break
			seats.append(seat)


func _blockage() -> String:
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
	if along - half < -0.01 or along + half > WALLS[wall].length + 0.01:
		return "outside the wall"
	for t: Vector2 in WALLS[wall].taken:
		if along + half > t.x and along - half < t.y:
			return "that spot is taken"
	for o in objects:
		if o.id != ignore and Furniture.is_wall(o.kind) and o.turn == wall:
			if absf(o.pos.x - along) < half + Furniture.KINDS[o.kind].size.x / 2.0:
				return "something already hangs there"
	return ""
