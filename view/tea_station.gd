class_name TeaStation
extends Station
## Tea: water, milk, leaves, sugar, catch the boil, simmer, pour.

const POT_Y := 0.075
const POT_H := 0.15

var _flames: Array[MeshInstance3D]
var _knob_node: Node3D
var _liquid: MeshInstance3D
var _liquid_mat := StandardMaterial3D.new()
var _foam: MeshInstance3D
var _cup: Node3D
var _cup_tea: MeshInstance3D
var _stream: MeshInstance3D
var _steam: CPUParticles3D
var _pot := Node3D.new()
var _holding := ""


func build() -> void:
	title = "Tea stove"
	_flames = _burner()
	add_child(_pot)
	_pot.position = Vector3(0, POT_Y, -0.02)
	Shapes.cylinder(_pot, 0.118, 0.13, POT_H, Color("aeb5b9"), Vector3(0, POT_H / 2, 0), true)
	Shapes.cylinder(_pot, 0.117, 0.117, 0.006, Color("8d9599"), Vector3(0, 0.005, 0))
	Shapes.ring(_pot, 0.126, 0.138, Color("c5ccd0"), Vector3(0, POT_H, 0))
	var handle := Shapes.cylinder(_pot, 0.012, 0.014, 0.2, Color("2f2a27"), Vector3(-0.16, POT_H - 0.02, -0.14))
	handle.rotation = Vector3(PI / 2, deg_to_rad(48), 0)
	_liquid = Shapes.cylinder(_pot, 0.122, 0.122, 0.004, Color.WHITE)
	_liquid_mat.roughness = 0.25
	_liquid.material_override = _liquid_mat
	_foam = Shapes.ball(_pot, 0.12, Color("f4e6cf"), Vector3.ZERO, Vector3(1, 0.2, 1))
	_steam = Shapes.steam(_pot, Vector3(0, 0.2, 0), 16, 0.12)

	# Ingredients stand around the pot.
	Shapes.cylinder(self, 0.05, 0.042, 0.16, Color("5b93ad"), Vector3(-0.46, 0.08, -0.08))
	Shapes.cylinder(self, 0.022, 0.022, 0.03, Color("dfe9ea"), Vector3(-0.46, 0.175, -0.08))
	Shapes.box(self, Vector3(0.09, 0.13, 0.055), Color("f5f3ec"), Vector3(-0.3, 0.065, -0.17))
	Shapes.box(self, Vector3(0.092, 0.04, 0.057), Color("3d7dbb"), Vector3(-0.3, 0.06, -0.17))
	Shapes.cylinder(self, 0.045, 0.045, 0.09, Color("7b3b26"), Vector3(0.3, 0.045, -0.17), true)
	Shapes.cylinder(self, 0.042, 0.042, 0.01, Color("2a1a12"), Vector3(0.3, 0.075, -0.17))
	Shapes.cylinder(self, 0.045, 0.045, 0.09, Color("cfe0e4"), Vector3(0.46, 0.045, -0.08), true)
	Shapes.cylinder(self, 0.042, 0.042, 0.01, Color("fbfaf5"), Vector3(0.46, 0.075, -0.08))
	Shapes.box(self, Vector3(0.1, 0.03, 0.07), Color("d9b64c"), Vector3(-0.42, 0.015, 0.16))
	Shapes.box(self, Vector3(0.1, 0.012, 0.07), Color("54803f"), Vector3(-0.42, 0.036, 0.16))
	_knob_node = _knob(Vector3(0, 0, 0.225))

	_cup = Node3D.new()
	_cup.position = Vector3(0.34, 0, 0.13)
	_cup.scale = Vector3.ONE * 1.35
	add_child(_cup)
	Shapes.cylinder(_cup, 0.05, 0.055, 0.006, Color("f0f2f2"), Vector3(0, 0.003, 0))
	Shapes.cylinder(_cup, 0.026, 0.036, 0.08, Color("dfe9ea"), Vector3(0, 0.046, 0), true)
	Shapes.ring(_cup, 0.0335, 0.036, Color("c23b2a"), Vector3(0, 0.074, 0))
	_cup_tea = Shapes.cylinder(_cup, 0.031, 0.031, 0.003, Color("b9804f"))
	_stream = Shapes.cylinder(self, 0.007, 0.009, 0.2, Color("b9804f"), Vector3(0.34, 0.17, 0.13))

	spots = {
		"water": {"pos": Vector3(-0.46, 0.1, -0.08), "label": "Hold to pour water"},
		"milk": {"pos": Vector3(-0.3, 0.08, -0.17), "label": "Hold to pour milk"},
		"leaves": {"pos": Vector3(0.3, 0.06, -0.17), "label": "Add a spoon of tea leaves"},
		"sugar": {"pos": Vector3(0.46, 0.06, -0.08), "label": "Add a spoon of sugar"},
		"flame": {"pos": Vector3(0, 0.02, 0.225), "label": "Turn the flame up (wheel turns both ways)"},
		"cup": {"pos": Vector3(0.34, 0.05, 0.13), "label": "Hold to pour a cup, let go at the red line"},
		"empty": {"pos": Vector3(-0.42, 0.03, 0.16), "label": "Pour away and wash the pot"},
	}


