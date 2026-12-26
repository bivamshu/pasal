class_name PoolBalls
extends Node3D
## The balls on a pool table. They roll only while somebody is playing.

const HALF := Vector2(0.88, 0.43)
const COLORS := ["ffffff", "e2b53c", "3d5a8a", "c23b2a", "7a4a78", "e8982c", "4f8a5b", "7b2f27", "15181a"]

var _balls: Array[Dictionary] = []
var _next := 1.5


func _ready() -> void:
	position.y = 0.795
	for i in COLORS.size():
		_balls.append({"node": Shapes.ball(self, 0.031, Color(COLORS[i])), "v": Vector2.ZERO})
		_balls[i].node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rack()


func _rack() -> void:
	var at := [Vector2(-0.5, 0), Vector2(0.35, 0), Vector2(0.41, 0.035), Vector2(0.41, -0.035), Vector2(0.47, 0.07), Vector2(0.47, 0), Vector2(0.47, -0.07), Vector2(0.53, 0.035), Vector2(0.53, -0.035)]
	for i in _balls.size():
		_balls[i].at = at[i]
		_balls[i].v = Vector2.ZERO


## Returns true at the moment of a shot, so the view can make the sound.
func roll(playing: bool, dt: float) -> bool:
	var shot := false
	if playing:
		_next -= dt
		if _next <= 0.0:
			_next = randf_range(3.0, 4.5)
			var target: Vector2 = _balls[randi_range(1, _balls.size() - 1)].at
			_balls[0].v = (target - _balls[0].at).normalized() * randf_range(1.3, 2.2)
			shot = true
	for i in _balls.size():
		var b := _balls[i]
		b.at += b.v * dt
		b.v *= exp(-0.95 * dt)
		if b.v.length() < 0.02:
			b.v = Vector2.ZERO
		for axis in 2:
			if absf(b.at[axis]) > HALF[axis]:
				b.at[axis] = signf(b.at[axis]) * HALF[axis]
				b.v[axis] *= -0.8
		for j in range(i + 1, _balls.size()):
			var o := _balls[j]
			var gap: Vector2 = o.at - b.at
			var d := gap.length()
			if d < 0.062 and d > 0.0001:
				var n := gap / d
				var push: float = (b.v - o.v).dot(n)
				if push > 0.0:
					b.v -= n * push
					o.v += n * push
				o.at += n * (0.062 - d) * 0.5
				b.at -= n * (0.062 - d) * 0.5
		b.node.position = Vector3(b.at.x, 0.031, b.at.y)
	return shot
