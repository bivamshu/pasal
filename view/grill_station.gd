class_name GrillStation
extends Station
## Sekuwa: three skewers to a plate, turned once, off before they burn.

var _nodes: Array[Node3D] = []
var _meat: Array[Array] = []
var _coals: Array[MeshInstance3D] = []
var _smoke: CPUParticles3D


func build() -> void:
	title = "Charcoal grill"
	view_size = 0.92
	var n := Node3D.new()
	add_child(n)
	Shapes.box(n, Vector3(0.74, 0.1, 0.4), Color("3b3f43"), Vector3(0, 0.05, 0))
	Shapes.box(n, Vector3(0.68, 0.02, 0.34), Color("241d1a"), Vector3(0, 0.095, 0))
	for z: float in [-0.185, 0.185]:
		Shapes.box(n, Vector3(0.74, 0.05, 0.02), Color("5a5f63"), Vector3(0, 0.12, z))
	Shapes.box(n, Vector3(0.2, 0.015, 0.3), Color("c5ccd0"), Vector3(-0.52, 0.008, 0))
	for i in 3:
		Shapes.skewer(n, Vector3(-0.58 + i * 0.06, 0.03, 0), Color("c9675a"), 0.85)
	for i in 4:
		Shapes.cylinder(n, 0.08, 0.115, 0.012, Color("e4e7e8"), Vector3(0.52, 0.008 + i * 0.012, 0.0))
	Shapes.bake(n)
	for i in 14:
		var lump := SphereMesh.new()
		lump.radius = 0.03
		lump.height = 0.045
		lump.radial_segments = 7
		lump.rings = 4
		_coals.append(Shapes.add(self, lump, Shapes.material([Color("ff6a2a"), Color("d9421e"), Color("ff8f3a")][i % 3], 1.0, 0.8), Vector3(-0.3 + (i % 7) * 0.1, 0.1, -0.08 + (i / 7) * 0.16)))
	for i in Grill.SLOTS:
		var s := Node3D.new()
		s.position = Vector3(-0.275 + i * 0.11, 0.155, 0)
		add_child(s)
		Shapes.box(s, Vector3(0.007, 0.007, 0.44), Color("d9c08c"), Vector3.ZERO)
		var lumps: Array = []
		for side in 2:
			var mat := StandardMaterial3D.new()
			mat.roughness = 0.85
			for j in 4:
				var m := BoxMesh.new()
				m.size = Vector3(0.05, 0.02, 0.055)
				Shapes.add(s, m, mat, Vector3(0, 0.01 if side == 0 else -0.01, -0.12 + j * 0.068))
			lumps.append(mat)
		_nodes.append(s)
		_meat.append(lumps)
		spots["s%d" % i] = {"pos": s.position, "label": "Turn this one"}
	_smoke = Shapes.steam(self, Vector3(0, 0.22, 0), 12, 0.13)
	spots.meat = {"pos": Vector3(-0.52, 0.04, 0), "label": "Put three skewers on the fire"}
	spots.plate = {"pos": Vector3(0.52, 0.06, 0), "label": "Plate the three that are furthest along"}


func press(spot: String) -> void:
	match spot:
		"meat":
			act(&"grill_put")
		"plate":
			act(&"grill_plate")
		"":
			pass
		_:
			act(&"grill_turn", {"i": int(spot.substr(1))})


static func _color(v: float) -> Color:
	if v < 0.85:
		return Color("c9675a").lerp(Color("9a5a30"), v / 0.85)
	return Color("9a5a30").lerp(Color("1f1512"), clampf((v - 1.15) / 0.5, 0.0, 1.0))


func show_state(dt: float) -> void:
	var g := sim.grill
	var burning := false
	for i in _nodes.size():
		_nodes[i].visible = i < g.skewers.size()
		if i >= g.skewers.size():
			continue
		var s: Dictionary = g.skewers[i]
		# Side a is on the underside until the skewer is turned.
		_meat[i][1].albedo_color = _color(s.a)
		_meat[i][0].albedo_color = _color(s.b)
		_nodes[i].rotation.z = lerpf(_nodes[i].rotation.z, 0.0 if s.down == "a" else PI, 1.0 - exp(-14.0 * dt))
		burning = burning or maxf(s.a, s.b) > 1.35
	_smoke.emitting = not g.skewers.is_empty()
	_smoke.speed_scale = 2.0 if burning else 0.9
	var t := Time.get_ticks_msec() * 0.002
	for i in _coals.size():
		_coals[i].scale = Vector3.ONE * (1.0 + 0.12 * sin(t + i * 1.9))


func steps() -> Array[Dictionary]:
	var g := sim.grill
	var any := not g.skewers.is_empty()
	return [
		{"text": "Put three skewers on the fire", "done": any},
		{"text": "Turn each one when its underside is brown", "done": any and g.skewers.all(func(s: Dictionary) -> bool: return s.b > 0.0 and s.a > 0.6)},
		{"text": "Plate them when both sides are done", "done": sim.ready("sekuwa")},
	]


func status() -> String:
	var g := sim.grill
	if g.skewers.is_empty():
		return "Meat for %d plates." % mini(floori(sim.stock.amount("meat") / 120.0), floori(sim.stock.amount("charcoal") / 150.0))
	var under: Array[String] = []
	for s: Dictionary in g.skewers:
		var v: float = s[s.down]
		under.append("raw" if v < 0.5 else ("browning" if v < 0.85 else ("done" if v < 1.35 else "burning")))
	var done := 0
	for i in g.skewers.size():
		done += int(g.is_done(i))
	return "Underneath: %s.\nDone on both sides: %d." % [", ".join(under), done]
