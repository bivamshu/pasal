class_name FoldStation
extends Station
## Folding momo: hold the mouse and trace around the edge, pinching one pleat after another.

const RIM := 0.13
const PLEATS := 12
const BOARD_Y := 0.03

var _petals: Array[MeshInstance3D] = []
var _targets: Array[MeshInstance3D] = []
var _wrapper := Node3D.new()
var _filling: MeshInstance3D
var _finger: MeshInstance3D
var _tray := Node3D.new()
var _tray_count := -1
var _next := 0
var _last := Vector3.INF  ## where the hand was, while tracing
var _errors := 0.0
var _samples := 0
var _started := 0.0
var _slips := 0
var _tracing := false
var _closing := 0.0


func build() -> void:
	title = "Momo board"
	view_size = 0.62
	Shapes.box(self, Vector3(0.62, 0.03, 0.42), Color("b98d5c"), Vector3(0.0, 0.015, 0.0))
	_wrapper.position = Vector3(-0.08, BOARD_Y, 0.0)
	add_child(_wrapper)
	Shapes.cylinder(_wrapper, 0.1, 0.1, 0.006, Color("f7ecd6"), Vector3(0, 0.003, 0))
	_filling = Shapes.ball(_wrapper, 0.05, Color("b9785a"), Vector3(0, 0.014, 0), Vector3(1, 0.55, 1))
	for i in PLEATS:
		_petals.append(Shapes.ball(_wrapper, 0.036, Color("f7ecd6")))
		_targets.append(Shapes.cylinder(_wrapper, 0.009, 0.009, 0.004, Color("c23b2a"), _rim(i) + Vector3(0, 0.012, 0)))
	_finger = Shapes.ring(_wrapper, 0.012, 0.018, Color("c23b2a"), Vector3.ZERO)
	_finger.visible = false
	_tray.position = Vector3(0.23, BOARD_Y, 0.0)
	add_child(_tray)
	Shapes.box(_tray, Vector3(0.2, 0.008, 0.36), Color("8f979b"), Vector3(0, 0.004, 0))
	spots = {}
	_reset()


func _rim(i: int) -> Vector3:
	var a := TAU * i / PLEATS + PI / 2
	return Vector3(cos(a), 0, sin(a)) * RIM


func _reset() -> void:
	_next = 0
	_errors = 0.0
	_samples = 0
	_slips = 0
	_tracing = false


func press(_spot: String) -> void:
	if _closing > 0.0:
		return
	if sim.raw_momo.size() >= GameSim.RAW_MAX:
		last_problem = "the tray is full, steam these first"
		sfx.play("no", 0.5)
		return
	_tracing = true
	_last = Vector3.INF
	if _next == 0:
		_started = Time.get_ticks_msec() / 1000.0


func release() -> void:
	if _tracing and _next > 0:
		_slips += 1
	_tracing = false


func leave() -> void:
	release()
	_finger.visible = false


func drag(cam: Camera3D, mouse: Vector2) -> void:
	var origin := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	var plane_y := _wrapper.global_position.y + 0.012
	var at := origin + dir * ((plane_y - origin.y) / dir.y)
	var p := _wrapper.to_local(at)
	p.y = 0.014
	_finger.position = p
	_finger.visible = true
	if not _tracing or _closing > 0.0:
		return
	# Walk along the stroke in small steps, so a fast hand or a slow frame never skips a pleat.
	var from := _last if _last != Vector3.INF else p
	_last = p
	var steps := maxi(1, ceili(from.distance_to(p) / 0.015))
	for i in range(1, steps + 1):
		var q := from.lerp(p, float(i) / steps)
		if _next > 0 and _next < PLEATS and i == steps:
			_errors += absf(Vector2(p.x, p.z).length() - RIM)
			_samples += 1
		while _next < PLEATS and q.distance_to(_rim(_next) + Vector3(0, 0.014, 0)) < 0.04:
			_next += 1
			sfx.play("fold", 0.6, 0.9 + _next * 0.03)
	if _next == PLEATS:
		_finish()


func _finish() -> void:
	var error := _errors / maxf(_samples, 1.0)
	var took := Time.get_ticks_msec() / 1000.0 - _started
	var score := 1.0 - clampf((error - 0.008) * 16.0, 0.0, 0.5) - _slips * 0.08 - clampf((took - 5.0) * 0.03, 0.0, 0.2)
	act(&"fold", {"score": clampf(score, 0.2, 1.0)})
	_tracing = false
	_closing = 0.35


func show_state(dt: float) -> void:
	if _closing > 0.0:
		_closing -= dt
		var k := clampf(_closing / 0.35, 0.0, 1.0)
		_wrapper.scale = Vector3.ONE * lerpf(0.25, 1.0, k)
		_wrapper.position = Vector3(lerpf(0.23, -0.08, k), BOARD_Y + sin(k * PI) * 0.08, 0)
		if _closing <= 0.0:
			_wrapper.scale = Vector3.ONE
			_wrapper.position = Vector3(-0.08, BOARD_Y, 0.0)
			_reset()
	for i in PLEATS:
		var folded := i < _next
		var rest := _rim(i) * 0.82 + Vector3(0, 0.004, 0)
		var pinched := _rim(i) * 0.36 + Vector3(0, 0.05, 0)
		_petals[i].position = _petals[i].position.lerp(pinched if folded else rest, 0.35)
		_petals[i].scale = _petals[i].scale.lerp(Vector3(0.8, 0.8, 0.8) if folded else Vector3(1, 0.13, 1), 0.35)
		_targets[i].visible = not folded and _closing <= 0.0
		var big := 1.7 + 0.35 * sin(Time.get_ticks_msec() * 0.008) if i == _next else 0.8
		_targets[i].scale = Vector3(big, 1, big)
	if _tray_count != sim.raw_momo.size():
		_tray_count = sim.raw_momo.size()
		for n in _tray.get_children().slice(1):
			n.queue_free()
		for i in _tray_count:
			Shapes.momo(_tray, Vector3((i % 3 - 1) * 0.062, 0.008, (i / 3 - 3) * 0.05), Color("f7ecd6"), 0.78)


func steps() -> Array[Dictionary]:
	return [
		{"text": "Press on the big red dot and hold", "done": _tracing or _next > 0},
		{"text": "Trace around the edge, dot by dot", "done": _next > PLEATS / 2},
		{"text": "Five momo make one plate", "done": sim.raw_momo.size() >= GameSim.PLATE},
		{"text": "Then take them to the steamer", "done": false},
	]


func status() -> String:
	var text := "%d folded, enough for %d plates." % [sim.raw_momo.size(), sim.raw_momo.size() / GameSim.PLATE]
	match sim.fold_yield():
		1:
			text += "\nPractice: %d more good folds and your hands speed up." % (10 - sim.folds_done)
		2:
			text += "\nYour hands are quicker: each fold makes 2."
		5:
			text += "\nMaster folder: each fold makes a full plate."
	return text
