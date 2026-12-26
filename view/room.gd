class_name Room
extends Node3D
## The shop and its slice of street. Walls between the camera and the player drop to a low edge.

const WALL_H := 2.5
const STUB_H := 0.22
const TEAL := Color("6ba39e")
const CREAM := Color("f1e2c1")
const BRICK := Color("a95a40")
const MARIGOLD := Color("e8982c")

var _walls: Array[Dictionary] = []  ## the four walls of the room, in the order ShopLayout counts them
var _houses: Array[Dictionary] = []
var _shell := Node3D.new()  ## floor, walls and counter, rebuilt when they are repainted or moved
var _around := Node3D.new()  ## the shops and houses beside it, which move out when a room is bought
var _shell_key := ""
var _around_key := ""
var _pieces := {}  ## object id to its model
var _version := -1
var _merged := Node3D.new()  ## all standing furniture as one model, which draws far more cheaply
var _merged_for := -2
var _goods := Node3D.new()
var _goods_key := ""
var _festival := Node3D.new()
var _festival_key := ""
var _menu: Label3D
var _menu2: Label3D
var _screens: Array[TvScreen] = []
var _pools := {}  ## object id to its balls
var _case: Node3D
var _case_key := ""
var _menu_key := ""
var _side := Node3D.new()
var _side_shown := false
var _gas_key := ""
var _gas := Node3D.new()


func _ready() -> void:
	var ground := Node3D.new()
	add_child(ground)
	Shapes.slab(ground, Vector3(70, 0.1, 40), "plaster", Color("8d8680"), Vector3(3, -0.09, 6))
	Shapes.slab(ground, Vector3(70, 0.1, 1.3), "stone", Color("b9aa98"), Vector3(3, -0.05, 5.8))
	Shapes.box(ground, Vector3(70, 0.1, 0.08), Color("cfc4b0"), Vector3(3, -0.045, 6.47))
	_street(ground)
	Shapes.bake(ground)
	add_child(_shell)
	add_child(_around)
	add_child(_merged)
	add_child(_festival)
	add_child(_gas)
	add_child(_side)
	_rack()


static func finished(parent: Node3D, size: Vector3, part: String, look: Dictionary, at: Vector3) -> void:
	var f := Finishes.info(part, look[part])
	Shapes.slab(parent, size, f.pattern, Color(f.color), at)


func _build_shell(layout: ShopLayout) -> void:
	_empty(_shell)
	_walls.clear()
	_menu_key = "-"
	var x0 := layout.x0
	var x1 := layout.x1
	var deep := ShopLayout.ROOM.y
	var d := ShopLayout.DOOR
	var base := Node3D.new()
	_shell.add_child(base)
	finished(base, Vector3(x1 - x0, 0.1, deep), "floor", layout.look, Vector3((x0 + x1) / 2, -0.04, deep / 2))
	Shapes.slab(base, Vector3(d.y - d.x, 0.1, 0.22), "stone", Color("cdbfae"), Vector3((d.x + d.y) / 2, -0.035, deep + 0.08))
	# The long counter: a tiled front, a worktop, the wash basin.
	finished(base, Vector3(6.6, 0.84, 0.58), "counter", layout.look, Vector3(3.5, 0.42, 0.33))
	Shapes.box(base, Vector3(6.6, 0.07, 0.59), Color("6e4a35"), Vector3(3.5, 0.035, 0.335))
	finished(base, Vector3(6.7, 0.06, COUNTER), "top", layout.look, Vector3(3.5, 0.87, 0.335))
	Shapes.box(base, Vector3(0.56, 0.05, 0.4), Color("c9ced1"), Vector3(6.25, 0.9, 0.34))
	Shapes.box(base, Vector3(0.46, 0.05, 0.3), Color("6f8f9c"), Vector3(6.25, 0.91, 0.34))
	Shapes.cylinder(base, 0.015, 0.015, 0.26, Color("aeb4b8"), Vector3(6.25, 1.03, 0.1))
	Shapes.bake(base)
	_wall(layout.look, Vector3(0, 0, -1), [[Vector3((x0 + x1) / 2, 0, -0.06), Vector2(x1 - x0 + 0.24, 0.12)]])
	_wall(layout.look, Vector3(-1, 0, 0), [[Vector3(x0 - 0.06, 0, deep / 2), Vector2(0.12, deep)]])
	_wall(layout.look, Vector3(1, 0, 0), [[Vector3(x1 + 0.06, 0, deep / 2), Vector2(0.12, deep)]])
	_wall(layout.look, Vector3(0, 0, 1), [
		[Vector3((x0 + d.x) / 2, 0, deep + 0.06), Vector2(d.x - x0, 0.12)],
		[Vector3((d.y + x1) / 2, 0, deep + 0.06), Vector2(x1 - d.y, 0.12)]])
	_wall_things(layout)
	for w in _walls:
		Shapes.bake(w.full[0])
		Shapes.bake(w.stub[0])
	_side_shown = false


