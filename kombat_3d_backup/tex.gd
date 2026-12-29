extends RefCounted
## Procedural materials and low-poly mesh helpers shared by fighters and stage.

const SIZE := 256
static var _cache := {}


static func mat(kind: String, color: Color, rough := 0.85, metal := 0.0, world_scale := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var maps := _maps(kind)
	m.albedo_color = color
	m.albedo_texture = maps[0]
	m.normal_enabled = true
	m.normal_texture = maps[1]
	m.roughness = rough
	m.metallic = metal
	if world_scale > 0.0:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * world_scale
	return m


static func glow(color: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color * energy
	return m


static func _maps(kind: String) -> Array:
	if _cache.has(kind):
		return _cache[kind]
	var noise := FastNoiseLite.new()
	noise.seed = hash(kind)
	noise.frequency = 0.03
	noise.fractal_octaves = 5
	var grain := noise.get_seamless_image(SIZE, SIZE).get_data()
	var height := PackedByteArray()
	height.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var n := grain[y * SIZE + x] / 255.0
			var v := 1.0
			match kind:
				"cloth":
					v = 0.72 + 0.25 * n + 0.08 * sin(x * TAU / 8.0) * sin(y * TAU / 8.0)
				"burlap":
					v = 0.55 + 0.3 * n + 0.2 * sin(x * TAU / 16.0) * sin(y * TAU / 16.0)
				"tile":
					var edge := mini(mini(x % 128, 127 - x % 128), mini(y % 128, 127 - y % 128))
					v = (0.5 + 0.45 * n) * clampf(edge / 5.0, 0.3, 1.0)
				"brick":
					var row := y / 32
					var bx := (x + (row % 2) * 32) % 64
					var gap := mini(mini(bx, 63 - bx), mini(y % 32, 31 - y % 32))
					v = (0.5 + 0.45 * n) * clampf(gap / 3.0, 0.35, 1.0)
				"smooth":
					v = 0.86 + 0.14 * n
				_:
					v = 0.45 + 0.55 * n
			height[y * SIZE + x] = int(clampf(v, 0.0, 1.0) * 255.0)
	var albedo := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, height)
	var normal: Image = albedo.duplicate()
	normal.bump_map_to_normal_map(1.0 if kind == "smooth" else 4.0)
	albedo.generate_mipmaps()
	normal.generate_mipmaps()
	_cache[kind] = [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(normal)]
	return _cache[kind]


## rings: [y, radius_x, radius_z, center_z = 0, center_x = 0], ascending y.
static func loft(rings: Array, sides := 10, boxy := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in rings:
		var cz: float = ring[3] if ring.size() > 3 else 0.0
		var cx: float = ring[4] if ring.size() > 4 else 0.0
		for j in sides + 1:
			var a := TAU * j / sides
			var c := cos(a)
			var s := sin(a)
			st.set_uv(Vector2(2.0 * j / sides, ring[0] * 3.0))
			st.add_vertex(Vector3(
				cx + ring[1] * signf(c) * pow(absf(c), boxy), ring[0],
				cz + ring[2] * signf(s) * pow(absf(s), boxy)))
	var w := sides + 1
	for i in rings.size() - 1:
		for j in sides:
			var a := i * w + j
			for k: int in [a, a + 1, a + w + 1, a, a + w + 1, a + w]:
				st.add_index(k)
	for top: bool in [false, true]:
		var ring: Array = rings[-1] if top else rings[0]
		var base := (rings.size() - 1) * w if top else 0
		var center := rings.size() * w + int(top)
		st.set_uv(Vector2(0.5, ring[0] * 3.0))
		st.add_vertex(Vector3(ring[4] if ring.size() > 4 else 0.0, ring[0], ring[3] if ring.size() > 3 else 0.0))
		for j in sides:
			for k: int in ([base + j, base + j + 1, center] if top else [base + j + 1, base + j, center]):
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func ball(rx: float, ry: float, rz: float, sides := 10) -> ArrayMesh:
	var rings := []
	for i in 7:
		var a := lerpf(-PI / 2 + 0.15, PI / 2 - 0.15, i / 6.0)
		rings.append([sin(a) * ry, cos(a) * rx, cos(a) * rz])
	return loft(rings, sides)


static func add(parent: Node, mesh: Mesh, material: Material, pos := Vector3.ZERO, degrees := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.rotation_degrees = degrees
	parent.add_child(node)
	return node


static func box(parent: Node, size: Vector3, material: Material, pos := Vector3.ZERO, degrees := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, material, pos, degrees)


static func soft_dot() -> Texture2D:
	if not _cache.has("dot"):
		var tex := GradientTexture2D.new()
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_cache["dot"] = tex
	return _cache["dot"]


static func particles(color: Color, size: float, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = soft_dot()
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = m
	p.mesh = quad
	p.color = color
	return p
