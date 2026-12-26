class_name Furniture
extends RefCounted
## Everything that can be bought for the room. Sizes are metres before turning: x across, y deep.
## style: which kind of place it speaks for. station: something you work at, from its front (y+). single: one is enough.

const TWO := [Vector2(-0.6, 0), Vector2(0.6, 0)]
const FOUR := [Vector2(-0.6, -0.38), Vector2(0.6, -0.38), Vector2(-0.6, 0.38), Vector2(0.6, 0.38)]
const TABS := {"seats": "Tables", "work": "Kitchen and bar", "fun": "Fun", "decor": "Decoration"}

const KINDS := {
	"table": {"tab": "seats", "name": "Table, two stools", "price": 900, "size": Vector2(1.5, 0.75), "comfort": 0.0,
		"seats": TWO, "style": {"chiya": 0.5}, "help": "Two more seats. Plain, strong, honest."},
	"long_table": {"tab": "seats", "name": "Long table, four stools", "price": 1600, "size": Vector2(1.5, 1.5), "comfort": 0.0,
		"seats": FOUR, "style": {"chiya": 0.5}, "help": "Four seats in less floor than two tables."},
	"bench_table": {"tab": "seats", "name": "Bhatti bench table", "price": 1450, "size": Vector2(1.5, 1.5), "comfort": 0.5,
		"seats": FOUR, "style": {"bhatti": 1.5}, "help": "Thick wood, two benches. Four seats for people who stay late."},
	"cafe_table": {"tab": "seats", "name": "Round café table", "price": 1900, "size": Vector2(1.5, 0.75), "comfort": 1.5,
		"seats": TWO, "style": {"cafe": 1.5}, "help": "Two proper chairs and a marble top."},
	"sofa": {"tab": "seats", "name": "Sofa corner", "price": 4200, "size": Vector2(1.75, 1.5), "comfort": 3.0, "top": 0.48, "rise": -0.04,
		"seats": FOUR, "style": {"cafe": 2.0, "bar": 1.0}, "help": "Two sofas and a low table. Four soft seats."},
	"high_table": {"tab": "seats", "name": "High table, bar stools", "price": 1700, "size": Vector2(1.5, 0.75), "comfort": 1.0, "top": 1.06, "rise": 0.3,
		"seats": TWO, "style": {"bar": 1.5}, "help": "Two seats for a quick drink."},

	"fridge": {"tab": "work", "name": "Used fridge", "price": 2600, "size": Vector2(0.6, 0.6), "comfort": 0.0,
		"help": "Milk and meat last two days longer."},
	"coffee_machine": {"tab": "work", "name": "Coffee machine", "price": 5200, "size": Vector2(1.3, 0.65), "comfort": 0.5, "station": "coffee", "single": true,
		"style": {"cafe": 3.0}, "help": "For coffee and latte. Learn them under Recipes."},
	"grill": {"tab": "work", "name": "Charcoal grill", "price": 2400, "size": Vector2(1.3, 0.65), "comfort": 0.0, "station": "grill", "single": true,
		"style": {"bhatti": 3.0}, "help": "For sekuwa. Burns charcoal, so it needs no gas."},
	"bar": {"tab": "work", "name": "Bar with bottles", "price": 4200, "size": Vector2(1.6, 0.65), "comfort": 0.5, "station": "bar", "single": true,
		"style": {"bar": 3.0, "bhatti": 1.0}, "help": "For soda, raksi, beer and cocktails. Alcohol needs a licence."},
	"display": {"tab": "work", "name": "Glass display case", "price": 2300, "size": Vector2(1.2, 0.6), "comfort": 0.5, "station": "display", "single": true,
		"style": {"cafe": 1.0, "chiya": 1.0}, "help": "For samosa and cake, bought ready made. No cooking."},

	"pool_table": {"tab": "fun", "name": "Pool table", "price": 6500, "size": Vector2(2.1, 1.2), "comfort": 2.0,
		"spots": [Vector2(-1.35, 0), Vector2(1.35, 0)], "style": {"bar": 3.0}, "help": "People play after eating, Rs40 each a game."},
	"tv": {"tab": "fun", "name": "Television", "price": 4800, "size": Vector2(1.2, 0.06), "comfort": 1.5, "wall": true, "single": true,
		"style": {"bar": 2.0}, "help": "Hangs on a wall. On match days the football brings a crowd."},
	"speaker": {"tab": "fun", "name": "Music speaker", "price": 1500, "size": Vector2(0.35, 0.35), "comfort": 2.5,
		"style": {"bar": 1.0, "cafe": 0.5}, "help": "Something soft in the background."},

	"plant": {"tab": "decor", "name": "Marigold pot", "price": 220, "size": Vector2(0.35, 0.35), "comfort": 2.0,
		"help": "Nicer room: more visitors, more patience."},
	"big_plant": {"tab": "decor", "name": "Tall leafy plant", "price": 480, "size": Vector2(0.5, 0.5), "comfort": 2.5,
		"style": {"cafe": 1.0}, "help": "Makes a corner feel looked after."},
	"rug": {"tab": "decor", "name": "Woven rug", "price": 650, "size": Vector2(1.5, 1.0), "comfort": 4.0, "flat": true,
		"help": "People can walk on it."},
	"lamp": {"tab": "decor", "name": "Standing lamp", "price": 750, "size": Vector2(0.35, 0.35), "comfort": 2.5,
		"style": {"cafe": 1.0}, "help": "Warm light beside a table."},
	"bookshelf": {"tab": "decor", "name": "Bookshelf", "price": 1500, "size": Vector2(1.0, 0.35), "comfort": 3.0,
		"style": {"cafe": 2.0}, "help": "Nobody finishes the books. That is not the point."},
	"barrel": {"tab": "decor", "name": "Old barrel", "price": 500, "size": Vector2(0.5, 0.5), "comfort": 1.5,
		"style": {"bhatti": 2.0, "bar": 0.5}, "help": "Smells of last winter."},
	"screen": {"tab": "decor", "name": "Carved screen", "price": 900, "size": Vector2(1.2, 0.15), "comfort": 2.5,
		"style": {"bhatti": 1.0, "cafe": 0.5}, "help": "Divides the room without closing it."},
	"photo": {"tab": "decor", "name": "Himal photo", "price": 180, "size": Vector2(0.7, 0.04), "comfort": 1.5, "wall": true,
		"style": {"chiya": 0.5}, "help": "Hangs on a wall."},
	"clock": {"tab": "decor", "name": "Wall clock", "price": 320, "size": Vector2(0.4, 0.04), "comfort": 2.0, "wall": true,
		"style": {"chiya": 1.0}, "help": "Hangs on a wall. Nobody looks at it."},
	"painting": {"tab": "decor", "name": "Modern painting", "price": 950, "size": Vector2(0.9, 0.04), "comfort": 2.5, "wall": true,
		"style": {"cafe": 1.5}, "help": "Hangs on a wall. Everyone sees something else in it."},
	"madal": {"tab": "decor", "name": "Madal drum", "price": 420, "size": Vector2(0.6, 0.1), "comfort": 2.0, "wall": true,
		"style": {"bhatti": 2.0}, "help": "Hangs on a wall until somebody takes it down and plays."},
	"neon": {"tab": "decor", "name": "Neon sign", "price": 1400, "size": Vector2(0.9, 0.04), "comfort": 2.0, "wall": true,
		"style": {"bar": 2.0}, "help": "Hangs on a wall and hums."},
	"lights": {"tab": "decor", "name": "String of lights", "price": 600, "size": Vector2(1.5, 0.04), "comfort": 2.5, "wall": true,
		"style": {"cafe": 0.5, "bar": 0.5}, "help": "Hangs on a wall. Everything looks better under it."},
}
const RESALE := 0.5
## Any piece can be repainted, for nothing. The first entry means "as it was made".
const COLORS: Array[String] = ["", "b8503a", "e0a030", "4f8a5b", "3f7f86", "3d5a8a", "7a4a78", "d98a8a", "f0e6d2", "6b4a35", "2f3336"]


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
