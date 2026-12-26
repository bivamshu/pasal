class_name WokStation
extends Station
## Chowmein: a very hot wok, and food that must not lie still.

const WOK_AT := Vector3(0, 0.1, -0.02)

var _flames: Array[MeshInstance3D]
var _knob_node: Node3D
var _food := Node3D.new()
var _food_key := ""
var _sheen: MeshInstance3D
var _smoke: CPUParticles3D
var _ladle := Node3D.new()
var _bowl := Node3D.new()
var _bowl_count := -1
var _stirring := false
var _last := Vector2.INF
var _moved := 0.0
var _swing := 0.0


func build() -> void:
	title = "Wok"
	view_size = 0.92
	_flames = _burner()
	# A bowl shape from three widening rings.
	for r: Array in [[0.05, 0.12, 0.035, 0.0], [0.12, 0.17, 0.035, 0.035], [0.17, 0.2, 0.035, 0.07]]:
		Shapes.cylinder(self, r[0], r[1], r[2], Color("3f4448"), WOK_AT + Vector3(0, r[3], 0), true)
	Shapes.ring(self, 0.196, 0.206, Color("6b7277"), WOK_AT + Vector3(0, 0.088, 0))
	for x: float in [-0.215, 0.215]:
		Shapes.box(self, Vector3(0.03, 0.012, 0.07), Color("2b2422"), WOK_AT + Vector3(x, 0.085, 0))
	_sheen = Shapes.cylinder(self, 0.11, 0.11, 0.003, Color("d9a93f"), WOK_AT + Vector3(0, 0.012, 0))
	_food.position = WOK_AT + Vector3(0, 0.03, 0)
	add_child(_food)
	_smoke = Shapes.steam(self, WOK_AT + Vector3(0, 0.12, -0.05), 7, 0.11)
	add_child(_ladle)
	var shaft := Shapes.cylinder(_ladle, 0.007, 0.009, 0.3, Color("a9b0b4"), Vector3(0.09, 0.11, 0.02))
	shaft.rotation.z = -0.9
	Shapes.ball(_ladle, 0.036, Color("a9b0b4"), Vector3(-0.02, 0.02, 0.02), Vector3(1, 0.5, 1))
	# Oil, cut vegetables, noodles and sauce around the stove.
	Shapes.cylinder(self, 0.036, 0.036, 0.13, Color("e2b53c"), Vector3(-0.46, 0.065, -0.12))
	Shapes.cylinder(self, 0.018, 0.012, 0.045, Color("c23b2a"), Vector3(-0.46, 0.15, -0.12))
	Shapes.cylinder(self, 0.055, 0.085, 0.055, Color("bcc3c7"), Vector3(-0.36, 0.028, 0.08), true)
	_bowl.position = Vector3(-0.36, 0.03, 0.08)
	add_child(_bowl)
	var nest := Node3D.new()
	add_child(nest)
	Shapes.cylinder(nest, 0.08, 0.1, 0.03, Color("b98d5c"), Vector3(0.36, 0.015, -0.13))
	Shapes.noodles(nest, Vector3(0.36, 0.035, -0.13), 0.085, Color("ecd28d"), 5, 0)
	Shapes.bake(nest)
	add_child(_rice)
	Shapes.cylinder(_rice, 0.06, 0.085, 0.06, Color("bcc3c7"), Vector3(0.58, 0.03, -0.2), true)
	Shapes.ball(_rice, 0.078, Color("f7f1e0"), Vector3(0.58, 0.045, -0.2), Vector3(1, 0.5, 1))
	Shapes.bake(_rice)
	Shapes.cylinder(self, 0.028, 0.028, 0.1, Color("3a1d12"), Vector3(0.53, 0.05, -0.06))
	Shapes.cylinder(self, 0.014, 0.014, 0.04, Color("c23b2a"), Vector3(0.53, 0.12, -0.06))
	for i in 4:
		Shapes.cylinder(self, 0.08, 0.115, 0.012, Color("e4e7e8"), Vector3(0.38, 0.008 + i * 0.012, 0.14))
	Shapes.cylinder(self, 0.05, 0.06, 0.08, Color("6f8f9c"), Vector3(-0.55, 0.04, 0.17), true)
	_knob_node = _knob(Vector3(0, 0, 0.225))
	spots = {
		"oil": {"pos": Vector3(-0.46, 0.08, -0.12), "label": "Pour in some oil"},
		"vegetables": {"pos": Vector3(-0.36, 0.04, 0.08), "label": "Add a bowl of cut vegetables"},
		"noodles": {"pos": Vector3(0.36, 0.05, -0.13), "label": "Add noodles for one plate"},
		"sauce": {"pos": Vector3(0.53, 0.07, -0.06), "label": "Add sauce"},
		"flame": {"pos": Vector3(0, 0.02, 0.225), "label": "Turn the flame up (wheel turns both ways)"},
		"stir": {"pos": WOK_AT + Vector3(0, 0.05, 0), "label": "Hold and move to keep it tossing"},
		"plate": {"pos": Vector3(0.38, 0.06, 0.14), "label": "Put it on plates"},
		"empty": {"pos": Vector3(-0.55, 0.05, 0.17), "label": "Throw it out and wipe the wok"},
	}


var _rice := Node3D.new()


func press(spot: String) -> void:
	match spot:
		"oil", "vegetables", "noodles", "rice", "sauce":
			act(&"wok_add", {"what": spot})
		"plate":
			act(&"wok_plate")
		"empty":
			act(&"wok_empty")
		"flame":
			act(&"wok_flame", {"level": (sim.wok.flame_level + 1) % 4})
		_:
			_stirring = true
			_last = Vector2.INF
			_toss()


