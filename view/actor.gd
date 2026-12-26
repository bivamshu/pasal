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


func dress(color: Color, group := "") -> void:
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
	for x: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(x * 0.17, 0.98, 0)
		_body.add_child(arm)
		Shapes.cylinder(arm, 0.035, 0.045, 0.36, color.darkened(0.1), Vector3(0, -0.17, 0))
		Shapes.ball(arm, 0.045, skin, Vector3(0, -0.37, 0))
		_arms.append(arm)
		var leg := Node3D.new()
		leg.position = Vector3(x * 0.075, 0.5, 0)
		_body.add_child(leg)
		Shapes.cylinder(leg, 0.045, 0.06, 0.48, Color("3a3d42"), Vector3(0, -0.25, 0))
		_legs.append(leg)
	carry.position = Vector3(0, 0.86, 0.34)
	_body.add_child(carry)


func pose(speed: float, seated: bool, facing: Vector2, dt: float, slump := 0.0) -> void:
	if facing.length_squared() > 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.y), 1.0 - exp(-12.0 * dt))
	_stride += speed * dt * 5.2
	var swing := sin(_stride) * clampf(speed, 0.0, 1.0) * 0.6
	_slump = lerpf(_slump, slump, 1.0 - exp(-4.0 * dt))
	_body.position.y = -0.06 if seated else absf(cos(_stride)) * 0.03 * clampf(speed, 0.0, 1.0)
	_body.rotation.x = _slump * 0.28
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = -1.45 if seated else swing * side
		var holding := carry.get_child_count() > 0
		_arms[i].rotation.x = -1.15 if holding else (-0.75 if seated else -swing * side)


func show_item(data: Dictionary) -> void:
	var key := "" if data.is_empty() else "%s%s%s" % [data.kind, data.get("achar", ""), data.get("was", "")]
	if key == _carry_key:
		return
	_carry_key = key
	for n in carry.get_children():
		carry.remove_child(n)
		n.queue_free()
	Shapes.item(carry, data)
