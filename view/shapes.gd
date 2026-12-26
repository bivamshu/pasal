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
		elif color.a >= 1.0:
			m.set_meta("plain", true)
		_materials[key] = m
	return _materials[key]


const PALETTE := 32  ## the palette holds this many colours squared

static var _palette_image: Image
static var _palette_texture: ImageTexture
static var _palette := {}  ## colour to its place in the palette


## One material for every plain colour of the same roughness: the colour comes from a tiny picture.
static func _palette_material(rough: float) -> StandardMaterial3D:
	var key := "palette/%.2f" % rough
	if not _materials.has(key):
		if _palette_image == null:
			_palette_image = Image.create(PALETTE, PALETTE, false, Image.FORMAT_RGBA8)
			_palette_texture = ImageTexture.create_from_image(_palette_image)
		var m := StandardMaterial3D.new()
		m.albedo_texture = _palette_texture
		m.roughness = rough
		m.set_meta("palette", true)
		_materials[key] = m
	return _materials[key]


static func _palette_uv(color: Color) -> Vector2:
	var key := color.to_html(false)
	if not _palette.has(key):
		var i := _palette.size()
		assert(i < PALETTE * PALETTE, "the palette is full")
		_palette[key] = i
		_palette_image.set_pixel(i % PALETTE, i / PALETTE, color)
		_palette_texture.update(_palette_image)
	var at: int = _palette[key]
	return Vector2(at % PALETTE + 0.5, at / PALETTE + 0.5) / PALETTE


## A colour with a pattern, laid out in metres. Only for pieces that go through bake(), which works out the layout.
static func pattern(kind: String, color: Color) -> StandardMaterial3D:
	var key := "%s/%s" % [kind, color.to_html()]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = Patterns.get_texture(kind)
		m.roughness = 0.85
		m.set_meta("tile", Patterns.SIZES[kind])
		_materials[key] = m
	return _materials[key]


static func slab(parent: Node3D, size: Vector3, kind: String, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, pattern(kind, color), pos)


## Joins everything under a node into one mesh for each material, all plain colours counting as one, so a detailed model draws as cheaply as a plain one.
static func bake(root: Node3D) -> Node3D:
	var groups := {}
	var used: Array[Node] = []
	_collect(root, Transform3D.IDENTITY, groups, used)
	for n in used:
		n.get_parent().remove_child(n)
		n.queue_free()
	# What is left of nested models is only empty holders.
	for n in root.get_children():
		if n.get_class() == "Node3D" and n.find_children("*", "VisualInstance3D", true, false).is_empty():
			root.remove_child(n)
			n.queue_free()
	for mat: Material in groups:
		var g: Dictionary = groups[mat]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_INDEX] = g.i
		if mat.has_meta("tile"):
			arrays[Mesh.ARRAY_TEX_UV] = _lay_out(g.v, g.n, mat.get_meta("tile"))
		elif mat.has_meta("palette"):
			arrays[Mesh.ARRAY_TEX_UV] = g.uv
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		add(root, mesh, mat)
	return root