## Everything beside the shop. A house steps aside when it would stand between you and the room.
func _build_around(layout: ShopLayout) -> void:
	_empty(_around)
	_houses.clear()
	_kirana(Vector3(layout.kirana_spot().x, 0, 5.12))
	_bazaar(Vector3(layout.bazaar_spot().x, 0, 5.12))
	_pole(layout.x0 - 3.4)
	_house(Vector3(-1, 0, 0), Vector3(layout.x0 - 3.4, 0, 2.4), Vector3(5.6, 4.4, 5.0), "a4553c")
	_house(Vector3(1, 0, 0), Vector3(layout.x1 + 3.6, 0, 2.4), Vector3(5.6, 3.6, 5.0), "b0674a")
	_house(Vector3(0, 0, -1), Vector3(1.2, 0, -3.2), Vector3(6.2, 4.0, 4.4), "c9a878")
	_house(Vector3(0, 0, -1), Vector3(7.6, 0, -3.4), Vector3(5.4, 5.0, 4.4), "9c4f38")
	if layout.x0 < 0.0:
		_house(Vector3(0, 0, -1), Vector3(-5.2, 0, -3.4), Vector3(5.8, 4.6, 4.4), "b0674a")
	if layout.x1 > ShopLayout.ROOM.x:
		_house(Vector3(0, 0, -1), Vector3(13.4, 0, -3.2), Vector3(5.6, 4.0, 4.4), "c9a878")


static func _empty(n: Node3D) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func face_camera(yaw: float) -> void:
	var to_camera := Vector3(sin(yaw), 0, cos(yaw))
	for w: Dictionary in _walls + _houses:
		var near: bool = w.normal.dot(to_camera) > 0.1
		for n: Node3D in w.full:
			n.visible = not near
		for n: Node3D in w.stub:
			n.visible = near


## The lower and upper half of each wall can be painted or tiled separately, with a dark line between.
func _wall(look: Dictionary, normal: Vector3, parts: Array) -> void:
	var full := Node3D.new()
	var stub := Node3D.new()
	_shell.add_child(full)
	_shell.add_child(stub)
	for p: Array in parts:
		var at: Vector3 = p[0]
		var size: Vector2 = p[1]
		finished(full, Vector3(size.x, 1.0, size.y), "low", look, at + Vector3(0, 0.5, 0))
		Shapes.box(full, Vector3(size.x + 0.012, 0.045, size.y + 0.012), Color("6e4a35"), at + Vector3(0, 1.02, 0))
		finished(full, Vector3(size.x, WALL_H - 1.04, size.y), "high", look, at + Vector3(0, (WALL_H + 1.04) / 2, 0))
		Shapes.slab(full, Vector3(size.x + 0.05, 0.07, size.y + 0.05), "plank", Color("6e4a35"), at + Vector3(0, WALL_H + 0.03, 0))
		Shapes.slab(stub, Vector3(size.x, STUB_H, size.y), "brick", BRICK, at + Vector3(0, STUB_H / 2, 0))
	_walls.append({"normal": normal, "full": [full], "stub": [stub]})


## A brick house with carved windows and a tiled edge to the roof.
func _house(normal: Vector3, at: Vector3, size: Vector3, color: String) -> void:
	var full := Node3D.new()
	var stub := Node3D.new()
	_around.add_child(full)
	_around.add_child(stub)
	full.position = at
	stub.position = at
	Shapes.slab(full, size, "brick", Color(color), Vector3(0, size.y / 2, 0))
	Shapes.slab(full, Vector3(size.x + 0.5, 0.12, size.z + 0.5), "plank", Color("6e4a35"), Vector3(0, size.y, 0))
	Shapes.slab(full, Vector3(size.x + 0.3, 0.16, size.z + 0.3), "brick", Color("c26a45"), Vector3(0, size.y + 0.12, 0))
	Shapes.slab(stub, Vector3(size.x, 0.1, size.z), "plaster", Color("7f7973"), Vector3(0, 0.05, 0))
	for side: Array in [[Vector3(0, 0, 1), size.z, size.x], [Vector3(1, 0, 0), size.x, size.z], [Vector3(-1, 0, 0), size.x, size.z]]:
		var out: Vector3 = side[0]
		var along := Vector3(out.z, 0, -out.x)
		var turn := atan2(out.x, out.z)
		for i in 3:
			for y in range(1, int(size.y / 1.5) + 1):
				var win := Node3D.new()
				full.add_child(win)
				win.position = out * (side[1] / 2.0) + along * (i - 1) * side[2] * 0.3 + Vector3(0, y * 1.5 - 0.1, 0)
				win.rotation.y = turn
				_window(win)
	Shapes.bake(full)
	Shapes.bake(stub)
	_houses.append({"normal": normal, "full": [full], "stub": [stub]})


func _window(n: Node3D) -> void:
	Shapes.box(n, Vector3(0.78, 0.86, 0.06), Color("4e3324"), Vector3.ZERO)
	Shapes.slab(n, Vector3(0.52, 0.62, 0.08), "carved", Color("8a5b3b"), Vector3.ZERO)
	Shapes.box(n, Vector3(1.05, 0.07, 0.12), Color("5f3f2c"), Vector3(0, 0.46, 0.02))
	Shapes.box(n, Vector3(0.95, 0.07, 0.12), Color("5f3f2c"), Vector3(0, -0.44, 0.02))