## Keyboard players toss with E or Space.
func beat() -> void:
	_toss()


func release() -> void:
	_stirring = false


func wheel(step: int) -> void:
	var level := clampi(sim.wok.flame_level + step, 0, 3)
	if level != sim.wok.flame_level:
		act(&"wok_flame", {"level": level})


func drag(_cam: Camera3D, mouse: Vector2) -> void:
	if not _stirring:
		return
	if _last != Vector2.INF:
		_moved += mouse.distance_to(_last)
		if _moved > 70.0:
			_toss()
	_last = mouse


func _toss() -> void:
	_moved = 0.0
	_swing = 1.0
	sim.command(0, &"wok_stir")
	if sim.wok.has_food():
		sfx.play("toss", 0.7, randf_range(0.85, 1.15))


func show_state(dt: float) -> void:
	var w := sim.wok
	_show_flames(_flames, w.flame_level, _knob_node)
	_sheen.visible = w.oil and not w.has_food()
	_swing = maxf(_swing - dt * 3.5, 0.0)
	var t := Time.get_ticks_msec() * 0.018
	_ladle.position = WOK_AT + Vector3(cos(t) * 0.05 * _swing, 0.02, sin(t) * 0.05 * _swing)
	_food.position = WOK_AT + Vector3(0, 0.03, 0) + Vector3(sin(t) * 0.02, 0.035 * absf(sin(t * 0.7)), cos(t) * 0.015) * _swing
	_food.rotation.y += _swing * dt * 5.0
	# Pale steam while it cooks, much more when something is catching.
	_smoke.emitting = w.temp > 110.0 and (w.has_food() or w.temp > 200.0)
	_smoke.speed_scale = 2.2 if w.has_food() and w.still > 1.2 and w.temp > 150.0 else 1.0
	var look := 3 if w.burnt > 0.25 else (2 if w.cooked > 0.95 else (1 if w.sauce else 0))
	_rice.visible = sim.menu.has("fried_rice")
	if _rice.visible:
		spots["rice"] = {"pos": Vector3(0.58, 0.08, -0.2), "label": "Add rice for one plate"}
	else:
		spots.erase("rice")
	var key := "%d/%d/%d/%s" % [w.noodles, w.chops.size(), look, w.rice]
	if key != _food_key:
		_food_key = key
		_clear(_food)
		var color: Color = [Color("ecd28d"), Color("dcae5a"), Color("d09339"), Color("6b4526")][look]
		if w.noodles > 0 and w.rice:
			Shapes.rice(_food, Vector3.ZERO, 0.12 + 0.02 * w.noodles)
		elif w.noodles > 0:
			Shapes.noodles(_food, Vector3.ZERO, 0.1 + 0.02 * w.noodles, color, 9, w.chops.size() * 9)
		else:
			for i in w.chops.size() * 14:
				var a := i * 2.4
				var r := 0.1 * sqrt(i / 28.0)
				var bit := Shapes.box(_food, Vector3(0.03, 0.007, 0.012), [Color("cf4a2c"), Color("7d9a45"), Color("d9b0bd")][i % 3].darkened(0.4 if look == 3 else 0.0), Vector3(cos(a) * r, (i % 3) * 0.006, sin(a) * r))
				bit.rotation.y = a * 1.7
		Shapes.bake(_food)
	if _bowl_count != sim.chopped.size():
		_bowl_count = sim.chopped.size()
		_clear(_bowl)
		for i in _bowl_count * 6:
			var a := i * 2.4
			var r := 0.06 * sqrt((i % 12) / 12.0)
			Shapes.box(_bowl, Vector3(0.028, 0.008, 0.012), [Color("cf4a2c"), Color("7d9a45"), Color("d9b0bd")][i % 3], Vector3(cos(a) * r, i / 12 * 0.009, sin(a) * r)).rotation.y = a * 1.7


func _clear(node: Node3D) -> void:
	for n in node.get_children():
		node.remove_child(n)
		n.queue_free()


func steps() -> Array[Dictionary]:
	var w := sim.wok
	var done := w.cooked >= 0.95
	return [
		{"text": "High flame until the wok smokes", "done": w.is_hot() or done},
		{"text": "Oil, then cut vegetables", "done": w.oil and not w.chops.is_empty()},
		{"text": "Noodles or rice, one or two plates at a time" if _rice.visible else "Noodles, one or two plates at a time", "done": w.noodles > 0},
		{"text": "Add sauce, and keep it moving", "done": w.sauce},
		{"text": "Plate it when it turns golden", "done": sim.ready("chowmein") or sim.ready("fried_rice")},
	]


func status() -> String:
	var w := sim.wok
	var heat := "smoking hot" if w.is_hot() else ("warm" if w.temp > 80.0 else "cold")
	var line := "The wok is %s. Flame %s." % [heat, FLAME_WORDS[w.flame_level]]
	if not w.has_food():
		return line + "\nCut vegetables ready: %d." % sim.chopped.size()
	var how := "still raw"
	if w.burnt > 0.25:
		how = "burning at the bottom"
	elif w.cooked >= 1.4:
		how = "overdone, get it out"
	elif w.cooked >= 0.95:
		how = "done, plate it"
	elif w.cooked >= 0.5:
		how = "nearly there"
	return "%s\nFor %d plate%s: %s." % [line, w.noodles, "" if w.noodles == 1 else "s", how]
