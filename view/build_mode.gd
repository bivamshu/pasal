class_name BuildMode
extends Node3D
## Rearranging the shop while it is closed. Pick up, turn, put down, buy, sell.

const FITS := Color("7fae5c")
const BLOCKED := Color("d2543f")

signal shop_wanted(tab: String)

var active := false
var _sim: GameSim
var _room: Room
var _cam: IsoCamera
var _hud: Hud
var _panel: PanelContainer
var _info: Label
var _held := {}  ## kind, id (-1 when it is new), turn
var _ghost: Node3D
var _at := {}  ## pos, turn and why ("" when it fits)
var _hovered := -1
var _zoom := 7.0


func setup(sim: GameSim, room: Room, cam: IsoCamera, hud: Hud) -> void:
	_sim = sim
	_room = room
	_cam = cam
	_hud = hud
	_panel = Ui.panel(hud, Vector2.ZERO)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	Ui.label(col, 24, Ui.RED).text = "Arrange the shop"
	for o: Array in [["Buy something new", "seats"], ["Paint and tiles", "paint"], ["Rooms", "rooms"]]:
		var b := Ui.button(col, o[0], 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: shop_wanted.emit(o[1]))
	_info = Ui.label(col, 17)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(270, 66)
	Ui.button(col, "Done", 20).pressed.connect(func() -> void: stop())


func start() -> void:
	active = true
	_zoom = _cam.zoom
	_cam.zoom = maxf(_cam.zoom, 7.0 + 2.4 * _sim.layout.rooms())
	_panel.visible = true
	_info.text = "Click something in the shop to move it, turn it, repaint it or sell it."


func stop() -> void:
	drop()
	if active:
		_cam.zoom = _zoom
	active = false
	_panel.visible = false


func held_kind() -> String:
	return _held.get("kind", "")


func prompt() -> String:
	if not _held.is_empty():
		if _at.get("why", "") != "":
			return _at.why[0].to_upper() + _at.why.substr(1)
		var t := "Click to put it down" + ("" if Furniture.is_wall(_held.kind) else "      R  turn") + "      T  colour      Q  put it back"
		return t + ("" if _held.id < 0 else "      X  sell for Rs%d" % Furniture.resale(_held.kind))
	if _hovered >= 0:
		return "Click to move: %s" % Furniture.KINDS[_sim.layout.find(_hovered).kind].name
	return "Q   Done"


func follow(mouse: Vector2) -> void:
	var p := _floor(mouse)
	if _held.is_empty():
		_hovered = _under(mouse, p)
		return
	var spot := _sim.layout.snap(_held.kind, p, _held.turn)
	if _at.get("pos") == spot.pos and _at.get("turn") == spot.turn:
		return
	_at = {"pos": spot.pos, "turn": spot.turn, "why": _sim.layout.problem(_held.kind, spot.pos, spot.turn, _held.id)}
	if _held.id < 0 and _at.why == "" and Furniture.KINDS[_held.kind].price > _sim.cash:
		_at.why = "you do not have enough cash"
	Furnish.put(_ghost, _held.kind, spot.pos, spot.turn, _sim.layout)
	Furnish.tint(_ghost, FITS if _at.why == "" else BLOCKED)


func click(mouse: Vector2) -> void:
	follow(mouse)
	if _held.is_empty():
		if _hovered >= 0:
			var o := _sim.layout.find(_hovered)
			_hold(o.kind, o.id, o.turn, o.color)
			_room.piece(o.id).position.y = -50.0
			follow(mouse)
		return
	var r: Dictionary
	if _held.id < 0:
		r = _sim.command(0, &"place", {"kind": _held.kind, "pos": _at.pos, "turn": _at.turn, "color": _held.color})
	else:
		r = _sim.command(0, &"move", {"id": _held.id, "pos": _at.pos, "turn": _at.turn})
	if r.ok:
		if _held.id >= 0 and _held.color != _sim.layout.find(_held.id).color:
			_sim.command(0, &"recolor", {"id": _held.id, "color": _held.color})
		_let_go()
	else:
		_hud.toast(r.why[0].to_upper() + r.why.substr(1))


## The next colour, on whatever is held.
func recolor() -> void:
	if _held.is_empty():
		_hud.toast("Pick something up first")
		return
	_held.color = (_held.color + 1) % Furniture.COLORS.size()
	_ghost.queue_free()
	_ghost = Furnish.build(self, _held.kind, _held.color)
	Bazaar.dress(_ghost, _held.kind, _sim)
	_at = {}


func turn() -> void:
	if not _held.is_empty() and not Furniture.is_wall(_held.kind):
		_held.turn = (_held.turn + 1) % 4
		_at = {}


func sell() -> void:
	if _held.is_empty() or _held.id < 0:
		return
	var r := _sim.command(0, &"sell", {"id": _held.id})
	if r.ok:
		_let_go()
	else:
		_hud.toast(r.why[0].to_upper() + r.why.substr(1))


## Puts whatever is held back where it came from. Returns false if nothing was held.
func drop() -> bool:
	if _held.is_empty():
		return false
	var o := _sim.layout.find(_held.id)
	if not o.is_empty():
		Furnish.put(_room.piece(o.id), o.kind, o.pos, o.turn, _sim.layout)
	_let_go()
	return true


func take_new(kind: String, color := 0) -> void:
	drop()
	_hold(kind, -1, 0, color)
	_info.text = Furniture.KINDS[kind].help


func _hold(kind: String, id: int, turn_: int, color: int) -> void:
	_held = {"kind": kind, "id": id, "turn": turn_, "color": color}
	_at = {}
	_hovered = -1
	_ghost = Furnish.build(self, kind, color)
	Bazaar.dress(_ghost, kind, _sim)


func _let_go() -> void:
	_held = {}
	_at = {}
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


func _floor(mouse: Vector2) -> Vector2:
	var from := _cam.project_ray_origin(mouse)
	var dir := _cam.project_ray_normal(mouse)
	var p := from + dir * (-from.y / dir.y)
	return Vector2(p.x, p.z).clamp(_sim.layout.bounds().position, _sim.layout.bounds().end)


func _under(mouse: Vector2, p: Vector2) -> int:
	var best := -1
	var best_d := 55.0
	for o in _sim.layout.objects:
		var wall := Furniture.is_wall(o.kind)
		var piece := _room.piece(o.id)
		if piece == null or not piece.visible:
			continue
		var middle := piece.global_position + Vector3(0, 1.55 if wall else (0.05 if Furniture.is_flat(o.kind) else 0.6), 0)
		var d := _cam.unproject_position(middle).distance_to(mouse)
		if not wall and Furniture.rect_of(o.kind, o.pos, o.turn).has_point(p):
			d = minf(d, 40.0 if Furniture.is_flat(o.kind) else 25.0)
		if d < best_d:
			best_d = d
			best = o.id
	return best
