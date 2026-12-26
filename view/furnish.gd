class_name Furnish
extends RefCounted
## Builds the model of each piece of furniture, standing on the floor at its own centre.

const DARK := Color("6e523a")
const STEEL := Color("bcc3c7")
## The colour each piece is made in, until somebody repaints it.
const MAIN := {"table": "b8503a", "long_table": "b8503a", "bench_table": "7a4f30", "cafe_table": "3f7f86", "sofa": "4f8a5b",
	"high_table": "8a3b30", "fridge": "c3d3d6", "coffee_machine": "7a4f30", "grill": "8a4a38", "bar": "5b3524", "display": "c39a66",
	"pool_table": "5b3524", "tv": "24282b", "speaker": "2f3336", "plant": "a8573a", "big_plant": "e6ddca", "rug": "8f3b32", "lamp": "e8c987",
	"bookshelf": "7a4f30", "barrel": "8a5b38", "screen": "7a4a2c", "photo": "7c684f", "clock": "7b2f27", "painting": "e8e0d0", "madal": "a4513d",
	"neon": "ff5a6e", "lights": "ffd98a"}


static func build(parent: Node3D, kind: String, color := 0) -> Node3D:
	var main := Color(Furniture.COLORS[color]) if color > 0 else Color(MAIN[kind])
	return Shapes.stamp(parent, "furniture %s %d" % [kind, color], Vector3.ZERO, _model.bind(kind, main))


