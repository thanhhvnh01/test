extends Node3D
## "Lo Banh Co": moonlit temple courtyard with a giant bread oven.

const Tex := preload("res://kombat/tex.gd")

var flames: Array[OmniLight3D] = []
var monks: Array[Node3D] = []
var time := 0.0


func _ready() -> void:
	var stone := Tex.mat("stone", Color("75778a"), 0.95, 0.0, 0.45)
	var dark := Tex.mat("stone", Color("5a5a68"), 0.95, 0.0, 0.4)
	var tile := Tex.mat("tile", Color("5f5a68"), 0.75, 0.0, 0.42)
	var brick := Tex.mat("brick", Color("8a4a3a"), 0.95, 0.0, 0.6)
	var brass := Tex.mat("smooth", Color("c99a3c"), 0.35, 0.6)
	_sky()
	Tex.box(self, Vector3(40, 1, 16), tile, Vector3(0, -0.5, -1))
	_ring(2.6, 0.07, brass)
	_ring(2.3, 0.025, brass)
	for i in 12:
		var a := TAU * i / 12.0
		Tex.box(self, Vector3(0.05, 0.012, 0.32), brass, Vector3(cos(a) * 2.95, 0.002, sin(a) * 2.95), Vector3(0, 90 - rad_to_deg(a), 0))
	for i in 3:
		Tex.box(self, Vector3(34, 0.22 * (i + 1), 0.6), stone, Vector3(0, 0.11 * (i + 1), -4.9 - i * 0.6))
	Tex.box(self, Vector3(40, 0.88, 8), tile, Vector3(0, 0.44, -10.4))
	_oven(brick, stone, brass)
	for side: float in [-1.0, 1.0]:
		Tex.box(self, Vector3(12, 3.4, 0.8), brick, Vector3(side * 10.6, 2.5, -10.5))
		Tex.box(self, Vector3(12.4, 0.35, 1.1), stone, Vector3(side * 10.6, 4.35, -10.5))
		for i in 6:
			Tex.box(self, Vector3(1.0, 0.7, 0.8), stone, Vector3(side * (5.4 + i * 2.1), 4.85, -10.5))
		for i in 3:
			_column(Vector3(side * (4.6 + i * 3.4), 0.66, -6.9), stone, 2.2 if i == 2 and side > 0 else 4.4)
		_brazier(Vector3(side * 3.1, 0, -3.6), dark)
		_brazier(Vector3(side * 7.6, 0, -3.6), dark)
		for i in 3:
			_monk(Vector3(side * (6.2 + i * 1.1 + (2.3 if i > 1 else 0.0)), 0.88, -8.0 - 0.4 * (i % 2)))
		# Hanging banners with crossed sword and bread.
		var banner := Tex.mat("cloth", Color("8e1d24"), 0.95)
		Tex.box(self, Vector3(1.3, 2.5, 0.05), banner, Vector3(side * 6.3, 3.0, -10.05))
		Tex.box(self, Vector3(1.3, 0.1, 0.08), brass, Vector3(side * 6.3, 1.8, -10.03))
		Tex.box(self, Vector3(0.09, 1.3, 0.04), Tex.mat("smooth", Color("d8dee8"), 0.4), Vector3(side * 6.3, 3.05, -10.0), Vector3(0, 0, 40))
		Tex.add(self, Tex.ball(0.16, 0.6, 0.05), Tex.mat("stone", Color("e79a45")), Vector3(side * 6.3, 3.05, -9.97), Vector3(0, 0, -40))
	_lights()
	var embers := Tex.particles(Color(1.0, 0.55, 0.15), 0.05, true)
	embers.amount = 50
	embers.lifetime = 6.0
	embers.preprocess = 6.0
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(9, 0.2, 3)
	embers.position = Vector3(0, 0.3, -4)
	embers.direction = Vector3(0.3, 1, 0)
	embers.gravity = Vector3(0.1, 0.15, 0)
	embers.initial_velocity_min = 0.2
	embers.initial_velocity_max = 0.7
	add_child(embers)