func _pole(x: float) -> void:
	var n := Node3D.new()
	_around.add_child(n)
	Shapes.cylinder(n, 0.075, 0.055, 3.9, Color("8a857d"), Vector3(x, 1.95, 6.62))
	Shapes.box(n, Vector3(0.9, 0.07, 0.07), Color("6b5842"), Vector3(x, 3.55, 6.62))
	Shapes.box(n, Vector3(0.26, 0.4, 0.18), Color("9aa0a0"), Vector3(x, 2.5, 6.74))
	for i in 5:
		var wire := Shapes.box(n, Vector3(22.0, 0.012, 0.012), Color("2b2422"), Vector3(x - 10.8, 3.42 + i * 0.06, 6.45 + i * 0.09))
		wire.rotation.z = 0.012 * (i - 2)
	Shapes.bake(n)


## The things that make it a street: pots by the door, a scooter, a water drum.
func _street(n: Node3D) -> void:
	for x: float in [4.72, 6.78]:
		Shapes.cylinder(n, 0.12, 0.15, 0.24, Color("a8573a"), Vector3(x, 0.12, 5.38))
		for i in 6:
			var a := TAU * i / 5.0
			var out := 0.0 if i == 5 else 0.09
			Shapes.ball(n, 0.085, Color("55753f"), Vector3(x + cos(a) * out, 0.33 + (0.09 if i == 5 else 0.0), 5.38 + sin(a) * out))
			Shapes.ball(n, 0.04, MARIGOLD, Vector3(x + cos(a) * out * 1.3, 0.41 + (0.08 if i == 5 else 0.0), 5.38 + sin(a) * out * 1.3))
	# Scooter
	var s := Node3D.new()
	n.add_child(s)
	s.position = Vector3(1.5, 0, 7.75)
	s.rotation.y = 0.35
	for x: float in [-0.42, 0.42]:
		var wheel := Shapes.cylinder(s, 0.17, 0.17, 0.07, Color("2b2a2a"), Vector3(x, 0.17, 0))
		wheel.rotation.x = PI / 2
	Shapes.box(s, Vector3(0.5, 0.26, 0.2), TEAL.darkened(0.15), Vector3(-0.27, 0.42, 0))
	Shapes.box(s, Vector3(0.5, 0.08, 0.2), Color("2b2422"), Vector3(-0.25, 0.6, 0))
	Shapes.box(s, Vector3(0.34, 0.05, 0.2), TEAL.darkened(0.15), Vector3(0.1, 0.24, 0))
	var front := Shapes.box(s, Vector3(0.07, 0.62, 0.24), TEAL.darkened(0.15), Vector3(0.36, 0.52, 0))
	front.rotation.z = 0.22
	Shapes.box(s, Vector3(0.05, 0.04, 0.46), Color("2b2422"), Vector3(0.28, 0.86, 0))
	Shapes.ball(s, 0.055, Color("f3ecd9"), Vector3(0.36, 0.78, 0))


const SPLASH := ["e2442f", "e8982c", "4d9d3a", "3d7dbb", "b03a86", "e2c53c"]


