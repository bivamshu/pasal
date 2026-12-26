class_name Furniture
extends RefCounted
## Everything that can be bought for the room. Sizes are metres before turning: x across, y deep.

const KINDS := {
	"table": {"name": "Table, two stools", "price": 900, "size": Vector2(1.5, 0.75), "comfort": 0.0,
		"seats": [Vector2(-0.6, 0), Vector2(0.6, 0)], "help": "Two more seats."},
	"long_table": {"name": "Long table, four stools", "price": 1600, "size": Vector2(1.5, 1.5), "comfort": 0.0,
		"seats": [Vector2(-0.6, -0.38), Vector2(0.6, -0.38), Vector2(-0.6, 0.38), Vector2(0.6, 0.38)],
		"help": "Four seats in less floor than two tables."},
	"fridge": {"name": "Used fridge", "price": 2600, "size": Vector2(0.6, 0.6), "comfort": 0.0,
		"help": "Milk and chicken last two days longer."},
	"plant": {"name": "Marigold pot", "price": 220, "size": Vector2(0.35, 0.35), "comfort": 2.0,
		"help": "Nicer room: more visitors, more patience."},
	"rug": {"name": "Woven rug", "price": 650, "size": Vector2(1.5, 1.0), "comfort": 4.0, "flat": true,
		"help": "Nicer room. People can walk on it."},
	"photo": {"name": "Himal photo", "price": 180, "size": Vector2(0.7, 0.04), "comfort": 1.5, "wall": true,
		"help": "Nicer room. Hangs on a wall."},
	"clock": {"name": "Wall clock", "price": 320, "size": Vector2(0.4, 0.04), "comfort": 2.0, "wall": true,
		"help": "Nicer room. Hangs on a wall."},
}
const RESALE := 0.5


static func size_of(kind: String, turn: int) -> Vector2:
	var s: Vector2 = KINDS[kind].size
	return Vector2(s.y, s.x) if turn % 2 == 1 else s


static func rect_of(kind: String, pos: Vector2, turn: int) -> Rect2:
	var s := size_of(kind, turn)
	return Rect2(pos - s / 2.0, s)


static func is_wall(kind: String) -> bool:
	return KINDS[kind].get("wall", false)


static func is_flat(kind: String) -> bool:
	return KINDS[kind].get("flat", false)


static func resale(kind: String) -> int:
	return roundi(KINDS[kind].price * RESALE / 10.0) * 10
