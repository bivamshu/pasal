class_name Station
extends Node3D
## A place to cook in close-up. Spots are named points the mouse can pick, with generous snapping.

const PICK_PIXELS := 62.0

var sim: GameSim
var sfx: Sfx
var title := ""
var view_size := 0.86
var focus_offset := Vector3(0, 0.05, 0.02)
var spots: Dictionary[String, Dictionary] = {}  ## name to {pos, label}
var hovered := ""
var last_problem := ""


func setup(the_sim: GameSim, the_sfx: Sfx) -> void:
	sim = the_sim
	sfx = the_sfx
	build()
	near(false)


func build() -> void:
	pass


## Small parts throw shadows only when seen from close by.
func near(yes: bool) -> void:
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.mesh.get_aabb().get_longest_axis_size() < 0.2:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if yes else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Called every frame, close-up or not, so the shop view shows the same pots cooking.
func show_state(_dt: float) -> void:
	pass


func press(_spot: String) -> void:
	pass


## E or Space while standing here.
func beat() -> void:
	pass


func release() -> void:
	pass


func drag(_cam: Camera3D, _mouse: Vector2) -> void:
	pass


func wheel(_steps: int) -> void:
	pass


## Lines for the help card: {text, done}.
func steps() -> Array[Dictionary]:
	return []


## One line about the state of the food right now.
func status() -> String:
	return ""


func leave() -> void:
	release()


func pick(cam: Camera3D, mouse: Vector2) -> String:
	var best := ""
	var best_d := PICK_PIXELS
	for spot: String in spots:
		var d := cam.unproject_position(to_global(spots[spot].pos)).distance_to(mouse)
		if d < best_d:
			best_d = d
			best = spot
	return best


func act(action: StringName, args := {}) -> bool:
	var r := sim.command(0, action, args)
	if not r.ok:
		last_problem = r.why
		sfx.play("no", 0.5)
	return r.ok


func _knob(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	Shapes.cylinder(n, 0.032, 0.028, 0.03, Color("2f3336"), Vector3(0, 0.015, 0))
	Shapes.box(n, Vector3(0.008, 0.008, 0.028), Color("f0d9a0"), Vector3(0, 0.033, -0.012))
	return n


func _burner() -> Array[MeshInstance3D]:
	Shapes.box(self, Vector3(0.38, 0.05, 0.36), Color("3b3f43"), Vector3(0, 0.025, -0.02))
	Shapes.ring(self, 0.09, 0.11, Color("22262a"), Vector3(0, 0.06, -0.02))
	var flames: Array[MeshInstance3D] = []
	for i in 12:
		var a := TAU * i / 12.0
		var m := CylinderMesh.new()
		m.bottom_radius = 0.011
		m.top_radius = 0.0
		m.height = 0.04
		m.radial_segments = 6
		flames.append(Shapes.add(self, m, Shapes.material(Color("4aa3ff"), 1.0, 1.6), Vector3(cos(a) * 0.125, 0.075, -0.02 + sin(a) * 0.125)))
	return flames


func _show_flames(flames: Array[MeshInstance3D], level: int, knob: Node3D) -> void:
	for i in flames.size():
		var f := flames[i]
		f.visible = level > 0
		f.scale.y = level * (0.42 + 0.08 * sin(Time.get_ticks_msec() * 0.02 + i * 2.0))
	knob.rotation.y = lerp_angle(knob.rotation.y, -level * PI / 3.5, 0.3)


const FLAME_WORDS: Array[String] = ["off", "low", "medium", "high"]