static func _model(n: Node3D, kind: String, main: Color) -> void:
	match kind:
		"table":
			_table(n, Vector2(0.75, 0.75), main)
		"long_table":
			_table(n, Vector2(0.75, 1.5), main)
		"bench_table":
			Shapes.slab(n, Vector3(0.75, 0.08, 1.5), "plank", main, Vector3(0, 0.69, 0))
			for z: float in [-0.5, 0.5]:
				Shapes.box(n, Vector3(0.5, 0.65, 0.09), DARK, Vector3(0, 0.33, z))
			for x: float in [-0.6, 0.6]:
				Shapes.slab(n, Vector3(0.28, 0.06, 1.45), "plank", main.darkened(0.12), Vector3(x, 0.43, 0))
				for z: float in [-0.55, 0.55]:
					Shapes.box(n, Vector3(0.22, 0.4, 0.07), DARK, Vector3(x, 0.2, z))
		"cafe_table":
			Shapes.cylinder(n, 0.36, 0.36, 0.035, Color("f1efea"), Vector3(0, 0.715, 0))
			Shapes.cylinder(n, 0.03, 0.03, 0.68, Color("2f3336"), Vector3(0, 0.36, 0))
			Shapes.cylinder(n, 0.2, 0.17, 0.03, Color("2f3336"), Vector3(0, 0.02, 0))
			Shapes.cylinder(n, 0.02, 0.026, 0.07, Color("f1efea"), Vector3(0, 0.765, 0))
			Shapes.ball(n, 0.035, Color("d98a8a"), Vector3(0, 0.83, 0))
			for sx: float in [-1.0, 1.0]:
				Shapes.box(n, Vector3(0.36, 0.05, 0.38), main, Vector3(sx * 0.6, 0.44, 0))
				Shapes.box(n, Vector3(0.04, 0.42, 0.38), main, Vector3(sx * 0.77, 0.68, 0))
				for z: float in [-0.16, 0.16]:
					Shapes.box(n, Vector3(0.03, 0.42, 0.03), DARK, Vector3(sx * 0.46, 0.21, z))
					Shapes.box(n, Vector3(0.03, 0.42, 0.03), DARK, Vector3(sx * 0.75, 0.21, z))
		"sofa":
			Shapes.slab(n, Vector3(0.62, 0.05, 1.0), "plank", Color("b58a5c"), Vector3(0, 0.45, 0))
			for z: float in [-0.4, 0.4]:
				Shapes.box(n, Vector3(0.5, 0.42, 0.05), DARK, Vector3(0, 0.22, z))
			for sx: float in [-1.0, 1.0]:
				Shapes.box(n, Vector3(0.46, 0.34, 1.46), main.darkened(0.12), Vector3(sx * 0.64, 0.2, 0))
				Shapes.box(n, Vector3(0.14, 0.42, 1.46), main, Vector3(sx * 0.81, 0.56, 0))
				for z: float in [-0.36, 0.36]:
					Shapes.ball(n, 0.3, main.lightened(0.08), Vector3(sx * 0.6, 0.38, z), Vector3(0.68, 0.24, 1.1))
				Shapes.ball(n, 0.13, Color("e0a93c"), Vector3(sx * 0.7, 0.55, 0.55 * sx), Vector3(0.5, 1, 1))
		"high_table":
			Shapes.cylinder(n, 0.3, 0.3, 0.04, main, Vector3(0, 1.04, 0))
			Shapes.cylinder(n, 0.03, 0.03, 1.0, Color("2f3336"), Vector3(0, 0.52, 0))
			Shapes.cylinder(n, 0.22, 0.18, 0.03, Color("2f3336"), Vector3(0, 0.02, 0))
			for sx: float in [-1.0, 1.0]:
				Shapes.cylinder(n, 0.16, 0.17, 0.06, main, Vector3(sx * 0.6, 0.76, 0))
				Shapes.cylinder(n, 0.022, 0.022, 0.72, STEEL, Vector3(sx * 0.6, 0.38, 0))
				Shapes.cylinder(n, 0.17, 0.14, 0.03, STEEL, Vector3(sx * 0.6, 0.02, 0))
				Shapes.ring(n, 0.12, 0.14, STEEL, Vector3(sx * 0.6, 0.3, 0))
		"fridge":
			Shapes.box(n, Vector3(0.58, 1.45, 0.56), main, Vector3(0, 0.75, 0))
			Shapes.box(n, Vector3(0.6, 0.02, 0.58), main.darkened(0.25), Vector3(0, 1.0, 0))
			Shapes.box(n, Vector3(0.03, 0.3, 0.03), main.darkened(0.45), Vector3(-0.2, 0.75, 0.295))
			Shapes.box(n, Vector3(0.03, 0.16, 0.03), main.darkened(0.45), Vector3(-0.2, 1.15, 0.295))
		"coffee_machine", "grill", "bar":
			var w: float = Furniture.KINDS[kind].size.x
			Shapes.slab(n, Vector3(w - 0.04, 0.84, 0.6), "brick" if kind == "grill" else "plank", main, Vector3(0, 0.42, 0))
			Shapes.box(n, Vector3(w, 0.05, 0.65), Color("a3a9ab") if kind != "bar" else Color("3a2418"), Vector3(0, 0.875, 0))
			if kind == "bar":
				Shapes.box(n, Vector3(w - 0.1, 0.03, 0.03), Color("c9a24a"), Vector3(0, 0.2, 0.33))
			for side: float in [-1.0, 1.0]:
				Shapes.box(n, Vector3(0.03, 0.7, 0.02), DARK, Vector3(side * w * 0.25, 0.45, 0.305))
		"display":
			Shapes.slab(n, Vector3(1.16, 0.7, 0.56), "plank", main, Vector3(0, 0.35, 0))
			Shapes.box(n, Vector3(1.2, 0.04, 0.6), Color("f1efea"), Vector3(0, 0.72, 0))
			for x: float in [-0.58, 0.58]:
				for z: float in [-0.28, 0.28]:
					Shapes.box(n, Vector3(0.02, 0.46, 0.02), STEEL, Vector3(x, 0.97, z))
			Shapes.box(n, Vector3(1.16, 0.015, 0.5), Color("dfe9ea"), Vector3(0, 0.96, -0.02))
			Shapes.box(n, Vector3(1.2, 0.03, 0.6), STEEL, Vector3(0, 1.21, 0))
		"pool_table":
			Shapes.box(n, Vector3(2.1, 0.2, 1.2), main, Vector3(0, 0.68, 0))
			Shapes.box(n, Vector3(1.86, 0.02, 0.96), Color("2f7d55"), Vector3(0, 0.785, 0))
			for z: float in [-0.52, 0.52]:
				Shapes.box(n, Vector3(1.9, 0.05, 0.06), main.lightened(0.12), Vector3(0, 0.8, z))
			for x: float in [-0.98, 0.98]:
				Shapes.box(n, Vector3(0.06, 0.05, 1.0), main.lightened(0.12), Vector3(x, 0.8, 0))
			for x: float in [-0.93, 0.0, 0.93]:
				for z: float in [-0.48, 0.48]:
					Shapes.cylinder(n, 0.05, 0.05, 0.012, Color("15181a"), Vector3(x, 0.8, z))
			for x: float in [-0.85, 0.85]:
				for z: float in [-0.42, 0.42]:
					Shapes.cylinder(n, 0.05, 0.08, 0.6, main.darkened(0.2), Vector3(x, 0.3, z))
		"tv":
			Shapes.box(n, Vector3(1.2, 0.72, 0.05), main, Vector3(0, 1.62, 0.03))
		"speaker":
			Shapes.box(n, Vector3(0.32, 0.95, 0.3), main, Vector3(0, 0.48, 0))
			for y: Array in [[0.3, 0.11], [0.6, 0.09], [0.8, 0.045]]:
				var cone := Shapes.cylinder(n, y[1], y[1], 0.02, Color("8b8f92"), Vector3(0, y[0], 0.15))
				cone.rotation.x = PI / 2
		"big_plant":
			Shapes.cylinder(n, 0.16, 0.2, 0.34, main, Vector3(0, 0.17, 0))
			Shapes.cylinder(n, 0.025, 0.018, 0.7, DARK, Vector3(0, 0.6, 0))
			for i in 11:
				var a := i * 2.4
				var leaf := Shapes.ball(n, 0.2, Color("4f7a45") if i % 2 == 0 else Color("638f50"), Vector3(cos(a) * 0.17, 0.68 + i * 0.065, sin(a) * 0.17), Vector3(1, 0.16, 0.5))
				leaf.rotation = Vector3(0, -a, 0.45)
		"lamp":
			Shapes.cylinder(n, 0.14, 0.12, 0.03, DARK, Vector3(0, 0.02, 0))
			Shapes.cylinder(n, 0.014, 0.014, 1.35, DARK, Vector3(0, 0.7, 0))
			var shade := CylinderMesh.new()
			shade.bottom_radius = 0.19
			shade.top_radius = 0.12
			shade.height = 0.24
			Shapes.add(n, shade, Shapes.material(main, 1.0, 0.9), Vector3(0, 1.45, 0))
		"bookshelf":
			Shapes.box(n, Vector3(1.0, 1.7, 0.03), main.darkened(0.25), Vector3(0, 0.85, -0.15))
			for x: float in [-0.485, 0.485]:
				Shapes.box(n, Vector3(0.03, 1.7, 0.32), main, Vector3(x, 0.85, 0))
			for y in 5:
				Shapes.box(n, Vector3(0.96, 0.03, 0.32), main, Vector3(0, 0.05 + y * 0.41, 0))
				if y == 4:
					continue
				for i in 11:
					if (i * 7 + y * 3) % 10 == 0:
						continue
					var h := 0.24 + 0.03 * ((i * 5 + y) % 4)
					Shapes.box(n, Vector3(0.055, h, 0.2), [Color("a4513d"), Color("3f7f86"), Color("e0a93c"), Color("f0e6d2"), Color("4f6f4a"), Color("6a4a70")][(i * 3 + y) % 6], Vector3(-0.42 + i * 0.083, 0.065 + y * 0.41 + h / 2, 0.02))
		"barrel":
			Shapes.cylinder(n, 0.19, 0.24, 0.36, main, Vector3(0, 0.18, 0))
			Shapes.cylinder(n, 0.24, 0.19, 0.36, main, Vector3(0, 0.54, 0))
			for y: float in [0.1, 0.36, 0.62]:
				Shapes.ring(n, 0.2, 0.235 if y != 0.36 else 0.255, Color("4a4d50"), Vector3(0, y, 0))
			Shapes.cylinder(n, 0.1, 0.05, 0.16, Color("c98f4a"), Vector3(0, 0.8, 0))
		"screen":
			for i in 3:
				var x := (i - 1) * 0.4
				Shapes.slab(n, Vector3(0.36, 1.35, 0.03), "carved", main, Vector3(x, 0.8, 0))
				for side: float in [-0.19, 0.19]:
					Shapes.box(n, Vector3(0.03, 1.55, 0.05), main.darkened(0.3), Vector3(x + side, 0.78, 0))
				Shapes.box(n, Vector3(0.4, 0.05, 0.05), main.darkened(0.3), Vector3(x, 1.5, 0))
		"painting":
			Shapes.box(n, Vector3(0.9, 0.62, 0.03), Color("2f3336"), Vector3(0, 1.58, 0.015))
			Shapes.box(n, Vector3(0.84, 0.56, 0.032), main, Vector3(0, 1.58, 0.016))
			for p: Array in [[-0.2, 0.05, 0.16, "c23b2a"], [0.12, -0.06, 0.13, "33425e"], [0.24, 0.13, 0.07, "e0a93c"]]:
				var dot := Shapes.cylinder(n, p[2], p[2], 0.006, Color(p[3]), Vector3(p[0], 1.58 + p[1], 0.035 + p[2] * 0.02))
				dot.rotation.x = PI / 2
		"madal":
			var body := Shapes.cylinder(n, 0.1, 0.13, 0.26, main, Vector3(-0.13, 1.55, 0.13))
			var other := Shapes.cylinder(n, 0.13, 0.1, 0.26, main, Vector3(0.13, 1.55, 0.13))
			for part: Node3D in [body, other]:
				part.rotation.z = PI / 2
			for x: float in [-0.265, 0.265]:
				var skin := Shapes.cylinder(n, 0.1, 0.1, 0.012, Color("f0e6d2"), Vector3(x, 1.55, 0.13))
				skin.rotation.z = PI / 2
				Shapes.box(n, Vector3(0.012, 0.3, 0.012), DARK, Vector3(x * 0.8, 1.78, 0.05))
		"neon":
			var glow := Shapes.material(main, 1.0, 1.8)
			var cool := Shapes.material(Color("6fe3ff"), 1.0, 1.5)
			var frame := TorusMesh.new()
			frame.inner_radius = 0.2
			frame.outer_radius = 0.23
			Shapes.add(n, frame, glow, Vector3(0.22, 1.6, 0.04)).rotation.x = PI / 2
			for p: Array in [[Vector3(-0.22, 1.5, 0.04), Vector3(0.03, 0.34, 0.03), 0.35], [Vector3(-0.06, 1.5, 0.04), Vector3(0.03, 0.34, 0.03), -0.35], [Vector3(-0.14, 1.66, 0.04), Vector3(0.3, 0.03, 0.03), 0.0], [Vector3(0.22, 1.6, 0.04), Vector3(0.2, 0.03, 0.03), 0.6]]:
				var tube := BoxMesh.new()
				tube.size = p[1]
				Shapes.add(n, tube, cool, p[0]).rotation.z = p[2]
		"lights":
			for i in 13:
				var k := i / 12.0
				var y := 1.8 - 0.22 * sin(k * PI)
				Shapes.box(n, Vector3(0.13, 0.008, 0.008), Color("2f3336"), Vector3(-0.72 + k * 1.44, y + 0.03, 0.03))
				var bulb := SphereMesh.new()
				bulb.radius = 0.024
				bulb.height = 0.048
				bulb.radial_segments = 8
				bulb.rings = 4
				Shapes.add(n, bulb, Shapes.material(main, 1.0, 1.4), Vector3(-0.72 + k * 1.44, y, 0.035))
		"plant":
			Shapes.cylinder(n, 0.15, 0.11, 0.24, main, Vector3(0, 0.12, 0))
			for i in 7:
				var a := TAU * i / 6.0
				var r := 0.0 if i == 6 else 0.11
				var h := 0.5 if i == 6 else 0.4
				Shapes.ball(n, 0.09, Color("55753f"), Vector3(cos(a) * r, h - 0.08, sin(a) * r))
				Shapes.ball(n, 0.055, Color("e0912b"), Vector3(cos(a) * r * 1.1, h, sin(a) * r * 1.1), Vector3(1, 0.7, 1))
		"rug":
			Shapes.box(n, Vector3(1.5, 0.012, 1.0), main, Vector3(0, 0.018, 0))
			Shapes.box(n, Vector3(1.34, 0.014, 0.84), Color("cf9a45"), Vector3(0, 0.018, 0))
			Shapes.box(n, Vector3(1.24, 0.016, 0.74), Color("3c5a66"), Vector3(0, 0.018, 0))
			for x: float in [-0.38, 0.0, 0.38]:
				var d := Shapes.box(n, Vector3(0.24, 0.018, 0.24), Color("e2c58d"), Vector3(x, 0.018, 0))
				d.rotation.y = PI / 4
		"photo":
			Shapes.box(n, Vector3(0.7, 0.48, 0.03), main, Vector3(0, 1.55, 0.015))
			Shapes.box(n, Vector3(0.62, 0.4, 0.032), Color("86b3cf"), Vector3(0, 1.55, 0.016))
			for p: Array in [[-0.13, 0.2], [0.14, 0.15]]:
				var m := PrismMesh.new()
				m.size = Vector3(p[1] * 1.7, p[1], 0.006)
				Shapes.add(n, m, Shapes.material(Color("f2f4f5")), Vector3(p[0], 1.35 + p[1] / 2.0 + 0.02, 0.035))
		"clock":
			var rim := Shapes.cylinder(n, 0.19, 0.19, 0.04, main, Vector3(0, 1.6, 0.02))
			var face := Shapes.cylinder(n, 0.16, 0.16, 0.044, Color("f3ecd9"), Vector3(0, 1.6, 0.021))
			rim.rotation.x = PI / 2
			face.rotation.x = PI / 2
			Shapes.box(n, Vector3(0.014, 0.12, 0.006), Color("33291f"), Vector3(0, 1.65, 0.046))
			Shapes.box(n, Vector3(0.09, 0.014, 0.006), Color("33291f"), Vector3(0.04, 1.6, 0.046))