## Puts up what belongs to today's festival, and takes it down after.
func show_day(day: int, layout: ShopLayout) -> void:
	var name := Calendar.festival_name(day)
	var key := "" if name == "" else "%s %s %s" % [name, layout.x0, layout.x1]
	if key == _festival_key:
		return
	_festival_key = key
	_empty(_festival)
	match name:
		"holi":
			var dice := RandomNumberGenerator.new()
			dice.seed = 4
			for i in 70:
				var inside := i < 14
				var at := Vector3(dice.randf_range(layout.x0 + 0.4, layout.x1 - 0.4), 0.014, dice.randf_range(1.2, 4.8)) if inside else Vector3(dice.randf_range(layout.x0 - 3, layout.x1 + 3), 0.004, dice.randf_range(5.3, 8.2))
				var size := dice.randf_range(0.08, 0.3)
				Shapes.cylinder(_festival, size, size, 0.003, Color(SPLASH[i % 6]), at + Vector3(0, i * 0.0001, 0))
			for i in 6:
				var at := Vector3(2.4 + (i % 3) * 0.24, 0.05, 5.4 + (i / 3) * 0.24)
				Shapes.cylinder(_festival, 0.07, 0.1, 0.06, Color("bcc3c7"), at)
				Shapes.ball(_festival, 0.085, Color(SPLASH[i]), at + Vector3(0, 0.03, 0), Vector3(1, 0.7, 1))
		"jatra":
			_garland(layout)
			_rangoli()
		"dashain":
			_garland(layout)
			for i in 6:
				var kite := Node3D.new()
				_festival.add_child(kite)
				kite.position = Vector3(lerpf(layout.x0, layout.x1, (i + 0.5) / 6.0), 3.3 + (i * 7 % 4) * 0.35, -0.55)
				kite.rotation = Vector3(-0.3, 0.5, PI / 4 + 0.2 * (i % 3))
				Shapes.box(kite, Vector3(0.6, 0.6, 0.01), Color(SPLASH[i]))
				Shapes.box(kite, Vector3(0.62, 0.02, 0.014), Color("f3ecd9"))
				Shapes.box(kite, Vector3(0.02, 0.62, 0.014), Color("f3ecd9"))
				var line := Shapes.box(_festival, Vector3(0.008, 1.3, 0.008), Color("f3ecd9"), kite.position + Vector3(0.17, -0.62, 0.0))
				line.rotation = Vector3(0, 0, 0.26)
		"tihar":
			_garland(layout)
			_rangoli()
			var x := layout.x0 + 0.3
			while x < layout.x1:
				if x < ShopLayout.DOOR.x - 0.1 or x > ShopLayout.DOOR.y + 0.1:
					_lamp(Vector3(x, 0.0, 5.32))
				x += 0.5
			for i in 12:
				_lamp(Vector3(0.6 + i * 0.52, 2.57, -0.06))
		"losar":
			for row in 3:
				var many := roundi((layout.x1 - layout.x0) * 3.2)
				for i in many:
					var k := i / (many - 1.0)
					var at := Vector3(lerpf(layout.x0, layout.x1, k), 3.0 + row * 0.5 - 0.3 * sin(k * PI), -0.35 - row * 0.2)
					Shapes.box(_festival, Vector3(0.26, 0.24, 0.008), [Color("3d6fa8"), Color("f3ecd9"), Color("c23b2a"), Color("5d8a4a"), Color("e0b53c")][i % 5], at)
		"new_year":
			for i in 11:
				var k := i / 10.0
				var bulb := SphereMesh.new()
				bulb.radius = 0.13
				bulb.height = 0.24
				bulb.radial_segments = 14
				bulb.rings = 7
				var at := Vector3(lerpf(layout.x0 + 0.4, layout.x1 - 0.4, k), 2.35 - 0.16 * absf(sin(k * PI * 3.0)), 0.2)
				Shapes.add(_festival, bulb, Shapes.material([Color("ff8a5a"), Color("ffd98a"), Color("8fd6ff")][i % 3], 1.0, 0.8), at)
				Shapes.box(_festival, Vector3(0.01, 0.2, 0.01), Color("2b2422"), at + Vector3(0, 0.2, 0))
	if name != "":
		Shapes.bake(_festival)


## Marigold strings along the back and left walls.
func _garland(layout: ShopLayout) -> void:
	for wall in 2:
		var long := layout.x1 - layout.x0 if wall == 0 else 5.0
		var beads := roundi(long * 9.0)
		for i in beads:
			var k := i / (beads - 1.0)
			var y := 2.42 - absf(sin(k * PI * roundf(long * 0.6))) * 0.2
			var at := Vector3(layout.x0 + k * long, y, 0.05) if wall == 0 else Vector3(layout.x0 + 0.05, y, k * long)
			Shapes.ball(_festival, 0.036, MARIGOLD if i % 3 > 0 else Color("c9572e"), at)


## Coloured powder on the pavement before the door.
func _rangoli() -> void:
	for ring in 4:
		for i in (1 if ring == 0 else ring * 8):
			var a := TAU * i / (ring * 8.0) if ring > 0 else 0.0
			Shapes.cylinder(_festival, 0.05, 0.05, 0.004, [Color("f3ecd9"), Color("c23b2a"), MARIGOLD, TEAL][ring], Vector3(4.0 + cos(a) * ring * 0.13, 0.004, 5.85 + sin(a) * ring * 0.13))


func _lamp(at: Vector3) -> void:
	Shapes.cylinder(_festival, 0.03, 0.05, 0.03, Color("a8573a"), at + Vector3(0, 0.015, 0))
	var flame := SphereMesh.new()
	flame.radius = 0.018
	flame.height = 0.07
	flame.radial_segments = 8
	flame.rings = 4
	Shapes.add(_festival, flame, Shapes.material(Color("ffc25a"), 1.0, 1.4), at + Vector3(0, 0.06, 0))


## Rebuilds whatever the layout has changed: walls, paint, houses, furniture.
func show_layout(layout: ShopLayout) -> void:
	if _version == layout.version:
		return
	_version = layout.version
	var shell := str(layout.x0, layout.x1, layout.look, layout.sign_text)
	if shell != _shell_key:
		_shell_key = shell
		_build_shell(layout)
	var around := str(layout.x0, layout.x1)
	if around != _around_key:
		_around_key = around
		_build_around(layout)
	for id: int in _pieces:
		for w in _walls:
			w.full.erase(_pieces[id])
		_pieces[id].queue_free()
	_pieces.clear()
	_screens.clear()
	_pools.clear()
	_case = null
	for o in layout.objects:
		var n := Furnish.build(self, o.kind, o.color)
		Furnish.put(n, o.kind, o.pos, o.turn, layout)
		_pieces[o.id] = n
		if Furniture.is_wall(o.kind):
			_walls[o.turn].full.append(n)
		match o.kind:
			"tv":
				var tv := TvScreen.new()
				n.add_child(tv)
				_screens.append(tv)
			"pool_table":
				var balls := PoolBalls.new()
				n.add_child(balls)
				_pools[o.id] = balls
			"display":
				_case = Node3D.new()
				n.add_child(_case)
				_case_key = ""


