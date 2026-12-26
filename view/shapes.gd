class_name Shapes
extends RefCounted
## Small helpers for building models from simple shapes.

static var _materials: Dictionary[String, StandardMaterial3D] = {}


static func material(color: Color, rough := 0.85, glow := 0.0) -> StandardMaterial3D:
	var key := "%s/%.2f/%.2f" % [color.to_html(), rough, glow]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]


static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.scale = scale
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, material(color), pos)


static func cylinder(parent: Node3D, bottom: float, top: float, height: float, color: Color,
		pos := Vector3.ZERO, open := false) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = height
	m.radial_segments = 28
	m.rings = 1
	m.cap_top = not open
	var node := add(parent, m, material(color, 0.5), pos)
	if open:
		# The inside is a second, inward-facing wall. A double-sided material would
		# need its own shaders, which cost seconds on a first visit.
		var inside := m.duplicate() as CylinderMesh
		inside.flip_faces = true
		inside.cap_bottom = false
		var wall := add(node, inside, node.material_override)
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func ball(parent: Node3D, radius: float, color: Color, pos := Vector3.ZERO, squash := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 20
	m.rings = 10
	return add(parent, m, material(color), pos, squash)


static func ring(parent: Node3D, inner: float, outer: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 28
	m.ring_segments = 8
	return add(parent, m, material(color, 0.5), pos)


static func steam(parent: Node3D, pos: Vector3, amount := 14, size := 0.09) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _puff()
	quad.material = m
	p.mesh = quad
	p.amount = amount
	p.lifetime = 1.4
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.24
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	# Puffs grow and shrink away. Fading through vertex colour drew black blobs in this renderer.
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0))
	grow.add_point(Vector2(0.3, 1))
	grow.add_point(Vector2(1, 0))
	p.scale_amount_curve = grow
	p.position = pos
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


static var _puff_texture: ImageTexture


## A soft white dot, drawn pixel by pixel.
static func _puff() -> ImageTexture:
	if _puff_texture == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(1, 1, 1, 0.45 * pow(clampf(1.0 - d, 0.0, 1.0), 1.5)))
		_puff_texture = ImageTexture.create_from_image(img)
	return _puff_texture


static func momo(parent: Node3D, pos: Vector3, color := Color("f3e6cc"), size := 1.0) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	n.scale = Vector3.ONE * size
	ball(n, 0.034, color, Vector3(0, 0.02, 0), Vector3(1, 0.72, 1))
	for i in 7:
		var a := TAU * i / 7.0
		ball(n, 0.011, color.lightened(0.15), Vector3(cos(a) * 0.017, 0.037, sin(a) * 0.017), Vector3(1, 0.9, 1))
	ball(n, 0.009, color.darkened(0.08), Vector3(0, 0.043, 0))
	return n


static func cup(parent: Node3D, pos: Vector3, fill := 1.0) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	cylinder(n, 0.026, 0.036, 0.08, Color("dfe9ea"), Vector3(0, 0.04, 0), true)
	if fill > 0.0:
		var h := 0.07 * fill
		cylinder(n, 0.024, lerpf(0.025, 0.034, fill), h, Color("b9804f"), Vector3(0, 0.004 + h / 2.0, 0))
	return n


static func plate(parent: Node3D, pos: Vector3, count := 5, achar := false) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	cylinder(n, 0.07, 0.115, 0.014, Color("e4e7e8"), Vector3(0, 0.007, 0))
	for i in count:
		var a := TAU * i / 5.0 + 0.3
		momo(n, Vector3(cos(a) * 0.064, 0.012, sin(a) * 0.064), Color("f3e6cc"), 0.95)
	if achar:
		cylinder(n, 0.02, 0.028, 0.022, Color("cfd6d8"), Vector3(0, 0.022, 0))
		cylinder(n, 0.022, 0.024, 0.006, Color("d8562c"), Vector3(0, 0.033, 0))
	return n


static func item(parent: Node3D, data: Dictionary) -> Node3D:
	if data.is_empty():
		return null
	match data.kind:
		"tea":
			return cup(parent, Vector3.ZERO, data.fill)
		"momo":
			return plate(parent, Vector3.ZERO, 5, data.achar)
	return cup(parent, Vector3.ZERO, 0.0) if data.was == "tea" else plate(parent, Vector3.ZERO, 0)