## Puts a built model where the layout says it belongs.
static func put(n: Node3D, kind: String, pos: Vector2, turn: int, layout: ShopLayout) -> void:
	if not Furniture.is_wall(kind):
		n.position = Vector3(pos.x, 0, pos.y)
		n.rotation.y = turn * PI / 2
		return
	n.position = [Vector3(pos.x, 0, 0), Vector3(layout.x0, 0, pos.x), Vector3(layout.x1, 0, pos.x), Vector3(pos.x, 0, ShopLayout.ROOM.y)][turn]
	n.rotation.y = [0.0, PI / 2, -PI / 2, PI][turn]


## Paints the whole model one colour, to show whether it fits.
static func tint(n: Node, color: Color) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.material_override = Shapes.material(color)
		tint(c, color)


static func _table(n: Node3D, top: Vector2, main: Color) -> void:
	Shapes.slab(n, Vector3(top.x, 0.05, top.y), "plank", Color("c08f5e"), Vector3(0, 0.7, 0))
	Shapes.box(n, Vector3(top.x - 0.1, 0.07, top.y - 0.1), DARK, Vector3(0, 0.65, 0))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Shapes.box(n, Vector3(0.05, 0.68, 0.05), DARK, Vector3(sx * (top.x / 2 - 0.055), 0.34, sz * (top.y / 2 - 0.055)))
		for z: float in ([0.0] if top.y < 1.0 else [-0.38, 0.38]):
			Shapes.cylinder(n, 0.14, 0.16, 0.05, main, Vector3(sx * 0.6, 0.43, z))
			Shapes.cylinder(n, 0.12, 0.05, 0.42, DARK, Vector3(sx * 0.6, 0.2, z))