static func _collect(node: Node, at: Transform3D, groups: Dictionary, used: Array[Node]) -> void:
	for c in node.get_children():
		if not c is Node3D or c is Label3D or c is CPUParticles3D:
			continue
		var here: Transform3D = at * c.transform
		if c is MeshInstance3D:
			var a: Array = c.mesh.surface_get_arrays(0)
			var mat: Material = c.material_override
			var plain := mat.has_meta("plain")
			var tint := Color.WHITE
			if plain:
				tint = (mat as StandardMaterial3D).albedo_color
				mat = _palette_material((mat as StandardMaterial3D).roughness)
			if not groups.has(mat):
				groups[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array(), "uv": PackedVector2Array()}
			var g: Dictionary = groups[mat]
			var first: int = g.v.size()
			if plain:
				var spot := PackedVector2Array()
				spot.resize(a[Mesh.ARRAY_VERTEX].size())
				spot.fill(_palette_uv(tint))
				g.uv.append_array(spot)
			elif mat.has_meta("palette"):
				g.uv.append_array(a[Mesh.ARRAY_TEX_UV])
			g.v.append_array(here * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			var turn := Transform3D(here.basis.inverse().transposed(), Vector3.ZERO)
			var normals := turn * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			for i in normals.size():
				normals[i] = normals[i].normalized()
			g.n.append_array(normals)
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in index.size():
				index[i] += first
			g.i.append_array(index)
			used.append(c)
		_collect(c, here, groups, used)


static func _lay_out(points: PackedVector3Array, normals: PackedVector3Array, tile: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		var p := points[i] / tile
		var n := normals[i].abs()
		out[i] = Vector2(p.x, p.z) if n.y > maxf(n.x, n.z) else (Vector2(p.z, -p.y) if n.x > n.z else Vector2(p.x, -p.y))
	return out


static var _stamps := {}


## Builds a small model once and reuses its meshes for every later copy.
static func stamp(parent: Node3D, key: String, pos: Vector3, build: Callable) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	if _stamps.has(key):
		for part: Array in _stamps[key]:
			add(n, part[0], part[1])
		return n
	build.call(n)
	bake(n)
	_stamps[key] = n.get_children().map(func(m: MeshInstance3D) -> Array: return [m.mesh, m.material_override])
	return n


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
	m.radial_segments = 28 if maxf(bottom, top) > 0.05 else 14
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
	m.radial_segments = 20 if radius > 0.03 else 10
	m.rings = 10 if radius > 0.03 else 5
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
	var node := stamp(parent, "momo" + color.to_html(), pos, func(n: Node3D) -> void:
		ball(n, 0.034, color, Vector3(0, 0.02, 0), Vector3(1, 0.72, 1))
		for i in 9:
			var a := TAU * i / 9.0
			var pleat := ball(n, 0.011, color.lightened(0.15), Vector3(cos(a) * 0.018, 0.036, sin(a) * 0.018), Vector3(0.7, 0.9, 1.5))
			pleat.rotation.y = -a + 0.9
		ball(n, 0.009, color.darkened(0.08), Vector3(0, 0.044, 0)))
	node.scale = Vector3.ONE * size
	return node


const MILK_TEA := Color("b9804f")
const BLACK_TEA := Color("7a3415")


## A steel-rimmed glass, the way tea is served on the street.
static func cup(parent: Node3D, pos: Vector3, fill := 1.0, tea := MILK_TEA) -> Node3D:
	return stamp(parent, "cup%.1f%s" % [fill, tea.to_html()], pos, func(n: Node3D) -> void:
		cylinder(n, 0.026, 0.036, 0.08, Color("dfe9ea"), Vector3(0, 0.04, 0), true)
		if fill > 0.0:
			var h := 0.07 * fill
			cylinder(n, 0.0255, lerpf(0.027, 0.0355, fill), h, tea, Vector3(0, 0.004 + h / 2.0, 0)))


static func plate(parent: Node3D, pos: Vector3, count := 5, achar := false) -> Node3D:
	return stamp(parent, "plate%d%s" % [count, achar], pos, func(n: Node3D) -> void:
		_dish(n)
		for i in count:
			var a := TAU * i / 5.0 + 0.3
			momo(n, Vector3(cos(a) * 0.064, 0.012, sin(a) * 0.064), Color("f3e6cc"), 0.95)
		if achar:
			cylinder(n, 0.02, 0.028, 0.022, Color("cfd6d8"), Vector3(0, 0.022, 0))
			cylinder(n, 0.022, 0.024, 0.006, Color("d8562c"), Vector3(0, 0.033, 0)))


static func _dish(n: Node3D) -> void:
	cylinder(n, 0.07, 0.115, 0.014, Color("e4e7e8"), Vector3(0, 0.007, 0))
	ring(n, 0.108, 0.117, Color("5f9a96"), Vector3(0, 0.014, 0))


## Loose coils of noodle with vegetables through them.
static func noodles(n: Node3D, at: Vector3, spread: float, color: Color, seed_value := 3, greens := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 13:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread * 0.55
		var size := spread * rng.randf_range(0.35, 0.6)
		var coil := ring(n, size - 0.0045, size + 0.0045, color.darkened(rng.randf() * 0.18), at + Vector3(cos(a) * r, rng.randf() * 0.03, sin(a) * r))
		coil.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
	for i in greens:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread * 0.9
		var bit := box(n, Vector3(0.03, 0.006, 0.01), [Color("cf4a2c"), Color("7d9a45"), Color("d9b0bd")][i % 3], at + Vector3(cos(a) * r, 0.03 + rng.randf() * 0.012, sin(a) * r))
		bit.rotation.y = rng.randf() * TAU


## A straight glass for the bar. Beer gets a head of foam.
static func glass(parent: Node3D, kind: String) -> Node3D:
	return stamp(parent, "glass " + kind, Vector3.ZERO, func(n: Node3D) -> void:
		var small := kind == "raksi"
		var h := 0.06 if small else 0.12
		cylinder(n, 0.026, 0.032, h, Color("dfe9ea"), Vector3(0, h / 2, 0), true)
		cylinder(n, 0.0268, 0.0322, h * 0.82, Color(Dishes.ALL[kind].color), Vector3(0, h * 0.43, 0))
		if kind == "beer":
			cylinder(n, 0.031, 0.033, 0.022, Color("fbf6e8"), Vector3(0, h, 0))
		elif not small:
			ball(n, 0.017, Color("d9c94a"), Vector3(0.026, h, 0), Vector3(0.4, 1, 1)))


static func item(parent: Node3D, data: Dictionary) -> Node3D:
	if data.is_empty():
		return null
	match data.kind:
		"tea":
			return cup(parent, Vector3.ZERO, data.fill)
		"black":
			return cup(parent, Vector3.ZERO, data.fill, BLACK_TEA)
		"momo":
			return plate(parent, Vector3.ZERO, 5, data.achar)
		"soda", "raksi", "beer", "cocktail":
			return glass(parent, data.kind)
		"coffee", "latte":
			return stamp(parent, data.kind, Vector3.ZERO, func(n: Node3D) -> void:
				cylinder(n, 0.045, 0.06, 0.008, Color("f7f4ee"), Vector3(0, 0.004, 0))
				cylinder(n, 0.024, 0.038, 0.05, Color("f7f4ee"), Vector3(0, 0.033, 0), true)
				cylinder(n, 0.03, 0.036, 0.04, Color(Dishes.ALL[data.kind].color), Vector3(0, 0.032, 0))
				if data.kind == "latte":
					ball(n, 0.014, Color("f6ead6"), Vector3(0, 0.052, 0), Vector3(1, 0.2, 1.3)))
		"chowmein", "fried_rice":
			return stamp(parent, data.kind, Vector3.ZERO, func(n: Node3D) -> void:
				_dish(n)
				if data.kind == "chowmein":
					noodles(n, Vector3(0, 0.018, 0), 0.085, Color("d9a24a"))
				else:
					rice(n, Vector3(0, 0.014, 0), 0.075))
		"sekuwa":
			return stamp(parent, "sekuwa", Vector3.ZERO, func(n: Node3D) -> void:
				_dish(n)
				for i in 3:
					skewer(n, Vector3((i - 1) * 0.045, 0.026, 0), Color("8f4a2a"), 0.75))
		"samosa":
			return stamp(parent, "samosa", Vector3.ZERO, func(n: Node3D) -> void:
				_dish(n)
				samosa(n, Vector3(0, 0.014, 0)))
		"cake":
			return stamp(parent, "cake", Vector3.ZERO, func(n: Node3D) -> void:
				_dish(n)
				cake(n, Vector3(0, 0.014, 0)))
	return cup(parent, Vector3.ZERO, 0.0) if Dishes.ALL[data.was].shelf == "cups" else plate(parent, Vector3.ZERO, 0)


static func rice(n: Node3D, at: Vector3, spread: float) -> void:
	ball(n, spread, Color("efe3bf"), at, Vector3(1, 0.42, 1))
	for i in 26:
		var a := i * 2.4
		var r := spread * 0.85 * sqrt(i / 26.0)
		var y := 0.42 * sqrt(maxf(spread * spread - r * r, 0.0))
		box(n, Vector3(0.012, 0.006, 0.009), [Color("cf4a2c"), Color("6f9440"), Color("f7efd8"), Color("e0b040")][i % 4], at + Vector3(cos(a) * r, y, sin(a) * r)).rotation.y = a


static func skewer(n: Node3D, at: Vector3, color: Color, size := 1.0) -> void:
	box(n, Vector3(0.006, 0.006, 0.3) * size, Color("d9c08c"), at)
	for i in 4:
		box(n, Vector3(0.036, 0.03, 0.036) * size, color.darkened(0.12 * (i % 2)), at + Vector3(0, 0, (-0.09 + i * 0.046) * size)).rotation.y = 0.2 * i


static func samosa(n: Node3D, at: Vector3) -> void:
	for x: float in [-0.036, 0.036]:
		var m := PrismMesh.new()
		m.size = Vector3(0.07, 0.055, 0.05)
		add(n, m, material(Color("d49a4c")), at + Vector3(x, 0.027, 0)).rotation.y = x * 9.0


static func cake(n: Node3D, at: Vector3) -> void:
	for i in 3:
		box(n, Vector3(0.05, 0.016, 0.09), [Color("6b3a26"), Color("f5e6cf"), Color("6b3a26")][i], at + Vector3(0, 0.008 + i * 0.016, 0))
	box(n, Vector3(0.052, 0.008, 0.092), Color("f7efe2"), at + Vector3(0, 0.052, 0))
	ball(n, 0.011, Color("c23b2a"), at + Vector3(0, 0.063, -0.02))