func _process(delta: float) -> void:
	time += delta
	for i in flames.size():
		var base: float = flames[i].get_meta("energy")
		flames[i].light_energy = base * (0.88 + 0.1 * sin(time * 11.0 + i * 2.0) + 0.08 * sin(time * 23.0 + i))
	for i in monks.size():
		monks[i].rotation.z = sin(time * 0.9 + i) * 0.03


func _sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("0a0d24")
	sky_mat.sky_horizon_color = Color("51336b")
	sky_mat.ground_horizon_color = Color("51336b")
	sky_mat.ground_bottom_color = Color("120c1c")
	sky_mat.sun_angle_max = 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7a7fb0")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color("3a2a55")
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var moon := Tex.glow(Color("f3ecd0"))
	moon.disable_fog = true
	Tex.add(self, Tex.ball(5, 5, 5, 28), moon, Vector3(-17, 25, -75))
	var rock := Tex.glow(Color("1c1733"))
	rock.disable_fog = true
	for i in 13:
		var h := 11.0 + 7.0 * absf(sin(i * 2.4))
		Tex.add(self, Tex.loft([[0, 12, 5], [h * 0.55, 5.5, 3], [h, 0.4, 0.4]], 7), rock, Vector3(-66 + i * 11, -2, -62 - (i % 3) * 4))
	var star := Tex.glow(Color("cfd6ff"))
	star.disable_fog = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.mesh = QuadMesh.new()
	stars.instance_count = 160
	for i in stars.instance_count:
		var s := rng.randf_range(0.08, 0.26)
		stars.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3(rng.randf_range(-70, 70), rng.randf_range(14, 50), -80)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = stars
	node.material_override = star
	add_child(node)


func _ring(radius: float, width: float, material: Material) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - width
	torus.outer_radius = radius + width
	torus.rings = 64
	Tex.add(self, torus, material).scale.y = 0.1


func _oven(brick: Material, stone: Material, brass: Material) -> void:
	var z := -9.2
	for side: float in [-1.0, 1.0]:
		Tex.box(self, Vector3(1.6, 3.0, 2.0), brick, Vector3(side * 2.4, 2.38, z))
		Tex.box(self, Vector3(1.9, 0.4, 2.3), stone, Vector3(side * 2.4, 1.05, z))
	Tex.box(self, Vector3(6.4, 1.3, 2.0), brick, Vector3(0, 4.5, z))
	Tex.box(self, Vector3(7.0, 0.35, 2.5), stone, Vector3(0, 5.25, z))
	Tex.add(self, Tex.loft([[0, 2.0, 1.0], [1.2, 1.3, 0.8], [3.4, 1.0, 0.7]], 8, 0.6), brick, Vector3(0, 5.4, z))
	for i in 13:
		var a := PI * i / 12.0
		Tex.box(self, Vector3(0.5, 0.36, 0.35), stone, Vector3(cos(a) * 1.72, 2.2 + sin(a) * 1.6, z + 1.05), Vector3(0, 0, rad_to_deg(a)))
	# Glowing mouth.
	Tex.box(self, Vector3(3.3, 3.2, 0.1), Tex.glow(Color("ff5a12")), Vector3(0, 2.3, z - 0.3))
	Tex.box(self, Vector3(3.4, 0.25, 1.4), Tex.mat("stone", Color("2a1a16")), Vector3(0, 0.98, z + 0.4))
	_fire(Vector3(0, 1.1, z + 0.2), Vector3(1.3, 0.1, 0.2), 60, 0.9, 2.4)
	for i in 5:
		var loaf := Tex.add(self, Tex.ball(0.13, 0.36, 0.12), Tex.mat("stone", Color("e79a45")), Vector3(-1.1 + i * 0.55, 1.2, z + 0.85), Vector3(0, 0, 80 + i * 6))
		loaf.scale = Vector3.ONE * 0.95
	# Crest: crossed sword and bread.
	Tex.add(self, Tex.loft([[0, 0.62, 0.62], [0.1, 0.62, 0.62]], 24), brass, Vector3(0, 4.62, z + 1.0), Vector3(90, 0, 0))
	Tex.box(self, Vector3(0.1, 1.5, 0.06), Tex.mat("smooth", Color("e4eaf4"), 0.3, 0.4), Vector3(0, 4.62, z + 1.16), Vector3(0, 0, 45))
	Tex.add(self, Tex.ball(0.17, 0.65, 0.08), Tex.mat("stone", Color("e79a45")), Vector3(0, 4.62, z + 1.18), Vector3(0, 0, -45))
	_light(Vector3(0, 2.2, z + 2.6), Color("ff7a2e"), 5.0, 11.0)


