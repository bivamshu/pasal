class_name IsoCamera
extends Camera3D
## Fixed high angle over the shop that glides down to a station when the player cooks.

const DISTANCE := 13.0

var focus := Vector3(3.5, 0, 2.5)
var yaw := PI / 4  ## where the shop view is turned to
var zoom := 7.0
var close_up := false
var farthest := 10.0  ## how far out the wheel goes, more in a bigger shop
var _at := focus
var _yaw := yaw
var _pitch := deg_to_rad(38)
var _size := zoom
var _want_focus := focus
var _want_size := zoom
var _close_yaw := 0.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	near = 0.1
	far = 45.0
	_place()


func turn(steps: int) -> void:
	yaw += steps * PI / 2


func zoom_by(steps: float) -> void:
	zoom = clampf(zoom + steps * 0.7, 4.0, farthest)


func look_close(at: Vector3, view_size: float, turned := 0.0) -> void:
	_close_yaw = turned
	close_up = true
	_want_focus = at
	_want_size = view_size


func look_wide() -> void:
	close_up = false


## Direction on the floor that means "up the screen".
func up_screen() -> Vector2:
	return -Vector2(sin(yaw), cos(yaw))


func _process(dt: float) -> void:
	var k := 1.0 - exp(-11.0 * dt)
	_at = _at.lerp(_want_focus if close_up else focus, k)
	_size = lerpf(_size, _want_size if close_up else zoom, k)
	_yaw = lerp_angle(_yaw, _close_yaw if close_up else yaw, k)
	_pitch = lerpf(_pitch, deg_to_rad(56.0 if close_up else 38.0), k)
	_place()


func snap() -> void:
	_process(10.0)


func _place() -> void:
	# Narrow windows zoom out instead of cutting off the sides.
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	size = _size * maxf(1.0, (16.0 / 9.0) / (view.x / view.y))
	var away := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	position = _at + away * DISTANCE
	basis = Basis.looking_at(-away)
