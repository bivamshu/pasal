class_name Furnish
extends RefCounted
## Builds the model of each piece of furniture, standing on the floor at its own centre.

const WOOD := Color("a58a68")
const DARK := Color("7c684f")


static func build(parent: Node3D, kind: String) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	match kind:
		"table":
			_table(n, Vector2(0.75, 0.75))
		"long_table":
			_table(n, Vector2(0.75, 1.5))
		"fridge":
			Shapes.box(n, Vector3(0.58, 1.45, 0.56), Color("c3d3d6"), Vector3(0, 0.75, 0))
			Shapes.box(n, Vector3(0.6, 0.02, 0.58), Color("8fa5aa"), Vector3(0, 1.0, 0))
			Shapes.box(n, Vector3(0.03, 0.3, 0.03), Color("6d7f84"), Vector3(-0.2, 0.75, 0.295))
			Shapes.box(n, Vector3(0.03, 0.16, 0.03), Color("6d7f84"), Vector3(-0.2, 1.15, 0.295))
		"plant":
			Shapes.cylinder(n, 0.15, 0.11, 0.24, Color("a8573a"), Vector3(0, 0.12, 0))
			for i in 7:
				var a := TAU * i / 6.0
				var r := 0.0 if i == 6 else 0.11
				var h := 0.5 if i == 6 else 0.4
				Shapes.ball(n, 0.09, Color("55753f"), Vector3(cos(a) * r, h - 0.08, sin(a) * r))
				Shapes.ball(n, 0.055, Color("e0912b"), Vector3(cos(a) * r * 1.1, h, sin(a) * r * 1.1), Vector3(1, 0.7, 1))
		"rug":
			Shapes.box(n, Vector3(1.5, 0.012, 1.0), Color("8f3b32"), Vector3(0, 0.018, 0))
			Shapes.box(n, Vector3(1.34, 0.014, 0.84), Color("cf9a45"), Vector3(0, 0.018, 0))
			Shapes.box(n, Vector3(1.24, 0.016, 0.74), Color("3c5a66"), Vector3(0, 0.018, 0))
			for x: float in [-0.38, 0.0, 0.38]:
				var d := Shapes.box(n, Vector3(0.24, 0.018, 0.24), Color("e2c58d"), Vector3(x, 0.018, 0))
				d.rotation.y = PI / 4
		"photo":
			Shapes.box(n, Vector3(0.7, 0.48, 0.03), DARK, Vector3(0, 1.55, 0.015))
			Shapes.box(n, Vector3(0.62, 0.4, 0.032), Color("86b3cf"), Vector3(0, 1.55, 0.016))
			for p: Array in [[-0.13, 0.2], [0.14, 0.15]]:
				var m := PrismMesh.new()
				m.size = Vector3(p[1] * 1.7, p[1], 0.006)
				Shapes.add(n, m, Shapes.material(Color("f2f4f5")), Vector3(p[0], 1.35 + p[1] / 2.0 + 0.02, 0.035))
		"clock":
			var rim := Shapes.cylinder(n, 0.19, 0.19, 0.04, Color("7b2f27"), Vector3(0, 1.6, 0.02))
			var face := Shapes.cylinder(n, 0.16, 0.16, 0.044, Color("f3ecd9"), Vector3(0, 1.6, 0.021))
			rim.rotation.x = PI / 2
			face.rotation.x = PI / 2
			Shapes.box(n, Vector3(0.014, 0.12, 0.006), Color("33291f"), Vector3(0, 1.65, 0.046))
			Shapes.box(n, Vector3(0.09, 0.014, 0.006), Color("33291f"), Vector3(0.04, 1.6, 0.046))
	return n


## Puts a built model where the layout says it belongs.
static func put(n: Node3D, kind: String, pos: Vector2, turn: int) -> void:
	if not Furniture.is_wall(kind):
		n.position = Vector3(pos.x, 0, pos.y)
		n.rotation.y = turn * PI / 2
		return
	var r := ShopLayout.ROOM
	n.position = [Vector3(pos.x, 0, 0), Vector3(0, 0, pos.x), Vector3(r.x, 0, pos.x), Vector3(pos.x, 0, r.y)][turn]
	n.rotation.y = [0.0, PI / 2, -PI / 2, PI][turn]


## Paints the whole model one colour, to show whether it fits.
static func tint(n: Node, color: Color) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.material_override = Shapes.material(color)
		tint(c, color)


static func _table(n: Node3D, top: Vector2) -> void:
	Shapes.box(n, Vector3(top.x, 0.05, top.y), WOOD, Vector3(0, 0.7, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Shapes.box(n, Vector3(0.05, 0.68, 0.05), DARK, Vector3(sx * (top.x / 2 - 0.055), 0.34, sz * (top.y / 2 - 0.055)))
		for z: float in ([0.0] if top.y < 1.0 else [-0.38, 0.38]):
			Shapes.cylinder(n, 0.14, 0.16, 0.05, WOOD, Vector3(sx * 0.6, 0.43, z))
			Shapes.cylinder(n, 0.12, 0.05, 0.42, DARK, Vector3(sx * 0.6, 0.2, z))
