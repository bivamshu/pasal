class_name ShopLayout
extends RefCounted
## The room, its furniture and a 25 cm walking grid. Coordinates are metres: x across, y is depth (3D z).

const CELL := 0.25
const ROOM := Vector2(7.0, 5.0)
const DOOR := Vector2(5.0, 6.5)  ## x range of the opening in the front wall
const COUNTER_DEPTH := 0.65
const TABLES: Array[Vector2] = [Vector2(1.25, 2.5), Vector2(3.5, 2.5), Vector2(2.4, 4.1)]
const SEAT_X := 0.6
const QUEUE_SPOT := Vector2(5.75, 5.9)
const STREET_IN := Vector2(10.5, 6.9)
const STREET_OUT := Vector2(-3.5, 6.9)
const REGION := Rect2i(-18, 0, 64, 32)

var seats: Array[Dictionary] = []  ## pos, table, approach
var _grid := AStarGrid2D.new()


func _init() -> void:
	for t in TABLES:
		for side: float in [-1.0, 1.0]:
			var p := t + Vector2(SEAT_X * side, 0)
			seats.append({"pos": p, "table": t, "approach": p + Vector2(0, 0.55)})
	_grid.region = REGION
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in range(REGION.position.y, REGION.end.y):
		for x in range(REGION.position.x, REGION.end.x):
			var id := Vector2i(x, y)
			if _blocked(to_world(id)):
				_grid.set_point_solid(id)


func to_world(id: Vector2i) -> Vector2:
	return (Vector2(id) + Vector2(0.5, 0.5)) * CELL


func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func is_walkable(p: Vector2) -> bool:
	return _grid.is_in_boundsv(to_cell(p)) and not _blocked(p)


func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id in _grid.get_id_path(_nearest_free(from), _nearest_free(to)):
		out.append(to_world(id))
	if not out.is_empty():
		out[out.size() - 1] = to
	return out


func _nearest_free(p: Vector2) -> Vector2i:
	var c := to_cell(p)
	if _grid.is_in_boundsv(c) and not _grid.is_point_solid(c):
		return c
	var best := c
	var best_d := INF
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var q := c + Vector2i(dx, dy)
			if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
				var d := to_world(q).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = q
	return best


func _blocked(p: Vector2) -> bool:
	if p.y < 5.15:
		if p.x < 0.2 or p.x > ROOM.x - 0.2 or p.y < COUNTER_DEPTH + 0.2:
			return true
	if absf(p.y - ROOM.y) < 0.2 and (p.x < DOOR.x + 0.15 or p.x > DOOR.y - 0.15):
		return true
	for t in TABLES:
		var d := (p - t).abs()
		if d.x < 0.55 and d.y < 0.55:
			return true
		for side: float in [-1.0, 1.0]:
			var s := (p - t - Vector2(SEAT_X * side, 0)).abs()
			if s.x < 0.33 and s.y < 0.33:
				return true
	return false
