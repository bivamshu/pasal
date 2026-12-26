class_name Room
extends Node3D
## The grey-box shop and a slice of street. Walls between the camera and the player drop to a low edge.

const WALL_H := 2.5
const STUB_H := 0.22
const GREY := Color("b9b6b0")

var _walls: Array[Dictionary] = []
var _pieces := {}  ## object id to its model
var _version := -1
var _goods := Node3D.new()
var _goods_key := ""


func _ready() -> void:
	var r := ShopLayout.ROOM
	Shapes.box(self, Vector3(60, 0.1, 30), Color("8b8984"), Vector3(3, -0.09, 8))
	Shapes.box(self, Vector3(60, 0.1, 1.2), Color("a19e97"), Vector3(3, -0.05, 5.75))
	Shapes.box(self, Vector3(r.x, 0.1, r.y), Color("b7b0a3"), Vector3(r.x / 2, -0.04, r.y / 2))
	for x in range(1, 7):
		Shapes.box(self, Vector3(0.012, 0.102, r.y), Color("a8a194"), Vector3(x, -0.04, r.y / 2))
	for z in range(1, 5):
		Shapes.box(self, Vector3(r.x, 0.102, 0.012), Color("a8a194"), Vector3(r.x / 2, -0.04, z))

	_wall(Vector3(0, 0, -1), [[Vector3(r.x / 2, 0, -0.06), Vector2(r.x + 0.24, 0.12)]])
	_wall(Vector3(-1, 0, 0), [[Vector3(-0.06, 0, r.y / 2), Vector2(0.12, r.y)]])
	_wall(Vector3(1, 0, 0), [[Vector3(r.x + 0.06, 0, r.y / 2), Vector2(0.12, r.y)]])
	var d := ShopLayout.DOOR
	_wall(Vector3(0, 0, 1), [
		[Vector3(d.x / 2, 0, r.y + 0.06), Vector2(d.x, 0.12)],
		[Vector3((d.y + r.x) / 2, 0, r.y + 0.06), Vector2(r.x - d.y, 0.12)]])
	_furniture()
	_signs()
	_rack()
	_kirana()
	# Plain blocks suggest the neighbours without pretending to be finished art.
	_neighbour(Vector3(-1, 0, 0), Vector3(-3.4, 0, 2.4), 3.4)
	_neighbour(Vector3(1, 0, 0), Vector3(10.6, 0, 2.4), 2.6)


func face_camera(yaw: float) -> void:
	var to_camera := Vector3(sin(yaw), 0, cos(yaw))
	for w in _walls:
		var near: bool = w.normal.dot(to_camera) > 0.1
		for n: Node3D in w.full:
			n.visible = not near
		for n: Node3D in w.stub:
			n.visible = near


func _wall(normal: Vector3, parts: Array) -> void:
	var w := {"normal": normal, "full": [], "stub": []}
	for p: Array in parts:
		var at: Vector3 = p[0]
		var size: Vector2 = p[1]
		w.full.append(Shapes.box(self, Vector3(size.x, WALL_H, size.y), GREY, at + Vector3(0, WALL_H / 2, 0)))
		w.stub.append(Shapes.box(self, Vector3(size.x, STUB_H, size.y), GREY.darkened(0.12), at + Vector3(0, STUB_H / 2, 0)))
	_walls.append(w)


func _neighbour(normal: Vector3, at: Vector3, height: float) -> void:
	_walls.append({"normal": normal,
		"full": [Shapes.box(self, Vector3(5, height, 5), Color("a5a199"), at + Vector3(0, height / 2, 0))],
		"stub": [Shapes.box(self, Vector3(5, 0.16, 5), Color("a5a199"), at + Vector3(0, 0.08, 0))]})


## Rebuilds the movable furniture when the layout has changed.
func show_layout(layout: ShopLayout) -> void:
	if _version == layout.version:
		return
	_version = layout.version
	for id: int in _pieces:
		for w in _walls:
			w.full.erase(_pieces[id])
		_pieces[id].queue_free()
	_pieces.clear()
	for o in layout.objects:
		var n := Furnish.build(self, o.kind)
		Furnish.put(n, o.kind, o.pos, o.turn)
		_pieces[o.id] = n
		if Furniture.is_wall(o.kind):
			_walls[[0, 1, 2, 3][o.turn]].full.append(n)


func piece(id: int) -> Node3D:
	return _pieces.get(id)


