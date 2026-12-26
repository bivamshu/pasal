class_name Room
extends Node3D
## The grey-box shop and a slice of street. Walls between the camera and the player drop to a low edge.

const WALL_H := 2.5
const STUB_H := 0.22
const GREY := Color("b9b6b0")

var _walls: Array[Dictionary] = []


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


func _furniture() -> void:
	Shapes.box(self, Vector3(6.6, 0.84, 0.58), Color("9a958c"), Vector3(3.5, 0.42, 0.33))
	Shapes.box(self, Vector3(6.7, 0.06, COUNTER), Color("7d7f82"), Vector3(3.5, 0.87, 0.335))
	for t in ShopLayout.TABLES:
		Shapes.box(self, Vector3(0.75, 0.05, 0.75), Color("a58a68"), Vector3(t.x, 0.7, t.y))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				Shapes.box(self, Vector3(0.05, 0.68, 0.05), Color("7c684f"), Vector3(t.x + sx * 0.32, 0.34, t.y + sz * 0.32))
			Shapes.cylinder(self, 0.14, 0.16, 0.05, Color("a58a68"), Vector3(t.x + sx * ShopLayout.SEAT_X, 0.43, t.y))
			Shapes.cylinder(self, 0.12, 0.05, 0.42, Color("7c684f"), Vector3(t.x + sx * ShopLayout.SEAT_X, 0.2, t.y))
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