func press(spot: String) -> void:
	match spot:
		"water", "milk":
			if act(&"hold", {"what": spot}):
				_holding = spot
		"cup":
			if act(&"hold", {"what": "pour"}):
				_holding = "pour"
		"leaves":
			act(&"add_leaves")
		"sugar":
			act(&"add_sugar")
		"empty":
			act(&"empty_pot")
		"flame":
			act(&"set_tea_flame", {"level": (sim.pot.flame_level + 1) % 4})


func release() -> void:
	if _holding != "":
		_holding = ""
		sim.command(0, &"release")


func wheel(step: int) -> void:
	var level := clampi(sim.pot.flame_level + step, 0, 3)
	if level != sim.pot.flame_level:
		act(&"set_tea_flame", {"level": level})


func show_state(_dt: float) -> void:
	var p := sim.pot
	_show_flames(_flames, p.flame_level, _knob_node)
	var v := p.volume()
	var level := 0.012 + v * 0.105
	var foam := clampf(p.foam, 0.0, 1.0)
	_liquid.visible = v > 0.01
	_liquid.position.y = level
	_foam.visible = foam > 0.03 and v > 0.01
	_foam.position.y = level + foam * (POT_H + 0.02 - level)
	_foam.scale = Vector3(0.55 + 0.45 * foam, 0.12 + 0.2 * foam, 0.55 + 0.45 * foam)
	var white := clampf(p.milk / maxf(v, 0.01) * 1.8, 0.0, 1.0)
	var tint := Color("9fc4d2").lerp(Color("f7f2e6"), white)
	var brewed := Color("6d3517").lerp(Color("b97b48"), white)
	_liquid_mat.albedo_color = tint.lerp(brewed, clampf(p.strength, 0.0, 1.0)).darkened(clampf((p.strength - 1.3) * 0.5, 0.0, 0.4))
	var wobble := 0.004 if p.is_boiling() and p.flame_level > 0 else 0.0
	_pot.position.x = sin(Time.get_ticks_msec() * 0.05) * wobble * foam
	_steam.emitting = p.temp > 75.0 and v > 0.01
	_cup_tea.visible = sim.cup_fill > 0.02
	var fill := minf(sim.cup_fill, 1.08)
	_cup_tea.position.y = 0.01 + 0.066 * fill
	_cup_tea.scale = Vector3(lerpf(0.84, 1.08, fill), 1, lerpf(0.84, 1.08, fill))
	_stream.visible = _holding == "pour" and p.volume() > 0.0
	if _holding != "" and not sim._holding.has(0):
		_holding = ""


func steps() -> Array[Dictionary]:
	var p := sim.pot
	var brewed := p.is_ready()
	return [
		{"text": "Water to half, then milk to the top", "done": brewed or (p.volume() > 0.85 and p.milk > 0.3)},
		{"text": "3 spoons of leaves, 6 of sugar", "done": brewed or (p.leaves >= 2.5 and p.sugar >= 4.5)},
		{"text": "High flame until the milk rises", "done": brewed or p.temp > 96.0},
		{"text": "Turn it down before it spills over", "done": brewed},
		{"text": "Simmer until the colour is right", "done": p.strength >= 0.95 and p.volume() > 0.02},
		{"text": "Pour cups up to the red line", "done": sim.cups.size() > 0},
	]


func status() -> String:
	var p := sim.pot
	if p.volume() <= 0.02:
		return "The pot is empty."
	var brew := "The tea has not brewed yet."
	if p.strength >= 1.35:
		brew = "The tea is getting bitter."
	elif p.strength >= 0.9:
		brew = "The tea is just right. A low flame keeps it hot in the pot; cups go cold."
	elif p.strength >= 0.35:
		brew = "The colour is coming."
	if p.is_black() and sim.menu.has("black"):
		brew += " No milk in it, so this pours as black tea."
	var amount := "Pot %d%% full, %d%% milk. Leaves %d, sugar %d." % [
		roundi(p.volume() * 100), roundi(p.milk / p.volume() * 100), roundi(p.leaves), roundi(p.sugar)]
	return "%s\nFlame %s. %s" % [amount, FLAME_WORDS[p.flame_level], brew]
