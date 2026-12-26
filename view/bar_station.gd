class_name BarStation
extends Station
## Pouring drinks: hold a bottle, watch the line, and shake what needs shaking.

const DRINKS := {"soda": -0.44, "raksi": -0.2, "beer": 0.04, "cocktail": 0.28}
const GLASS := Vector3(0.0, 0.0, 0.14)

var _bottles := {}
var _drink: MeshInstance3D
var _drink_mat := StandardMaterial3D.new()
var _foam: MeshInstance3D
var _stream: MeshInstance3D
var _shaker := Node3D.new()
var _pouring := ""
var _shaking := false
var _last := Vector2.INF
var _moved := 0.0
var _swing := 0.0
var _shown := -1.0


func build() -> void:
	title = "Bar"
	view_size = 0.92
	var n := Node3D.new()
	add_child(n)
	for i in 9:
		Shapes.cylinder(n, 0.03, 0.026, 0.2, [Color("4f6f4a"), Color("8a4a2c"), Color("c9b48d"), Color("3d5a6a")][i % 4], Vector3(-0.62 + i * 0.155, 0.1, -0.27))
		Shapes.cylinder(n, 0.012, 0.01, 0.07, Color("2f2a27"), Vector3(-0.62 + i * 0.155, 0.235, -0.27))
	Shapes.box(n, Vector3(0.3, 0.012, 0.16), Color("2b1a12"), GLASS + Vector3(0, 0.004, 0))
	Shapes.bake(n)
	for kind: String in DRINKS:
		var b := Node3D.new()
		b.position = Vector3(DRINKS[kind], 0, -0.06)
		add_child(b)
		match kind:
			"soda":
				Shapes.cylinder(b, 0.034, 0.034, 0.17, Color("8fc9b0"), Vector3(0, 0.085, 0))
				Shapes.cylinder(b, 0.012, 0.012, 0.05, Color("e2b53c"), Vector3(0, 0.195, 0))
			"raksi":
				Shapes.ball(b, 0.065, Color("b0793a"), Vector3(0, 0.07, 0), Vector3(1, 0.9, 1))
				Shapes.cylinder(b, 0.022, 0.028, 0.07, Color("b0793a"), Vector3(0, 0.15, 0))
				var spout := Shapes.cylinder(b, 0.012, 0.007, 0.13, Color("c98f4a"), Vector3(0.08, 0.12, 0))
				spout.rotation.z = -0.7
			"beer":
				Shapes.cylinder(b, 0.034, 0.034, 0.17, Color("6b3a1a"), Vector3(0, 0.085, 0))
				Shapes.cylinder(b, 0.03, 0.013, 0.07, Color("6b3a1a"), Vector3(0, 0.2, 0))
				Shapes.cylinder(b, 0.0345, 0.0345, 0.06, Color("f0d9a0"), Vector3(0, 0.08, 0))
			"cocktail":
				Shapes.cylinder(b, 0.036, 0.036, 0.15, Color("7a2a1a"), Vector3(0, 0.075, 0))
				Shapes.cylinder(b, 0.016, 0.014, 0.07, Color("2b1a12"), Vector3(0, 0.185, 0))
				Shapes.box(b, Vector3(0.05, 0.06, 0.004), Color("f0d9a0"), Vector3(0, 0.08, 0.037))
		Shapes.bake(b)
		_bottles[kind] = b
	Shapes.cylinder(self, 0.032, 0.042, 0.15, Color("dfe9ea"), GLASS + Vector3(0, 0.085, 0), true)
	Shapes.ring(self, 0.04, 0.0425, Color("c23b2a"), GLASS + Vector3(0, 0.145, 0))
	_drink = Shapes.cylinder(self, 0.034, 0.034, 0.01, Color.WHITE)
	_drink.mesh = _drink.mesh.duplicate()
	_drink.material_override = _drink_mat
	_foam = Shapes.cylinder(self, 0.044, 0.0445, 0.022, Color("fbf6e8"))
	_stream = Shapes.cylinder(self, 0.006, 0.007, 0.13, Color.WHITE, GLASS + Vector3(0, 0.23, 0))
	_stream.material_override = _drink_mat
	_shaker.position = Vector3(0.5, 0, 0.1)
	add_child(_shaker)
	Shapes.cylinder(_shaker, 0.036, 0.045, 0.13, Color("c5ccd0"), Vector3(0, 0.065, 0))
	Shapes.cylinder(_shaker, 0.043, 0.02, 0.06, Color("aeb5b9"), Vector3(0, 0.16, 0))
	Shapes.bake(_shaker)


