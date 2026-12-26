class_name ChopStation
extends Station
## Cutting vegetables: the knife walks along the board, and you come down on every mark.

const CUTS := 8
const GAP := 0.04
const BEAT := 0.42  ## seconds from mark to mark
const FIRST := -0.16

var _knife := Node3D.new()
var _marks: Array[MeshInstance3D] = []
var _slices: Array[Node3D] = []
var _whole := Node3D.new()
var _bowl := Node3D.new()
var _bowl_count := -1
var _time := -1.0  ## since the first cut, or -1 while waiting
var _hits: Array[float] = []  ## how far off each mark was struck, in beats
var _down := 0.0
var _rest := 0.0


func build() -> void:
	title = "Chopping board"
	view_size = 0.62
	Shapes.box(self, Vector3(0.56, 0.03, 0.3), Color("c39a66"), Vector3(-0.03, 0.015, 0.0))
	add_child(_whole)
	for i in CUTS + 1:
		var s := Node3D.new()
		s.position = Vector3(FIRST + (i - 0.5) * GAP, 0.055, 0)
		_whole.add_child(s)
		var size := 1.0 - absf(i - CUTS / 2.0) * 0.09
		var skin := Shapes.cylinder(s, 0.034 * size, 0.034 * size, GAP * 0.96, Color("cf4a2c") if i % 2 == 0 else Color("d9593a"))
		skin.rotation.z = PI / 2
		_slices.append(s)
	for i in CUTS:
		_marks.append(Shapes.box(self, Vector3(0.006, 0.004, 0.05), Color("33291f"), Vector3(FIRST + i * GAP, 0.032, 0.1)))
	add_child(_knife)
	Shapes.box(_knife, Vector3(0.006, 0.055, 0.2), Color("cfd6da"), Vector3(0, 0.03, 0.0))
	Shapes.box(_knife, Vector3(0.018, 0.028, 0.1), Color("4a3326"), Vector3(0, 0.045, 0.15))
	Shapes.cylinder(self, 0.05, 0.085, 0.06, Color("bcc3c7"), Vector3(0.36, 0.03, 0.02), true)
	_bowl.position = Vector3(0.36, 0.03, 0.02)
	add_child(_bowl)
	for i in 3:
		Shapes.ball(self, 0.035, [Color("b04a5a"), Color("cf4a2c"), Color("7d9a45")][i], Vector3(-0.38, 0.03, -0.09 + i * 0.075))
	spots = {}


func press(_spot: String) -> void:
	if _rest > 0.0:
		return
	if _time < 0.0:
		var can := sim.can_chop()
		if not can.ok:
			last_problem = can.why
			sfx.play("no", 0.5)
			return
		_time = 0.0
		_hits.clear()
		_strike(0.0)
		return
	var next := _hits.size()
	if next < CUTS:
		_strike(absf(_time / BEAT - next))


func beat() -> void:
	press("")


func _strike(off: float) -> void:
	_hits.append(minf(off, 1.0))
	_down = 0.12
	sfx.play("chop", 0.9, 1.0 if off < 0.16 else 0.75)


func leave() -> void:
	_time = -1.0
	_hits.clear()


## Runs in real time. The score is how close to the marks the knife came down.
func show_state(dt: float) -> void:
	_down = maxf(_down - dt, 0.0)
	if _rest > 0.0:
		_rest -= dt
		if _rest <= 0.0:
			_hits.clear()
	if _time >= 0.0:
		_time += dt
		# A mark the knife has passed is a cut that was missed.
		while _hits.size() < CUTS and _time / BEAT > _hits.size() + 0.55:
			_hits.append(1.0)
		if _hits.size() >= CUTS:
			var total := 0.0
			for h in _hits:
				total += clampf(1.12 - h * 2.0, 0.0, 1.0)
			act(&"chop", {"score": total / CUTS})
			_time = -1.0
			_rest = 0.45
	var along := maxf(_time, 0.0) / BEAT
	_knife.position = Vector3(FIRST + along * GAP, 0.095 - 0.06 * sin(clampf(_down / 0.12, 0, 1) * PI * 0.5), 0.0)
	for i in _slices.size():
		var cut := i < _hits.size()
		_slices[i].rotation.x = lerpf(_slices[i].rotation.x, 0.0, 0.3)
		_slices[i].rotation.z = lerpf(_slices[i].rotation.z, 0.5 if cut else 0.0, 0.3)
		_slices[i].scale = Vector3(0.72, 1, 1) if cut else Vector3.ONE
	_whole.visible = _rest <= 0.0
	for i in _marks.size():
		_marks[i].scale = Vector3(2.6, 1, 1.3) if i == _hits.size() else Vector3.ONE
		_marks[i].visible = i >= _hits.size()
	if _bowl_count != sim.chopped.size():
		_bowl_count = sim.chopped.size()
		for n in _bowl.get_children():
			n.queue_free()
		for i in _bowl_count * 6:
			var a := i * 2.4
			var r := 0.06 * sqrt((i % 12) / 12.0)
			var bit := Shapes.box(_bowl, Vector3(0.028, 0.008, 0.012), [Color("cf4a2c"), Color("7d9a45"), Color("d9b0bd")][i % 3], Vector3(cos(a) * r, i / 12 * 0.009, sin(a) * r))
			bit.rotation.y = a * 1.7


func steps() -> Array[Dictionary]:
	return [
		{"text": "Click, or press E, to start cutting", "done": _time >= 0.0},
		{"text": "Come down on every mark, in rhythm", "done": _hits.size() >= CUTS},
		{"text": "One bowl of cuts for each plate", "done": sim.chopped.size() > 0},
		{"text": "Then heat the wok", "done": false},
	]


func status() -> String:
	return "%d portions cut and ready.\nEven pieces cook evenly." % sim.chopped.size()
