class_name Finishes
extends RefCounted
## Tiles, paint and boards. A finish is paid for once, and can then be used again for nothing.

const FLOORS := {
	"terracotta": {"name": "Terracotta tiles", "pattern": "floor", "color": "b57c5e", "price": 0},
	"red_cement": {"name": "Red cement", "pattern": "plaster", "color": "a4513d", "price": 300, "style": {"chiya": 2.0}},
	"checker": {"name": "Black and white", "pattern": "checker", "color": "f2efe8", "price": 1100, "style": {"cafe": 1.0, "bar": 2.0}},
	"wood": {"name": "Wooden boards", "pattern": "plank", "color": "b07d50", "price": 1300, "style": {"cafe": 2.0, "bhatti": 1.0}},
	"dark_wood": {"name": "Dark boards", "pattern": "plank", "color": "6b4732", "price": 1300, "style": {"bar": 2.0, "bhatti": 2.0}},
	"marble": {"name": "Pale marble", "pattern": "marble", "color": "efece6", "price": 2400, "style": {"cafe": 3.0}},
	"flagstone": {"name": "Stone slabs", "pattern": "stone", "color": "9c9184", "price": 800, "style": {"bhatti": 2.0}},
	"mosaic": {"name": "Blue mosaic", "pattern": "mosaic", "color": "6fa3b0", "price": 1500, "style": {"cafe": 1.0, "chiya": 1.0}},
	"green_tile": {"name": "Green tiles", "pattern": "floor", "color": "7f9a72", "price": 700},
}
const WALLS := {
	"cream": {"name": "Cream", "pattern": "plaster", "color": "f1e2c1", "price": 0},
	"teal": {"name": "Teal", "pattern": "plaster", "color": "6ba39e", "price": 0},
	"white": {"name": "White", "pattern": "plaster", "color": "f4f2ec", "price": 250, "style": {"cafe": 1.0}},
	"mustard": {"name": "Mustard", "pattern": "plaster", "color": "d9a441", "price": 250, "style": {"chiya": 1.0}},
	"rose": {"name": "Rose", "pattern": "plaster", "color": "d79a8c", "price": 250},
	"sky": {"name": "Sky blue", "pattern": "plaster", "color": "9cc3d6", "price": 250, "style": {"chiya": 1.0}},
	"leaf": {"name": "Leaf green", "pattern": "plaster", "color": "7f9f6b", "price": 250},
	"night": {"name": "Night blue", "pattern": "plaster", "color": "33425e", "price": 250, "style": {"bar": 2.0}},
	"wine": {"name": "Wine red", "pattern": "plaster", "color": "7a2f35", "price": 250, "style": {"bar": 1.0, "bhatti": 1.0}},
	"charcoal": {"name": "Charcoal", "pattern": "plaster", "color": "474645", "price": 250, "style": {"bar": 1.0, "cafe": 1.0}},
	"brick": {"name": "Bare brick", "pattern": "brick", "color": "b0644a", "price": 700, "style": {"bhatti": 2.0, "cafe": 1.0}},
	"panel": {"name": "Wood panels", "pattern": "plank", "color": "8f6240", "price": 800, "style": {"bhatti": 1.0, "bar": 1.0}},
	"white_tile": {"name": "White tiles", "pattern": "tile", "color": "eef1ee", "price": 700, "style": {"cafe": 1.0}},
	"stripes": {"name": "Striped wallpaper", "pattern": "stripes", "color": "e8d3b0", "price": 900, "style": {"cafe": 2.0}},
}
const TOPS := {
	"steel": {"name": "Steel", "pattern": "plaster", "color": "a3a9ab", "price": 0},
	"oak": {"name": "Oak", "pattern": "plank", "color": "c39a66", "price": 700, "style": {"cafe": 1.0}},
	"black_stone": {"name": "Black stone", "pattern": "marble", "color": "4a4a4c", "price": 1100, "style": {"bar": 1.0}},
	"white_marble": {"name": "White marble", "pattern": "marble", "color": "f2efe9", "price": 1400, "style": {"cafe": 1.0}},
}
const PARTS := {
	"floor": {"name": "Floor", "from": FLOORS, "start": "terracotta"},
	"low": {"name": "Lower wall", "from": WALLS, "start": "teal"},
	"high": {"name": "Upper wall", "from": WALLS, "start": "cream"},
	"counter": {"name": "Counter front", "from": WALLS, "start": "white_tile"},
	"top": {"name": "Worktop", "from": TOPS, "start": "steel"},
	"sign": {"name": "Signboard", "from": WALLS, "start": "wine"},
}


static func fresh() -> Dictionary:
	var out := {}
	for part: String in PARTS:
		out[part] = PARTS[part].start
	return out


static func info(part: String, id: String) -> Dictionary:
	return PARTS[part].from.get(id, PARTS[part].from[PARTS[part].start])
