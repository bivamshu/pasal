class_name Actor
extends Node3D
## A simple jointed person used for the player and customers.

const CLOTHES: Array[Color] = [Color("b5533c"), Color("3f7f86"), Color("d29b3a"), Color("6d7f4a"), Color("8a5a83"), Color("4d6796")]

var carry := Node3D.new()
var _body := Node3D.new()
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _stride := 0.0
var _carry_key := ""
var _slump := 0.0
var _rise := 0.0
var _time := randf() * 4.0
var _smoke: Node3D
var _puffs: CPUParticles3D
var _cue: Node3D


func dress(color: Color, group := "", who := "") -> void:
	add_child(_body)
	var skin := Color("c98f65")
	var hair := Color("9a9a98") if group == "elder" else Color("2b2422")
	Shapes.cylinder(_body, 0.17, 0.12, 0.52, color, Vector3(0, 0.76, 0))
	Shapes.ball(_body, 0.17, skin, Vector3(0, 1.2, 0))
	Shapes.ball(_body, 0.178, hair, Vector3(0, 1.235, -0.03), Vector3(1, 0.92, 0.95))
	for x: float in [-0.06, 0.06]:
		Shapes.ball(_body, 0.018, Color("2b2422"), Vector3(x, 1.2, 0.158))
	if group == "elder":
		var topi := Shapes.cylinder(_body, 0.15, 0.12, 0.13, Color("a8402f"), Vector3(0, 1.4, -0.02))
		topi.rotation.x = -0.12
	elif group == "student":
		Shapes.box(_body, Vector3(0.24, 0.3, 0.12), Color("44505c"), Vector3(0, 0.82, -0.2))
	elif group == "player":
		Shapes.box(_body, Vector3(0.24, 0.42, 0.02), Color("efe6d2"), Vector3(0, 0.7, 0.155))
	elif group == "office":
		Shapes.box(_body, Vector3(0.035, 0.2, 0.01), Color("7b2f27"), Vector3(0, 0.9, 0.137))
	elif group == "worker":
		Shapes.ring(_body, 0.09, 0.14, Color("d9b64c"), Vector3(0, 1.02, 0))
	elif group == "tourist":
		Shapes.cylinder(_body, 0.27, 0.25, 0.025, Color("d9c08c"), Vector3(0, 1.3, -0.01))
		Shapes.cylinder(_body, 0.16, 0.13, 0.12, Color("d9c08c"), Vector3(0, 1.36, -0.01))
		Shapes.box(_body, Vector3(0.28, 0.46, 0.17), Color("c9572e"), Vector3(0, 0.88, -0.22))
		Shapes.box(_body, Vector3(0.09, 0.06, 0.05), Color("2f3336"), Vector3(0, 0.82, 0.16))
	elif group == "waiter":
		Shapes.box(_body, Vector3(0.26, 0.4, 0.02), Color("2f3336"), Vector3(0, 0.6, 0.165))
		Shapes.box(_body, Vector3(0.09, 0.035, 0.02), Color("2f3336"), Vector3(0, 1.0, 0.125))
	elif group == "helper":
		Shapes.box(_body, Vector3(0.24, 0.42, 0.02), Color("5f9a96"), Vector3(0, 0.7, 0.155))
	# Regulars are known by something they always wear.
	match who:
		"krishna":
			for x: float in [-0.06, 0.06]:
				var lens := Shapes.ring(_body, 0.028, 0.036, Color("33291f"), Vector3(x, 1.2, 0.166))
				lens.rotation.x = PI / 2
			Shapes.box(_body, Vector3(0.3, 0.2, 0.26), Color("7a5a3f"), Vector3(0, 0.88, 0))
		"deepak":
			Shapes.cylinder(_body, 0.17, 0.15, 0.09, Color("33506e"), Vector3(0, 1.34, -0.01))
			Shapes.box(_body, Vector3(0.2, 0.015, 0.12), Color("33506e"), Vector3(0, 1.31, 0.18))
		"sanu":
			Shapes.ring(_body, 0.17, 0.195, Color("c23b2a"), Vector3(0, 1.22, 0)).rotation.x = PI / 2
		"sarita", "helper":
			Shapes.ball(_body, 0.085, hair, Vector3(0, 1.28, -0.19))
			var shawl := Shapes.box(_body, Vector3(0.1, 0.5, 0.02), Color("e0a93c") if who == "sarita" else Color("c9572e"), Vector3(0.02, 0.84, 0.14))
			shawl.rotation.z = 0.45
	Shapes.bake(_body)
	for x: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(x * 0.17, 0.98, 0)
		_body.add_child(arm)
		Shapes.cylinder(arm, 0.035, 0.045, 0.36, color.darkened(0.1), Vector3(0, -0.17, 0))
		Shapes.ball(arm, 0.045, skin, Vector3(0, -0.37, 0))
		Shapes.bake(arm)
		for part: MeshInstance3D in arm.get_children():
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(x * 0.075, 0.5, 0)
		_body.add_child(leg)
		Shapes.cylinder(leg, 0.045, 0.06, 0.48, Color("3a3d42"), Vector3(0, -0.25, 0))
		Shapes.bake(leg)
		_legs.append(leg)
	carry.position = Vector3(0, 0.86, 0.34)
	_body.add_child(carry)