## Shows single pieces while they are being moved about, and one merged model the rest of the time.
func merge(layout: ShopLayout, arranging: bool) -> void:
	var want := -1 if arranging else _version
	if want == _merged_for:
		return
	_merged_for = want
	_empty(_merged)
	for o in layout.objects:
		if Furniture.is_wall(o.kind):
			continue
		var piece: Node3D = _pieces[o.id]
		var copy := Node3D.new()
		copy.transform = piece.transform
		_merged.add_child(copy)
		for part in piece.get_children():
			if part is MeshInstance3D:
				part.visible = arranging
				if not arranging:
					Shapes.add(copy, part.mesh, part.material_override)
	Shapes.bake(_merged)


## Television, pool balls and the display case. Returns true when a ball was struck.
func play(sim: GameSim, dt: float) -> bool:
	var shot := false
	for tv in _screens:
		tv.play(sim.game, dt)
	for id: int in _pools:
		var on := sim.customers.any(func(c: Customer) -> bool: return c.table == id and c.state == Customer.State.PLAYING)
		shot = _pools[id].roll(on, dt) or shot
	if _case != null:
		var counts := [mini(sim.in_display("samosa"), 10), mini(sim.in_display("cake"), 8)]
		if str(counts) != _case_key:
			_case_key = str(counts)
			_empty(_case)
			for i: int in counts[0]:
				Shapes.samosa(_case, Vector3(-0.44 + (i % 5) * 0.22, 0.745 + 0.05 * (i / 5), 0.04 - 0.1 * (i / 5)))
			for i: int in counts[1]:
				Shapes.cake(_case, Vector3(-0.42 + i * 0.12, 0.97, 0.02))
			Shapes.bake(_case)
	return shot


func piece(id: int) -> Node3D:
	return _pieces.get(id)


const BASICS := ["milk", "leaves", "sugar", "flour", "chicken", "vegetables", "noodles", "oil"]


## The shelf shows what is really there: one packet for each pack, up to a few.
func show_stock(stock: Stock) -> void:
	var counts := {}
	for item: String in Stock.ITEMS:
		var packs := mini(ceili(stock.amount(item) / Stock.ITEMS[item].pack - 0.02), 4)
		if item in BASICS or (packs > 0 and item not in ["samosa", "cake"]):
			counts[item] = packs
	var key := str(counts)
	if key == _goods_key:
		return
	_goods_key = key
	for n in _goods.get_children():
		_goods.remove_child(n)
		n.queue_free()
	var row := 0
	var crowded := counts.size() > BASICS.size()
	for item: String in counts:
		var level: float = [1.2, 1.2, 0.8, 0.4, 0.8, 0.4, 0.02, 0.02][row] if not crowded else [1.2, 0.8, 0.4, 0.02][row % 4]
		var middle: float = [-0.24, 0.24, -0.24, -0.24, 0.24, 0.24, -0.24, 0.24][row] if not crowded else -0.36 + 0.24 * (row / 4)
		var many: int = counts[item] if not crowded else mini(counts[item], 2)
		for i in many:
			_packet(item, Vector3(0.0, level, middle + (i - (1.5 if not crowded else 0.5)) * 0.105))
		row += 1
	Shapes.bake(_goods)


