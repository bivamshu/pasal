class_name SteamStation
extends Station
## Steaming momo: load, close the lid, keep the steam up, lift in time, plate with achar.

var _flames: Array[MeshInstance3D]
var _knob_node: Node3D
var _lid := Node3D.new()
var _basket := Node3D.new()
var _basket_key := ""
var _raw_tray := Node3D.new()
var _raw_count := -1
var _next_plate := Node3D.new()
var _plate_key := ""
var _part := Node3D.new()
var _part_count := 0
var _steam: CPUParticles3D


func build() -> void:
	title = "Steamer"
	_flames = _burner()
	Shapes.cylinder(self, 0.15, 0.17, 0.11, Color("aeb5b9"), Vector3(0, 0.13, -0.02))
	_basket.position = Vector3(0, 0.19, -0.02)
	add_child(_basket)
	Shapes.cylinder(self, 0.18, 0.18, 0.07, Color("bcc3c7"), Vector3(0, 0.215, -0.02), true)
	Shapes.cylinder(self, 0.178, 0.178, 0.004, Color("8e969a"), Vector3(0, 0.186, -0.02))
	add_child(_lid)
	Shapes.ball(_lid, 0.186, Color("c5ccd0"), Vector3.ZERO, Vector3(1, 0.34, 1))
	Shapes.ball(_lid, 0.022, Color("2f2a27"), Vector3(0, 0.07, 0))
	_steam = Shapes.steam(self, Vector3(0, 0.3, -0.02), 20, 0.16)
	_raw_tray.position = Vector3(-0.42, 0, 0.0)
	add_child(_raw_tray)
	Shapes.box(_raw_tray, Vector3(0.22, 0.01, 0.34), Color("8f979b"), Vector3(0, 0.005, 0))
	for i in 5:
		Shapes.cylinder(self, 0.08, 0.115, 0.012, Color("e4e7e8"), Vector3(0.36, 0.008 + i * 0.012, -0.12))
	_next_plate.position = Vector3(0.36, 0, 0.13)
	add_child(_next_plate)
	_part.position = Vector3(0.36, 0.062, -0.12)
	add_child(_part)
	Shapes.cylinder(self, 0.035, 0.05, 0.05, Color("cfd6d8"), Vector3(0.53, 0.025, 0.02), true)
	Shapes.cylinder(self, 0.044, 0.044, 0.006, Color("d8562c"), Vector3(0.53, 0.04, 0.02))
	_knob_node = _knob(Vector3(0, 0, 0.225))
	view_size = 0.92
	spots = {
		"raw": {"pos": Vector3(-0.42, 0.03, 0), "label": "Put the raw momo in the steamer"},
		"lid": {"pos": Vector3(0, 0.27, -0.02), "label": "Lift or close the lid"},
		"flame": {"pos": Vector3(0, 0.02, 0.225), "label": "Turn the flame up (wheel turns both ways)"},
		"plate": {"pos": Vector3(0.36, 0.06, -0.1), "label": "Plate the momo, five to a plate"},
		"achar": {"pos": Vector3(0.53, 0.05, 0.04), "label": "Spoon achar onto the plate"},
	}


func press(spot: String) -> void:
	match spot:
		"raw":
			act(&"load_steamer")
		"lid":
			act(&"toggle_lid")
		"plate":
			act(&"plate_momo")
		"achar":
			act(&"add_achar")
		"flame":
			act(&"set_steam_flame", {"level": (sim.steamer.flame_level + 1) % 4})


func wheel(step: int) -> void:
	var level := clampi(sim.steamer.flame_level + step, 0, 3)
	if level != sim.steamer.flame_level:
		act(&"set_steam_flame", {"level": level})


func show_state(_dt: float) -> void:
	var s := sim.steamer
	_show_flames(_flames, s.flame_level, _knob_node)
	var lid_at := Vector3(0, 0.255, -0.02) if s.lid else Vector3(-0.13, 0.36, -0.3)
	_lid.position = _lid.position.lerp(lid_at, 0.25)
	_lid.rotation.x = lerpf(_lid.rotation.x, 0.0 if s.lid else -0.9, 0.25)
	_steam.emitting = s.temp > 80.0
	_steam.position.y = 0.3 if s.lid else 0.25
	var look := 0 if s.doneness < 0.5 else (1 if s.doneness < 0.95 else (2 if s.doneness < 1.6 else 3))
	var key := "%d/%d" % [s.folds.size(), look]
	if key != _basket_key:
		_basket_key = key
		_clear(_basket, 0)
		var color: Color = [Color("f7ecd6"), Color("f0e0c2"), Color("ead6ae"), Color("cdb68a")][look]
		for i in s.folds.size():
			var r := 0.0 if i == 0 else (0.065 if i < 7 else 0.13)
			var a := TAU * i / 6.0 if i < 7 else TAU * (i - 7) / 13.0
			Shapes.momo(_basket, Vector3(cos(a) * r, 0, sin(a) * r), color, 0.86)
	if _raw_count != sim.raw_momo.size():
		_raw_count = sim.raw_momo.size()
		_clear(_raw_tray, 1)
		for i in _raw_count:
			Shapes.momo(_raw_tray, Vector3((i % 4 - 1.5) * 0.052, 0.01, (i / 4 - 2) * 0.062), Color("f7ecd6"), 0.72)
	var waiting := sim.plates.any(func(p: Dictionary) -> bool: return p.kind == "momo" and not p.achar)
	var pkey := "wait" if waiting else "none"
	if pkey != _plate_key:
		_plate_key = pkey
		_clear(_next_plate, 0)
		if waiting:
			Shapes.plate(_next_plate, Vector3.ZERO)

	if _part_count != sim.part_plate.size():
		_part_count = sim.part_plate.size()
		_clear(_part, 0)
		if _part_count > 0:
			Shapes.plate(_part, Vector3.ZERO, _part_count)


func _clear(node: Node3D, keep: int) -> void:
	for n in node.get_children().slice(keep):
		node.remove_child(n)
		n.queue_free()


func steps() -> Array[Dictionary]:
	var s := sim.steamer
	var inside := not s.folds.is_empty()
	return [
		{"text": "Lift the lid and put the momo in", "done": inside},
		{"text": "Close the lid, high flame", "done": s.doneness >= 0.95 or (inside and s.lid and s.flame_level >= 2)},
		{"text": "Let them steam until they turn glossy", "done": s.doneness >= 0.95},
		{"text": "Lift the lid and plate five", "done": sim.plates.size() > 0},
		{"text": "Add achar to every plate", "done": sim.plates.size() > 0 and _plate_key == "none"},
	]


func status() -> String:
	var s := sim.steamer
	if s.folds.is_empty():
		var part := "" if sim.part_plate.is_empty() else "%d on a plate, %d more to fill it.\n" % [sim.part_plate.size(), GameSim.PLATE - sim.part_plate.size()]
		return part + "The steamer is empty. Raw momo ready: %d.\nFlame %s." % [sim.raw_momo.size(), FLAME_WORDS[s.flame_level]]
	var how := "still raw"
	if s.doneness >= 1.6:
		how = "overdone, the skins are tearing"
	elif s.doneness >= 0.95:
		how = "cooked, plate them"
	elif s.doneness >= 0.5:
		how = "nearly there"
	var steam := "plenty of steam" if s.has_steam() else "not enough steam yet"
	return "%d momo inside: %s.\nFlame %s, %s." % [s.folds.size(), how, FLAME_WORDS[s.flame_level], steam]