## doing: "", smoke, pool or cheer. rise: how much higher than a stool they sit.
func pose(speed: float, seated: bool, facing: Vector2, dt: float, slump := 0.0, doing := "", rise := 0.0) -> void:
	if facing.length_squared() > 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.y), 1.0 - exp(-12.0 * dt))
	_time += dt
	_stride += speed * dt * 5.2
	var swing := sin(_stride) * clampf(speed, 0.0, 1.0) * 0.6
	_slump = lerpf(_slump, slump, 1.0 - exp(-4.0 * dt))
	_rise = lerpf(_rise, -0.06 + rise if seated else 0.0, 1.0 - exp(-14.0 * dt))
	_body.position.y = _rise + (0.0 if seated else absf(cos(_stride)) * 0.03 * clampf(speed, 0.0, 1.0))
	_body.rotation.x = _slump * 0.28
	var arms := [0.0, 0.0]
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = -1.45 if seated else swing * side
		var holding := carry.get_child_count() > 0
		arms[i] = -1.15 if holding else (-0.75 if seated else -swing * side)
	var tilt := 0.0
	match doing:
		"smoke":
			# To the lips, a long breath in, and out again.
			var beat := fmod(_time, 4.0)
			var up := smoothstep(0.0, 0.5, beat) - smoothstep(1.4, 1.9, beat)
			arms[1] = lerpf(-0.75, -2.15, up)
			tilt = -0.42 * up
			_hold_cigarette()
			_puffs.emitting = beat > 1.7 and beat < 2.7
		"pool":
			var aim := 0.5 + 0.5 * sin(_time * 1.5)
			_body.rotation.x = 0.42 * aim
			arms = [-1.25, -0.7 - 0.25 * sin(_time * 5.0) * aim]
		"cheer":
			arms = [-2.75 + 0.25 * sin(_time * 14.0), -2.75 - 0.25 * sin(_time * 14.0)]
			_body.position.y += 0.07 * absf(sin(_time * 9.0))
	if _smoke != null:
		_smoke.visible = doing == "smoke"
		if doing != "smoke":
			_puffs.emitting = false
	_hold_cue(doing == "pool")
	for i in 2:
		_arms[i].rotation.x = arms[i]
	_arms[1].rotation.z = tilt


func _hold_cigarette() -> void:
	if _smoke != null:
		return
	_smoke = Node3D.new()
	_arms[1].add_child(_smoke)
	_smoke.position = Vector3(0, -0.4, 0.03)
	Shapes.box(_smoke, Vector3(0.014, 0.014, 0.075), Color("f7f4ee"), Vector3(0, 0, 0.03))
	Shapes.add(_smoke, _ember(), Shapes.material(Color("ff6a2a"), 1.0, 0.8), Vector3(0, 0, 0.072))
	_puffs = Shapes.steam(_body, Vector3(0, 1.2, 0.24), 10, 0.13)


static func _ember() -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(0.016, 0.016, 0.014)
	return m


func _hold_cue(yes: bool) -> void:
	if yes and _cue == null:
		_cue = Node3D.new()
		_body.add_child(_cue)
		_cue.position = Vector3(-0.1, 0.86, 0.3)
		var stick := Shapes.cylinder(_cue, 0.014, 0.007, 1.2, Color("c39a66"))
		stick.rotation.x = PI / 2 + 0.12
	if _cue != null:
		_cue.visible = yes
		_cue.position.z = 0.3 + 0.06 * sin(_time * 5.0)


func show_item(data: Dictionary) -> void:
	var key := "" if data.is_empty() else "%s%s%s" % [data.kind, data.get("achar", ""), data.get("was", "")]
	if key == _carry_key:
		return
	_carry_key = key
	for n in carry.get_children():
		carry.remove_child(n)
		n.queue_free()
	Shapes.item(carry, data)