func _packet(item: String, at: Vector3) -> void:
	match item:
		"milk":
			Shapes.box(_goods, Vector3(0.09, 0.17, 0.08), Color("f5f3ec"), at + Vector3(0, 0.085, 0))
			Shapes.box(_goods, Vector3(0.092, 0.05, 0.082), Color("3d7dbb"), at + Vector3(0, 0.08, 0))
		"leaves":
			Shapes.box(_goods, Vector3(0.09, 0.14, 0.07), Color("7b3b26"), at + Vector3(0, 0.07, 0))
			Shapes.box(_goods, Vector3(0.092, 0.05, 0.072), Color("e0b04a"), at + Vector3(0, 0.07, 0))
		"sugar":
			Shapes.box(_goods, Vector3(0.1, 0.14, 0.085), Color("e9eef0"), at + Vector3(0, 0.07, 0))
		"flour":
			Shapes.cylinder(_goods, 0.04, 0.055, 0.2, Color("d9cba8"), at + Vector3(0, 0.1, 0))
		"chicken":
			Shapes.box(_goods, Vector3(0.18, 0.05, 0.09), Color("dfe6e8"), at + Vector3(0, 0.025, 0))
			Shapes.box(_goods, Vector3(0.16, 0.03, 0.075), Color("d98d84"), at + Vector3(0, 0.05, 0))
		"vegetables":
			Shapes.ball(_goods, 0.05, Color("b04a5a"), at + Vector3(-0.05, 0.05, 0))
			Shapes.ball(_goods, 0.05, Color("cf4a2c"), at + Vector3(0.06, 0.05, 0.01))
		"noodles":
			Shapes.box(_goods, Vector3(0.14, 0.07, 0.09), Color("ecd28d"), at + Vector3(0, 0.035, 0))
			Shapes.box(_goods, Vector3(0.142, 0.03, 0.092), Color("c23b2a"), at + Vector3(0, 0.035, 0))
		"oil":
			Shapes.cylinder(_goods, 0.035, 0.035, 0.18, Color("e2b53c"), at + Vector3(0, 0.09, 0))
			Shapes.cylinder(_goods, 0.018, 0.014, 0.04, Color("c23b2a"), at + Vector3(0, 0.2, 0))
		"rice", "charcoal", "beans":
			var sack := {"rice": Color("efe6d0"), "charcoal": Color("3a3634"), "beans": Color("6b4a35")}
			Shapes.cylinder(_goods, 0.048, 0.04, 0.17, sack[item], at + Vector3(0, 0.085, 0))
			Shapes.ball(_goods, 0.04, sack[item].darkened(0.15), at + Vector3(0, 0.17, 0), Vector3(1, 0.5, 1))
		"meat":
			Shapes.box(_goods, Vector3(0.18, 0.05, 0.09), Color("dfe6e8"), at + Vector3(0, 0.025, 0))
			Shapes.box(_goods, Vector3(0.16, 0.035, 0.075), Color("a8402f"), at + Vector3(0, 0.05, 0))
		"lemon":
			for i in 3:
				Shapes.ball(_goods, 0.032, Color("e2c53c"), at + Vector3(0.05 * (i - 1), 0.03, 0.02 * (i % 2)))
		"raksi", "beer", "rum":
			var glass: Color = {"raksi": Color("c9d6d8"), "beer": Color("6b3a1a"), "rum": Color("7a2a1a")}[item]
			Shapes.cylinder(_goods, 0.034, 0.034, 0.15, glass, at + Vector3(0, 0.075, 0))
			Shapes.cylinder(_goods, 0.028, 0.012, 0.07, glass, at + Vector3(0, 0.185, 0))


func _rack() -> void:
	var c := ShopLayout.RACK.get_center()
	var n := Node3D.new()
	add_child(n)
	for y: float in [0.38, 0.78, 1.18]:
		Shapes.slab(n, Vector3(0.4, 0.03, 1.0), "plank", Color("b58a5c"), Vector3(c.x, y, c.y))
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.48, 0.48]:
			Shapes.box(n, Vector3(0.035, 1.45, 0.035), Color("7a5a3f"), Vector3(c.x + x, 0.72, c.y + z))
	Shapes.bake(n)
	_goods.position = Vector3(c.x, 0.015, c.y)
	add_child(_goods)


## The corner shop next door: a counter, sacks, hanging packets and an awning facing the street.
func _kirana(at: Vector3) -> void:
	var n := Node3D.new()
	_around.add_child(n)
	Shapes.slab(n, Vector3(1.7, 0.8, 0.34), "plank", TEAL.darkened(0.12), at + Vector3(0, 0.4, 0))
	Shapes.box(n, Vector3(1.8, 0.05, 0.42), Color("c9b48d"), at + Vector3(0, 0.82, 0))
	for i in 6:
		var stripe := Shapes.box(n, Vector3(0.31, 0.03, 0.75), Color("c9572e") if i % 2 == 0 else Color("efe3c8"), at + Vector3(-0.775 + i * 0.31, 1.75, 0.1))
		stripe.rotation.x = 0.35
	for x: float in [-0.88, 0.88]:
		Shapes.box(n, Vector3(0.04, 1.65, 0.04), Color("6b5842"), at + Vector3(x, 0.82, 0.4))
	for i in 5:
		Shapes.ball(n, 0.055, [Color("cf4a2c"), MARIGOLD, Color("7d9a45")][i % 3], at + Vector3(-0.6 + i * 0.13, 0.89, 0.03))
		Shapes.cylinder(n, 0.05, 0.05, 0.14, [Color("b98a4a"), Color("8a3b30")][i % 2], at + Vector3(0.15 + i * 0.13, 0.92, 0))
	for i in 8:
		Shapes.box(n, Vector3(0.11, 0.16, 0.02), [Color("c23b2a"), MARIGOLD, Color("4d7d3a"), Color("3d7dbb")][i % 4], at + Vector3(-0.7 + i * 0.2, 1.42 - (i % 2) * 0.05, 0.3))
	for i in 2:
		Shapes.cylinder(n, 0.15, 0.13, 0.36, Color("d9cba8"), at + Vector3(1.12 + i * 0.32, 0.18, 0.2))
		Shapes.ball(n, 0.12, [Color("f5f3ec"), Color("c98f4a")][i], at + Vector3(1.12 + i * 0.32, 0.35, 0.2), Vector3(1, 0.4, 1))
	Shapes.box(n, Vector3(1.3, 0.3, 0.03), Color("2f5d62"), at + Vector3(0, 2.05, 0.02))
	Shapes.bake(n)
	_text(_around, "किराना", at + Vector3(0, 2.05, 0.05), 56, Color("ffe9bd"))