func press(spot: String) -> void:
	if spot == "shaker":
		_shaking = true
		_last = Vector2.INF
		_shake()
	elif DRINKS.has(spot) and act(&"bar_hold", {"kind": spot}):
		_pouring = spot


## Keyboard players shake with E or Space.
func beat() -> void:
	if spots.has("shaker"):
		_shake()


func release() -> void:
	_shaking = false
	if _pouring != "":
		_pouring = ""
		sim.command(0, &"bar_release")


func drag(_cam: Camera3D, mouse: Vector2) -> void:
	if not _shaking:
		return
	if _last != Vector2.INF:
		_moved += mouse.distance_to(_last)
		if _moved > 60.0:
			_shake()
	_last = mouse


func _shake() -> void:
	_moved = 0.0
	_swing = 1.0
	sim.command(0, &"bar_shake")


func show_state(dt: float) -> void:
	var known := {}
	for kind: String in DRINKS:
		_bottles[kind].visible = sim.menu.has(kind)
		if sim.menu.has(kind):
			known[kind] = {"pos": Vector3(DRINKS[kind], 0.1, -0.06), "label": "Hold to pour %s up to the red line" % Dishes.ALL[kind].name.to_lower()}
	_shaker.visible = sim.menu.has("cocktail")
	if _shaker.visible:
		known.shaker = {"pos": Vector3(0.5, 0.08, 0.1), "label": "Hold and move to shake"}
	spots.assign(known)
	var fill: float = minf(sim.bar.fill, 1.1)
	var pouring: bool = sim.bar.get("pouring", false)
	if not pouring:
		_pouring = ""
	if sim.bar.kind != "":
		_drink_mat.albedo_color = Color(Dishes.ALL[sim.bar.kind].color)
	_drink.visible = fill > 0.02
	if absf(fill - _shown) > 0.005:
		_shown = fill
		var m := _drink.mesh as CylinderMesh
		m.height = maxf(fill * 0.136, 0.002)
		m.bottom_radius = 0.0335
		m.top_radius = 0.0335 + 0.0095 * fill
	_drink.position = GLASS + Vector3(0, 0.01 + fill * 0.068, 0)
	_foam.visible = sim.bar.kind == "beer" and fill > 0.3
	var wide := (0.0345 + 0.0095 * fill) / 0.044
	_foam.scale = Vector3(wide, 1.0, wide)
	_foam.position = GLASS + Vector3(0, 0.018 + fill * 0.136, 0)
	_stream.visible = pouring
	for kind: String in _bottles:
		var home := Vector3(DRINKS[kind], 0, -0.06)
		var up: bool = pouring and sim.bar.kind == kind
		_bottles[kind].position = _bottles[kind].position.lerp(GLASS + Vector3(-0.2, 0.24, 0) if up else home, 1.0 - exp(-14.0 * dt))
		_bottles[kind].rotation.z = lerpf(_bottles[kind].rotation.z, -1.75 if up else 0.0, 1.0 - exp(-14.0 * dt))
	_swing = maxf(_swing - dt * 3.0, 0.0)
	var t := Time.get_ticks_msec() * 0.03
	_shaker.position = Vector3(0.5, 0.05 * _swing + 0.05 * _swing * sin(t), 0.1)
	_shaker.rotation.z = 0.35 * _swing * cos(t)


func steps() -> Array[Dictionary]:
	var list: Array[Dictionary] = [
		{"text": "Hold a bottle to pour", "done": sim.bar.fill > 0.0},
		{"text": "Let go at the red line", "done": false}]
	if sim.menu.has("cocktail"):
		list.push_front({"text": "For a cocktail, shake it well first", "done": sim.bar.shake >= 0.85})
	return list


func status() -> String:
	var on := DRINKS.keys().filter(func(k: String) -> bool: return sim.menu.has(k))
	if on.is_empty():
		return "Learn some drinks first. The furniture shop has the recipes."
	var left: Array = on.map(func(k: String) -> String: return "%s %d" % [Dishes.ALL[k].name, sim.stock.portions(Dishes.ALL[k].needs)])
	var text := "Glasses left: %s." % ", ".join(left)
	if sim.menu.has("cocktail") and sim.bar.shake > 0.0:
		text += "\nShaker: %s." % ("well shaken" if sim.bar.shake >= 0.85 else "keep going")
	return text