func _column(pos: Vector3, material: Material, h: float) -> void:
	Tex.box(self, Vector3(1.1, 0.35, 1.1), material, pos + Vector3(0, 0.15, 0))
	var rings := [[0.3, 0.42, 0.42], [0.45, 0.36, 0.36], [h - 0.4, 0.31, 0.31], [h, 0.4, 0.4]]
	Tex.add(self, Tex.loft(rings, 12), material, pos)
	if h > 3.0:
		Tex.box(self, Vector3(1.05, 0.3, 1.05), material, pos + Vector3(0, h + 0.1, 0))
	else:
		Tex.add(self, Tex.loft(rings, 12), material, pos + Vector3(1.6, -0.3, 1.0), Vector3(0, 30, 88))


func _brazier(pos: Vector3, material: Material) -> void:
	Tex.add(self, Tex.loft([[0, 0.3, 0.3], [0.1, 0.26, 0.26], [0.2, 0.09, 0.09], [0.85, 0.08, 0.08], [1.0, 0.24, 0.24], [1.2, 0.38, 0.38], [1.24, 0.36, 0.36]], 10), material, pos)
	_fire(pos + Vector3(0, 1.25, 0), Vector3(0.18, 0.02, 0.18), 26, 0.5, 1.3)
	_light(pos + Vector3(0, 1.8, 0.3), Color("ff9a45"), 2.4, 6.5)


func _monk(pos: Vector3) -> void:
	var robe := Tex.mat("cloth", Color("3b2a3f"), 1.0)
	var monk := Node3D.new()
	monk.position = pos
	add_child(monk)
	monks.append(monk)
	Tex.add(monk, Tex.loft([[0, 0.36, 0.32], [0.5, 0.28, 0.24], [1.1, 0.27, 0.2], [1.38, 0.24, 0.17], [1.48, 0.12, 0.12]], 10), robe)
	Tex.add(monk, Tex.loft([[1.42, 0.13, 0.13], [1.55, 0.16, 0.17], [1.72, 0.14, 0.15], [1.86, 0.03, 0.03, -0.04]], 10), robe)
	Tex.add(monk, Tex.ball(0.1, 0.11, 0.05), Tex.glow(Color("0b0710")), Vector3(0, 1.6, 0.14))
	for sx: float in [-1.0, 1.0]:
		Tex.add(monk, Tex.ball(0.016, 0.01, 0.01, 6), Tex.glow(Color("ffb02e"), 1.6), Vector3(sx * 0.04, 1.62, 0.19))


func _fire(pos: Vector3, extents: Vector3, amount: int, size: float, rise: float) -> void:
	var p := Tex.particles(Color.WHITE, size, true)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.75, 0.3, 0.55), Color(1, 0.32, 0.06, 0.45), Color(0.4, 0.04, 0.0, 0.0)])
	p.color_ramp = ramp
	p.amount = amount
	p.lifetime = 0.8
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = rise * 0.6
	p.initial_velocity_max = rise
	p.scale_amount_min = 0.6
	p.position = pos
	add_child(p)


func _light(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.set_meta("energy", energy)
	add_child(light)
	flames.append(light)


func _lights() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, 32, 0)
	key.light_color = Color("ffe2c2")
	key.light_energy = 1.05
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 24.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 200, 0)
	rim.light_color = Color("6f8dff")
	rim.light_energy = 0.9
	add_child(rim)
