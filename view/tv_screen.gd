class_name TvScreen
extends Node3D
## What is on television. On match days, a football match small enough to follow from a stool.

const PITCH := Vector2(1.08, 0.58)

var _players: Array[Dictionary] = []
var _ball: MeshInstance3D
var _ball_to := Vector2.ZERO
var _score: Label3D
var _pitch := Node3D.new()
var _show := Node3D.new()
var _bars: Array[MeshInstance3D] = []
var _flash := 0.0
var _goals := -1
var _time := 0.0


func _ready() -> void:
	position = Vector3(0, 1.62, 0.06)
	add_child(_pitch)
	add_child(_show)
	_panel(_pitch, Vector3(PITCH.x + 0.04, PITCH.y + 0.06, 0.004), "3f9a55", Vector3.ZERO)
	for x: float in [-0.5, 0.0, 0.5]:
		_panel(_pitch, Vector3(0.006, PITCH.y, 0.005), "d9f0dc", Vector3(x * PITCH.x, 0, 0.001))
	for y: float in [-0.5, 0.5]:
		_panel(_pitch, Vector3(PITCH.x, 0.006, 0.005), "d9f0dc", Vector3(0, y * PITCH.y, 0.001))
	for i in 10:
		var team := i % 2
		var home := Vector2(lerpf(-0.42, 0.3, (i / 2) / 4.0) * (1.0 if team == 0 else -1.0), [-0.15, 0.12, 0.0, -0.08, 0.16][i / 2])
		_players.append({"node": _panel(_pitch, Vector3(0.026, 0.05, 0.006), "e2442f" if team == 0 else "3f78d9", Vector3.ZERO), "home": home, "at": home})
	_ball = _panel(_pitch, Vector3(0.018, 0.018, 0.008), "ffffff", Vector3.ZERO)
	_score = Label3D.new()
	_score.font_size = 40
	_score.pixel_size = 0.0021
	_score.outline_size = 10
	_score.position = Vector3(0, 0.24, 0.012)
	_pitch.add_child(_score)
	# Between matches: a music programme.
	_panel(_show, Vector3(PITCH.x + 0.04, PITCH.y + 0.06, 0.004), "27325a", Vector3.ZERO)
	for i in 9:
		_bars.append(_panel(_show, Vector3(0.07, 0.2, 0.006), ["e8982c", "e2442f", "5fb7ae"][i % 3], Vector3((i - 4) * 0.11, -0.1, 0.002)))


func _panel(parent: Node3D, size: Vector3, color: String, at: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var part := Shapes.add(parent, m, Shapes.material(Color(color), 1.0, 0.55), at)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func play(game: Dictionary, dt: float) -> void:
	_time += dt
	_pitch.visible = game.on
	_show.visible = not game.on
	if not game.on:
		for i in _bars.size():
			_bars[i].scale.y = 0.4 + 1.1 * absf(sin(_time * (1.7 + i * 0.31) + i))
		return
	var goals: int = int(game.score[0]) + int(game.score[1])
	if _goals >= 0 and goals > _goals:
		_flash = 2.5
		_ball_to = Vector2(0.54 if randf() < 0.5 else -0.54, 0.0)
	_goals = goals
	_flash = maxf(_flash - dt, 0.0)
	_score.text = "GOAL!" if _flash > 0.0 and int(_time * 5.0) % 2 == 0 else "KTM %d   %d PKR" % [game.score[0], game.score[1]]
	var ball := Vector2(_ball.position.x, _ball.position.y)
	if ball.distance_to(_ball_to) < 0.03 and _flash <= 0.0:
		_ball_to = Vector2(randf_range(-0.46, 0.46), randf_range(-0.22, 0.22))
	ball = ball.move_toward(_ball_to, dt * 0.38)
	_ball.position = Vector3(ball.x, ball.y, 0.006)
	for p in _players:
		var want: Vector2 = p.home.lerp(ball, 0.45) + Vector2(0, 0.02 * sin(_time * 3.0 + p.home.x * 20.0))
		p.at = p.at.move_toward(want, dt * 0.16)
		p.node.position = Vector3(p.at.x, p.at.y, 0.004)