## The furniture shop on the other side: chairs outside, rolls of cloth, tins of paint.
func _bazaar(at: Vector3) -> void:
	var n := Node3D.new()
	_around.add_child(n)
	Shapes.slab(n, Vector3(1.7, 0.8, 0.34), "plank", Color("8f6240"), at + Vector3(0, 0.4, 0))
	Shapes.box(n, Vector3(1.8, 0.05, 0.42), Color("e8dcc0"), at + Vector3(0, 0.82, 0))
	for i in 6:
		var stripe := Shapes.box(n, Vector3(0.31, 0.03, 0.75), Color("3d5a8a") if i % 2 == 0 else Color("efe3c8"), at + Vector3(-0.775 + i * 0.31, 1.75, 0.1))
		stripe.rotation.x = 0.35
	for x: float in [-0.88, 0.88]:
		Shapes.box(n, Vector3(0.04, 1.65, 0.04), Color("6b5842"), at + Vector3(x, 0.82, 0.4))
	for i in 5:
		Shapes.cylinder(n, 0.06, 0.06, 0.12, Color("c5ccd0"), at + Vector3(-0.65 + i * 0.16, 0.9, 0))
		Shapes.cylinder(n, 0.052, 0.052, 0.01, Color(SPLASH[i]), at + Vector3(-0.65 + i * 0.16, 0.965, 0))
	for i in 4:
		var roll := Shapes.cylinder(n, 0.045, 0.045, 0.34, [Color("8f3b32"), Color("e0a93c"), Color("4f8a5b"), Color("7a4a78")][i], at + Vector3(0.38 + (i % 3) * 0.1, 0.89 + 0.08 * (i / 3), 0))
		roll.rotation.x = PI / 2
	for i in 2:
		var stool := at + Vector3(-1.2 - i * 0.42, 0, 0.12)
		Shapes.cylinder(n, 0.15, 0.15, 0.05, [Color("3f7f86"), Color("b8503a")][i], stool + Vector3(0, 0.44, 0))
		for a in 3:
			Shapes.cylinder(n, 0.016, 0.016, 0.42, Color("6e523a"), stool + Vector3(cos(a * TAU / 3) * 0.1, 0.21, sin(a * TAU / 3) * 0.1))
	Shapes.box(n, Vector3(1.3, 0.3, 0.03), Color("6b3524"), at + Vector3(0, 2.05, 0.02))
	Shapes.bake(n)
	_text(_around, "फर्निचर", at + Vector3(0, 2.05, 0.05), 56, Color("ffe9bd"))


const COUNTER := 0.62
const GAS_X := 5.6


## Red cylinders under the counter: the one in use, and the spare if there is one.
func show_gas(count: int) -> void:
	if _gas_key == str(count):
		return
	_gas_key = str(count)
	for n in _gas.get_children():
		_gas.remove_child(n)
		n.queue_free()
	for i in count:
		var at := Vector3(GAS_X - 0.13 + i * 0.27, 0, 0.75)
		Shapes.cylinder(_gas, 0.115, 0.115, 0.38, Color("c23b2a"), at + Vector3(0, 0.22, 0))
		Shapes.ball(_gas, 0.115, Color("c23b2a"), at + Vector3(0, 0.41, 0), Vector3(1, 0.5, 1))
		Shapes.ring(_gas, 0.055, 0.07, Color("8f2a1f"), at + Vector3(0, 0.5, 0))
	Shapes.bake(_gas)


## The chopping and frying counter along the right wall.
func show_side(owned: bool, look: Dictionary) -> void:
	if owned == _side_shown:
		return
	_side_shown = owned
	_empty(_side)
	if owned:
		var r := ShopLayout.WOK
		var c := r.get_center()
		finished(_side, Vector3(r.size.x - 0.04, 0.84, r.size.y - 0.04), "counter", look, Vector3(c.x + 0.02, 0.42, c.y))
		Shapes.box(_side, Vector3(r.size.x - 0.03, 0.07, r.size.y - 0.03), Color("6e4a35"), Vector3(c.x + 0.012, 0.035, c.y))
		finished(_side, Vector3(r.size.x, 0.06, r.size.y), "top", look, Vector3(c.x, 0.87, c.y))
		Shapes.bake(_side)


