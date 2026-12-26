class_name CoffeeStation
extends Station
## Coffee and latte: hold the lever, hold the steam, and let go in the green.

var _shot_dial: Node3D
var _milk_dial: Node3D
var _coffee: MeshInstance3D
var _stream: MeshInstance3D
var _stream_mat := StandardMaterial3D.new()
var _milk: MeshInstance3D
var _steam: CPUParticles3D
var _holding := ""


func build() -> void:
	title = "Coffee machine"
	view_size = 0.92
	var n := Node3D.new()
	add_child(n)
	Shapes.box(n, Vector3(0.62, 0.3, 0.24), Color("a8402f"), Vector3(0, 0.19, -0.18))
	Shapes.box(n, Vector3(0.66, 0.04, 0.28), Color("c5ccd0"), Vector3(0, 0.36, -0.18))
	Shapes.box(n, Vector3(0.62, 0.035, 0.36), Color("8d9599"), Vector3(0, 0.02, -0.08))
	Shapes.cylinder(n, 0.045, 0.05, 0.06, Color("c5ccd0"), Vector3(-0.1, 0.21, -0.03))
	Shapes.box(n, Vector3(0.026, 0.022, 0.16), Color("2f2a27"), Vector3(-0.1, 0.19, 0.08))
	Shapes.cylinder(n, 0.007, 0.007, 0.16, Color("c5ccd0"), Vector3(0.2, 0.17, -0.01))
	for i in 4:
		Shapes.cylinder(n, 0.035, 0.045, 0.05, Color("f7f4ee"), Vector3(-0.21 + i * 0.14, 0.405, -0.18), true)
	# Beans, cups to serve in, a cloth.
	Shapes.cylinder(n, 0.06, 0.06, 0.13, Color("6b4a35"), Vector3(-0.5, 0.065, -0.14), true)
	Shapes.cylinder(n, 0.057, 0.057, 0.01, Color("2a1610"), Vector3(-0.5, 0.11, -0.14))
	for x: float in [0.36, 0.52]:
		Shapes.cylinder(n, 0.055, 0.068, 0.008, Color("f7f4ee"), Vector3(x, 0.004, 0.14))
		Shapes.cylinder(n, 0.027, 0.042, 0.055, Color("f7f4ee"), Vector3(x, 0.036, 0.14), true)
	Shapes.cylinder(n, 0.034, 0.039, 0.006, Color("3a1e12"), Vector3(0.36, 0.056, 0.14))
	Shapes.cylinder(n, 0.034, 0.039, 0.006, Color("d9b48c"), Vector3(0.52, 0.056, 0.14))
	Shapes.box(n, Vector3(0.12, 0.02, 0.09), Color("d9b64c"), Vector3(-0.48, 0.012, 0.16))
	Shapes.bake(n)
	Shapes.cylinder(self, 0.03, 0.04, 0.06, Color("f7f4ee"), Vector3(-0.1, 0.07, -0.03), true)
	_coffee = Shapes.cylinder(self, 0.034, 0.034, 0.004, Color("3a1e12"))
	_stream = Shapes.cylinder(self, 0.005, 0.005, 0.1, Color.WHITE, Vector3(-0.1, 0.13, -0.03))
	_stream.material_override = _stream_mat
	Shapes.cylinder(self, 0.05, 0.042, 0.1, Color("c5ccd0"), Vector3(0.2, 0.09, 0.0), true)
	_milk = Shapes.cylinder(self, 0.043, 0.043, 0.004, Color("fbf8f0"))
	_steam = Shapes.steam(self, Vector3(0.2, 0.17, 0.0), 8, 0.08)
	_shot_dial = _dial(Vector3(-0.1, 0.33, 0.0))
	_milk_dial = _dial(Vector3(0.2, 0.33, 0.0))
	spots = {
		"shot": {"pos": Vector3(-0.1, 0.15, 0.06), "label": "Hold to run the coffee, let go in the green"},
		"milk": {"pos": Vector3(0.2, 0.12, 0.02), "label": "Hold to steam the milk, let go in the green"},
		"coffee": {"pos": Vector3(0.36, 0.04, 0.14), "label": "Serve it as black coffee"},
		"latte": {"pos": Vector3(0.52, 0.04, 0.14), "label": "Pour in the milk and serve a latte"},
		"empty": {"pos": Vector3(-0.48, 0.03, 0.16), "label": "Pour it away and wipe down"},
	}


func _dial(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.x = -0.95  # towards whoever is standing here
	add_child(n)
	var face := Shapes.cylinder(n, 0.05, 0.05, 0.01, Color("f7f4ee"), Vector3.ZERO)
	face.rotation.x = PI / 2
	for i in 5:
		var a := _angle(0.92 + i * 0.04)
		Shapes.box(n, Vector3(0.012, 0.018, 0.004), Color("4d9d3a"), Vector3(sin(a), cos(a), 0) * 0.038 + Vector3(0, 0, 0.007)).rotation.z = -a
	Shapes.bake(n)
	var needle := Node3D.new()
	needle.position.z = 0.011
	n.add_child(needle)
	Shapes.box(needle, Vector3(0.006, 0.042, 0.003), Color("c23b2a"), Vector3(0, 0.018, 0))
	return needle


static func _angle(v: float) -> float:
	return lerpf(-2.3, 2.3, clampf(v / 1.6, 0.0, 1.0))


func press(spot: String) -> void:
	match spot:
		"shot", "milk":
			if act(&"coffee_hold", {"what": spot}):
				_holding = spot
		"coffee", "latte":
			act(&"coffee_serve", {"kind": spot})
		"empty":
			act(&"coffee_empty")


func release() -> void:
	if _holding != "":
		_holding = ""
		sim.command(0, &"coffee_release")


func show_state(_dt: float) -> void:
	var c := sim.coffee
	_shot_dial.rotation.z = -_angle(c.shot)
	_milk_dial.rotation.z = -_angle(c.milk)
	_coffee.visible = c.shot > 0.02
	_coffee.position = Vector3(-0.1, 0.045 + 0.045 * minf(c.shot / 1.3, 1.0), -0.03)
	_stream.visible = c.holding == "shot"
	_stream_mat.albedo_color = Color("5a2a12").lerp(Color("d99a3c"), clampf(c.shot, 0.0, 1.0)).lerp(Color("f0e2c0"), clampf((c.shot - 1.05) * 3.0, 0.0, 1.0))
	_milk.visible = c.milk > 0.0
	_milk.position = Vector3(0.2, 0.09 + 0.03 * c.milk, 0.0)
	_steam.emitting = c.holding == "milk" or c.milk > 0.9


func steps() -> Array[Dictionary]:
	var c := sim.coffee
	var list: Array[Dictionary] = [{"text": "Hold the lever until the needle is in the green", "done": c.shot > 0.85}]
	if sim.menu.has("latte"):
		list.append({"text": "For a latte, steam the milk the same way", "done": c.milk > 0.85})
	list.append({"text": "Choose the cup to serve it in", "done": false})
	return list


func status() -> String:
	var c := sim.coffee
	if c.shot <= 0.0:
		return "Beans for %d cups.\nCups on the counter: %d." % [floori(sim.stock.amount("beans") / 16.0), sim.cups.size()]
	var shot := "The shot is thin." if c.shot < 0.85 else ("The shot is right." if c.shot <= 1.15 else "The shot is bitter.")
	var milk := "" if c.milk <= 0.0 else ("The milk is barely warm." if c.milk < 0.85 else ("The milk is silky." if c.milk <= 1.15 else "The milk has boiled."))
	return shot + "\n" + milk