## The shelf shows what is really there: one packet for each pack, up to a few.
func show_stock(stock: Stock) -> void:
	var counts: Array[int] = []
	for item: String in Stock.ITEMS:
		counts.append(mini(ceili(stock.amount(item) / Stock.ITEMS[item].pack - 0.02), 4))
	var key := str(counts)
	if key == _goods_key:
		return
	_goods_key = key
	for n in _goods.get_children():
		_goods.remove_child(n)
		n.queue_free()
	var row := 0
	for item: String in Stock.ITEMS:
		var level: float = [1.2, 1.2, 0.8, 0.4, 0.8, 0.4][row]
		var half: float = [-0.24, 0.24, -0.24, -0.24, 0.24, 0.24][row]
		for i in counts[row]:
			_packet(item, Vector3(0.0, level, half + (i - 1.5) * 0.105))
		row += 1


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


func _rack() -> void:
	var c := ShopLayout.RACK.get_center()
	for y: float in [0.38, 0.78, 1.18]:
		Shapes.box(self, Vector3(0.4, 0.03, 1.0), Color("8a7356"), Vector3(c.x, y, c.y))
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.48, 0.48]:
			Shapes.box(self, Vector3(0.035, 1.45, 0.035), Color("6b5842"), Vector3(c.x + x, 0.72, c.y + z))
	_goods.position = Vector3(c.x, 0.015, c.y)
	add_child(_goods)


## The corner shop next door: a counter, crates and an awning facing the street.
func _kirana() -> void:
	var at := Vector3(ShopLayout.KIRANA_SPOT.x, 0, 5.12)
	Shapes.box(self, Vector3(1.7, 0.8, 0.34), Color("4f7f82"), at + Vector3(0, 0.4, 0))
	Shapes.box(self, Vector3(1.8, 0.05, 0.42), Color("c9b48d"), at + Vector3(0, 0.82, 0))
	for i in 6:
		var stripe := Shapes.box(self, Vector3(0.31, 0.03, 0.75), Color("c9572e") if i % 2 == 0 else Color("efe3c8"), at + Vector3(-0.775 + i * 0.31, 1.75, 0.1))
		stripe.rotation.x = 0.35
	for x: float in [-0.88, 0.88]:
		Shapes.box(self, Vector3(0.04, 1.65, 0.04), Color("6b5842"), at + Vector3(x, 0.82, 0.4))
	for i in 5:
		Shapes.ball(self, 0.055, [Color("cf4a2c"), Color("e0912b"), Color("7d9a45")][i % 3], at + Vector3(-0.6 + i * 0.13, 0.89, 0.03))
		Shapes.cylinder(self, 0.05, 0.05, 0.14, [Color("b98a4a"), Color("8a3b30")][i % 2], at + Vector3(0.15 + i * 0.13, 0.92, 0))
	Shapes.box(self, Vector3(1.3, 0.3, 0.03), Color("2f5d62"), at + Vector3(0, 2.05, 0.02))
	_text("किराना", at + Vector3(0, 2.05, 0.05), 56, Color("ffe9bd"))


func _furniture() -> void:
	Shapes.box(self, Vector3(6.6, 0.84, 0.58), Color("9a958c"), Vector3(3.5, 0.42, 0.33))
	Shapes.box(self, Vector3(6.7, 0.06, COUNTER), Color("7d7f82"), Vector3(3.5, 0.87, 0.335))
	# Wash basin
	Shapes.box(self, Vector3(0.56, 0.05, 0.4), Color("c9ced1"), Vector3(6.25, 0.9, 0.34))
	Shapes.box(self, Vector3(0.46, 0.05, 0.3), Color("6f8f9c"), Vector3(6.25, 0.91, 0.34))
	Shapes.cylinder(self, 0.015, 0.015, 0.26, Color("aeb4b8"), Vector3(6.25, 1.03, 0.1))


const COUNTER := 0.62


func _signs() -> void:
	Shapes.box(self, Vector3(2.0, 0.55, 0.04), Color("a8402f"), Vector3(3.5, 2.05, 0.04))
	_text("पसल", Vector3(3.5, 2.04, 0.075), 96, Color("ffe9bd"))
	Shapes.box(self, Vector3(0.04, 0.9, 1.3), Color("35403c"), Vector3(0.03, 1.65, 2.6))
	var menu := _text("चिया   रु ३०\nमोमो   रु १८०", Vector3(0.06, 1.65, 2.6), 54, Color("f2efe4"))
	menu.rotation.y = PI / 2
	for n: Node3D in [get_child(-1), get_child(-2)]:
		_walls[1].full.append(n)
	for n: Node3D in [get_child(-3), get_child(-4)]:
		_walls[0].full.append(n)


func _text(text: String, pos: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0042
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	add_child(l)
	return l