## Signboard, shelves of tins, ladles, a garlanded picture, prayer flags and the menu board.
func _wall_things(layout: ShopLayout) -> void:
	var back: Node3D = _walls[0].full[0]
	Shapes.box(back, Vector3(2.1, 0.62, 0.04), Color("6e4a35"), Vector3(3.5, 2.03, 0.03))
	finished(back, Vector3(2.0, 0.52, 0.05), "sign", layout.look, Vector3(3.5, 2.03, 0.035))
	var pale := Color(Finishes.info("sign", layout.look.sign).color).get_luminance() > 0.45
	var name := _text(back, layout.sign_text, Vector3(3.5, 2.02, 0.075), 96, Color("4a2a1c") if pale else Color("ffe9bd"))
	var wide := ThemeDB.fallback_font.get_string_size(layout.sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * name.pixel_size
	name.pixel_size *= minf(1.0, 1.85 / maxf(wide, 0.01))
	for x: float in [1.35, 5.65]:
		Shapes.slab(back, Vector3(1.7, 0.035, 0.2), "plank", Color("b58a5c"), Vector3(x, 1.98, 0.1))
		for i in 7:
			var tin: Color = [Color("bcc3c7"), Color("c9572e"), Color("bcc3c7"), TEAL, MARIGOLD, Color("bcc3c7"), Color("7d9a45")][(i + int(x)) % 7]
			var h := 0.14 + 0.05 * ((i * 3 + int(x)) % 3)
			Shapes.cylinder(back, 0.065, 0.065, h, tin, Vector3(x - 0.69 + i * 0.23, 2.0 + h / 2, 0.1))
			Shapes.cylinder(back, 0.068, 0.068, 0.02, tin.darkened(0.25), Vector3(x - 0.69 + i * 0.23, 2.0 + h, 0.1))
	Shapes.box(back, Vector3(0.9, 0.02, 0.02), Color("6b7277"), Vector3(2.95, 1.42, 0.03))
	for i in 4:
		Shapes.box(back, Vector3(0.014, 0.2, 0.01), Color("bcc3c7"), Vector3(2.62 + i * 0.22, 1.31, 0.035))
		Shapes.ball(back, 0.04, Color("bcc3c7"), Vector3(2.62 + i * 0.22, 1.2, 0.045), Vector3(1, 1, 0.5))
	# Prayer flags in their fixed order: blue, white, red, green, yellow.
	var left: Node3D = _walls[1].full[0]
	for i in 22:
		var color: Color = [Color("3d6fa8"), Color("f3ecd9"), Color("c23b2a"), Color("5d8a4a"), Color("e0b53c")][i % 5]
		Shapes.box(left, Vector3(0.008, 0.15, 0.15), color, Vector3(layout.x0 + 0.03, 2.3 - 0.14 * sin(i / 21.0 * PI), 0.35 + i * 0.205))
	Shapes.box(left, Vector3(0.04, 1.02, 1.42), Color("6e4a35"), Vector3(layout.x0 + 0.02, 1.62, 2.6))
	Shapes.box(left, Vector3(0.05, 0.9, 1.3), Color("35403c"), Vector3(layout.x0 + 0.025, 1.62, 2.6))
	_menu = _text(left, "", Vector3(layout.x0 + 0.06, 1.62, 3.18), 38, Color("f2efe4"))
	_menu2 = _text(left, "", Vector3(layout.x0 + 0.06, 1.62, 2.55), 38, Color("f2efe4"))
	for m: Label3D in [_menu, _menu2]:
		m.rotation.y = PI / 2
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var right: Node3D = _walls[2].full[0]
	var at := Vector3(layout.x1, 1.75, 4.35)
	Shapes.box(right, Vector3(0.03, 0.5, 0.4), Color("8a5b3b"), at + Vector3(-0.02, 0, 0))
	Shapes.box(right, Vector3(0.034, 0.4, 0.3), Color("a9c3cf"), at + Vector3(-0.022, 0, 0))
	for i in 3:
		var roof := PrismMesh.new()
		roof.size = Vector3(0.24 - i * 0.06, 0.09, 0.006)
		Shapes.add(right, roof, Shapes.material(Color("8a3b2b")), at + Vector3(-0.043, -0.08 + i * 0.09, 0)).rotation.y = -PI / 2
	for i in 17:
		var k := i / 16.0
		Shapes.ball(right, 0.028, MARIGOLD if i % 2 == 0 else Color("c9572e"), at + Vector3(-0.05, 0.26 - 0.42 * sin(k * PI), lerpf(-0.21, 0.21, k)))


## What is on the board today, with its prices in Nepali figures. The special is marked "today".
func show_menu(sim: GameSim) -> void:
	var lines: Array[String] = []
	for dish in sim.offered():
		lines.append("%s%s   रु %s" % ["आज " if sim.special == dish else "", Dishes.ALL[dish].nepali, nepali_number(sim.price_on_board(dish))])
	var text := "\n".join(lines)
	if text != _menu_key:
		_menu_key = text
		# A long menu is written smaller, in two columns.
		var rows := lines.size() if lines.size() <= 5 else ceili(lines.size() / 2.0)
		_menu.text = "\n".join(lines.slice(0, rows))
		_menu2.text = "\n".join(lines.slice(rows))
		for m: Label3D in [_menu, _menu2]:
			m.pixel_size = 0.0042 * (1.0 if lines.size() <= 5 else minf(0.62, 4.6 / rows))


static func nepali_number(v: float) -> String:
	var out := ""
	for c in str(roundi(v)):
		out += "०१२३४५६७८९"[int(c)]
	return out


func _text(parent: Node3D, text: String, pos: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0042
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l
