extends Node3D
## Segmented low-poly body posed with two-bone IK.
## Pose space: +Z forward, +X the fighter's LEFT, +Y up.

const Tex := preload("res://kombat/tex.gd")
const UPPER_ARM := 0.29
const FOREARM := 0.27
const THIGH := 0.44
const SHIN := 0.42
const PIVOT := Vector3(0, 0.95, 0)
const PARTS := ["hips", "belly", "chest", "head", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
	"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
const TRAIL_LENGTH := 26

var body := Node3D.new()
var parts := {}
var bread: Node3D
var cloth: Array[Node3D] = []
var trail_mesh := ImmediateMesh.new()
var trail_points: Array[Vector3] = []
var debris := {}


func _init(skin: String) -> void:
	add_child(body)
	for part: String in PARTS:
		parts[part] = Node3D.new()
		body.add_child(parts[part])
	if skin == "jackson":
		_build_jackson()
	else:
		_build_dummy()
	var trail := MeshInstance3D.new()
	trail.mesh = trail_mesh
	trail.top_level = true
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	trail.material_override = m
	add_child(trail)


func apply(p: Dictionary) -> void:
	var body_basis := _euler(p.body)
	body.transform = Transform3D(body_basis, PIVOT + p.root - body_basis * PIVOT)
	var hips := _euler(p.hips)
	var chest := _euler(p.chest)
	var belly := hips.slerp(chest, 0.5)
	var h: Vector3 = PIVOT + p.hip
	var waist := h + hips * Vector3(0, 0.08, 0)
	var c := waist + belly * Vector3(0, 0.14, 0)
	parts.hips.transform = Transform3D(hips, h)
	parts.belly.transform = Transform3D(belly, waist)
	parts.chest.transform = Transform3D(chest, c)
	parts.head.transform = Transform3D(_euler(p.head), c + chest * Vector3(0, 0.34, 0))
	for side: Array in [["_l", 1.0, p.lh, p.sword, p.lf, p.lfr], ["_r", -1.0, p.rh, p.bread, p.rf, p.rfr]]:
		var s: String = side[0]
		var sx: float = side[1]
		var hand := _limb("arm" + s, "fore" + s, c + chest * Vector3(0.2 * sx, 0.27, 0), side[2],
			UPPER_ARM, FOREARM, chest * Vector3(0.7 * sx, -0.9, -0.5))
		var y: Vector3 = side[3].normalized() if side[3].length() > 0.05 else Vector3.UP
		var reach: Vector3 = -parts["fore" + s].basis.y
		var x := reach - y * reach.dot(y)
		x = x.normalized() if x.length() > 0.05 else y.cross(Vector3.RIGHT).normalized()
		parts["hand" + s].transform = Transform3D(Basis(x, y, x.cross(y)), hand - parts["fore" + s].basis.y * 0.03)
		var foot := _euler(side[5])
		var toe := Basis(Vector3.UP, deg_to_rad(side[5].y)) * Vector3(0, 0.25, 1)
		var ankle := _limb("thigh" + s, "shin" + s, h + hips * Vector3(0.1 * sx, -0.03, 0), side[4], THIGH, SHIN, toe)
		parts["foot" + s].transform = Transform3D(foot, ankle)


func _limb(upper: String, lower: String, a: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := target - a
	var dist := clampf(d.length(), 0.08, (l1 + l2) * 0.998)
	var dir := d.normalized()
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var mid := a + dir * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	var end := a + dir * dist
	parts[upper].transform = Transform3D(_basis_y(a - mid, pole), a)
	parts[lower].transform = Transform3D(_basis_y(mid - end, pole), mid)
	return end


static func _basis_y(up: Vector3, hint: Vector3) -> Basis:
	var y := up.normalized()
	var z := hint - y * hint.dot(y)
	z = z.normalized() if z.length() > 0.01 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z)


static func _euler(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * PI / 180.0)


## Cloth lags behind movement. forward_speed is in m/s along the facing direction.
func sway(forward_speed: float, time: float) -> void:
	for i in cloth.size():
		var target := clampf(forward_speed * 9.0, -45.0, 60.0) + sin(time * 3.0 + i) * 4.0
		cloth[i].rotation_degrees.x = lerpf(cloth[i].rotation_degrees.x, target, 0.15)


func record_trail(weapon: String) -> void:
	var hand: Node3D = parts["hand_l" if weapon == "sword" else "hand_r"]
	var length := Vector2(0.3, 1.0) if weapon == "sword" else Vector2(0.05, 0.42)
	trail_points.append(hand.global_transform * Vector3(0, length.x, 0))
	trail_points.append(hand.global_transform * Vector3(0, length.y, 0))


func draw_trail(color: Color, active: bool) -> void:
	while trail_points.size() > TRAIL_LENGTH * 2:
		trail_points.pop_front()
		trail_points.pop_front()
	if not active:
		for i in mini(6, trail_points.size()):
			trail_points.pop_front()
	trail_mesh.clear_surfaces()
	if trail_points.size() < 4:
		return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in trail_points.size():
		var fade := float(i) / trail_points.size()
		trail_mesh.surface_set_color(Color(color, fade * fade * (0.75 if i % 2 else 0.15)))
		trail_mesh.surface_add_vertex(trail_points[i])
	trail_mesh.surface_end()


## Fatality: every body part becomes loose debris.
func fall_apart(push: float) -> void:
	for part: String in PARTS:
		var node: Node3D = parts[part]
		var high := node.global_position.y
		debris[node] = [
			Vector3(push * randf_range(0.3, 1.3), high * randf_range(1.2, 2.6), randf_range(-1.2, 1.2)),
			Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7))]


func tick_debris(dt: float) -> void:
	for node: Node3D in debris:
		var v: Vector3 = debris[node][0]
		var spin: Vector3 = debris[node][1]
		v.y -= 12.0 * dt
		node.global_position += v * dt
		if node.global_position.y < 0.1:
			node.global_position.y = 0.1
			v = Vector3(v.x * 0.6, -v.y * 0.35 if v.y < -1.0 else 0.0, v.z * 0.6)
			spin *= 0.55
		if spin.length() > 0.05:
			node.global_rotate(spin.normalized(), spin.length() * dt)
		debris[node] = [v, spin]


# --- Bodies -----------------------------------------------------------------

func _build_limbs(sleeve: Material, forearm: Material, glove: Material, pants: Material, boots: Material, bulk: float) -> void:
	for s: String in ["_l", "_r"]:
		Tex.add(parts["arm" + s], Tex.loft([[-0.31, 0.035, 0.037], [-0.26, 0.045, 0.047], [-0.16, 0.056 * bulk, 0.062 * bulk],
			[-0.06, 0.062 * bulk, 0.066 * bulk], [0.02, 0.068 * bulk, 0.07 * bulk], [0.065, 0.035, 0.04]]), sleeve)
		Tex.add(parts["fore" + s], Tex.loft([[-0.27, 0.032, 0.034], [-0.2, 0.038, 0.04], [-0.09, 0.052 * bulk, 0.054 * bulk],
			[-0.02, 0.044, 0.046], [0.03, 0.03, 0.03]]), forearm)
		Tex.add(parts["hand" + s], Tex.loft([[-0.055, 0.035, 0.03], [-0.03, 0.05, 0.042], [0.03, 0.05, 0.042], [0.055, 0.035, 0.03]], 8, 0.7), glove)
		Tex.add(parts["thigh" + s], Tex.loft([[-0.47, 0.05, 0.05], [-0.4, 0.062, 0.066], [-0.25, 0.08 * bulk, 0.088 * bulk],
			[-0.08, 0.094 * bulk, 0.1 * bulk], [0.03, 0.085, 0.09], [0.07, 0.04, 0.05]]), pants)
		Tex.add(parts["shin" + s], Tex.loft([[-0.42, 0.042, 0.048], [-0.32, 0.046, 0.05], [-0.16, 0.062, 0.07, -0.014],
			[-0.05, 0.058, 0.062], [0.03, 0.045, 0.045]]), boots)
		Tex.add(parts["foot" + s], Tex.loft([[-0.09, 0.05, 0.135, 0.055], [-0.065, 0.053, 0.14, 0.055], [-0.03, 0.05, 0.115, 0.035],
			[0.01, 0.045, 0.062, 0.0], [0.05, 0.042, 0.048, 0.0]], 12, 0.8), boots)


func _build_jackson() -> void:
	var skin := Tex.mat("smooth", Color("d99a6c"), 0.6)
	var coat := Tex.mat("cloth", Color("30343f"), 0.8)
	var red := Tex.mat("cloth", Color("c4232b"), 0.75)
	var leather := Tex.mat("stone", Color("5b3a22"), 0.6)
	var pants := Tex.mat("cloth", Color("454a5c"), 0.9)
	var gold := Tex.mat("smooth", Color("e8b447"), 0.3, 0.6)
	var steel := Tex.mat("smooth", Color("c3ccd8"), 0.25, 0.6)
	var hair := Tex.mat("cloth", Color("2b1a12"), 0.7)
	var white := Tex.mat("smooth", Color("f4f1ea"), 0.4)
	var black := Tex.mat("smooth", Color("15110f"), 0.4)
	_build_limbs(skin, leather, leather, pants, leather, 1.12)

	Tex.add(parts.hips, Tex.loft([[-0.13, 0.09, 0.08], [-0.07, 0.155, 0.115], [0.03, 0.16, 0.115], [0.1, 0.14, 0.1]], 12, 0.85), pants)
	Tex.add(parts.hips, Tex.loft([[0.03, 0.166, 0.122], [0.095, 0.16, 0.118]], 12, 0.85), leather)
	Tex.box(parts.hips, Vector3(0.08, 0.07, 0.03), gold, Vector3(0, 0.063, 0.12))
	Tex.add(parts.belly, Tex.loft([[-0.03, 0.135, 0.095], [0.06, 0.13, 0.092], [0.16, 0.15, 0.1]], 12, 0.85), red)
	Tex.add(parts.chest, Tex.loft([[-0.04, 0.15, 0.105], [0.06, 0.18, 0.125], [0.17, 0.205, 0.135, 0.005], [0.26, 0.19, 0.115],
		[0.32, 0.11, 0.08], [0.35, 0.06, 0.06]], 14, 0.85), coat)
	# Open coat front, lapels and the number 4 on chest and back.
	Tex.add(parts.chest, Tex.loft([[-0.03, 0.06, 0.05, 0.07], [0.12, 0.085, 0.05, 0.095], [0.24, 0.07, 0.04, 0.085], [0.31, 0.035, 0.03, 0.055]], 10, 0.8), red)
	for sx: float in [-1.0, 1.0]:
		Tex.box(parts.chest, Vector3(0.035, 0.3, 0.02), gold, Vector3(0.088 * sx, 0.12, 0.133), Vector3(-3, 12 * sx, 9 * sx))
	for back: bool in [false, true]:
		var four := TextMesh.new()
		four.text = "4"
		four.font_size = 32 if back else 18
		four.depth = 0.015
		Tex.add(parts.chest, four, gold if not back else white, Vector3(0, 0.13, -0.135 if back else 0.147), Vector3(0, 180 if back else 0, 0))
	# Steel pauldron marks the sword arm.
	Tex.add(parts.chest, Tex.ball(0.1, 0.085, 0.105), steel, Vector3(0.22, 0.285, 0), Vector3(0, 0, -20))
	Tex.add(parts.chest, Tex.ball(0.088, 0.06, 0.112), gold, Vector3(0.232, 0.255, 0), Vector3(0, 0, -20))
	Tex.add(parts.chest, Tex.loft([[0, 0.022, 0.022], [0.12, 0.002, 0.002]], 6), steel, Vector3(0.25, 0.35, 0), Vector3(0, 0, -30))
	Tex.add(parts.chest, Tex.ball(0.078, 0.06, 0.082), coat, Vector3(-0.205, 0.285, 0), Vector3(0, 0, 20))
	for s: String in ["_l", "_r"]:
		Tex.add(parts["fore" + s], Tex.loft([[-0.25, 0.044, 0.046], [-0.235, 0.046, 0.048]]), gold)
		Tex.add(parts["fore" + s], Tex.loft([[-0.09, 0.062, 0.064], [-0.07, 0.062, 0.064]]), gold)
		Tex.add(parts["shin" + s], Tex.ball(0.052, 0.07, 0.035), steel, Vector3(0, 0.0, 0.055))
		Tex.add(parts["shin" + s], Tex.loft([[-0.09, 0.07, 0.076, -0.01], [-0.06, 0.07, 0.074, -0.008]]), gold)

	var head: Node3D = parts.head
	Tex.add(head, Tex.loft([[-0.06, 0.066, 0.066], [0.09, 0.058, 0.06]]), skin)
	Tex.add(head, Tex.loft([[0.025, 0.035, 0.035, 0.05], [0.05, 0.058, 0.075, 0.022], [0.1, 0.077, 0.095, 0.012], [0.17, 0.086, 0.106, 0.004],
		[0.235, 0.086, 0.106], [0.285, 0.066, 0.082], [0.31, 0.025, 0.035]], 14, 0.9), skin)
	Tex.add(head, Tex.loft([[0.018, 0.028, 0.026, 0.072], [0.045, 0.04, 0.03, 0.078], [0.062, 0.024, 0.02, 0.092]], 8), hair) # goatee
	Tex.add(head, Tex.loft([[0.125, 0.018, 0.02, 0.112], [0.145, 0.015, 0.018, 0.112], [0.19, 0.008, 0.01, 0.103]], 6), skin) # nose
	Tex.box(head, Vector3(0.05, 0.008, 0.01), black, Vector3(0, 0.085, 0.105))
	for sx: float in [-1.0, 1.0]:
		Tex.add(head, Tex.ball(0.017, 0.011, 0.01), white, Vector3(0.036 * sx, 0.172, 0.1))
		Tex.add(head, Tex.ball(0.007, 0.009, 0.006), black, Vector3(0.034 * sx, 0.172, 0.109))
		Tex.box(head, Vector3(0.046, 0.012, 0.016), hair, Vector3(0.037 * sx, 0.194, 0.104), Vector3(0, 12 * sx, 14 * sx))
		Tex.add(head, Tex.ball(0.012, 0.028, 0.02), skin, Vector3(0.088 * sx, 0.165, -0.005))
	Tex.add(head, Tex.loft([[0.1, 0.07, 0.05, -0.06], [0.2, 0.092, 0.09, -0.024], [0.27, 0.082, 0.1, -0.01], [0.325, 0.045, 0.055, -0.015]], 12), hair)
	for i in 11:
		var a := lerpf(-2.6, 2.6, i / 10.0)
		Tex.add(head, Tex.loft([[0, 0.036, 0.036], [0.11 + 0.03 * (i % 3), 0.002, 0.002]], 5), hair,
			Vector3(sin(a) * 0.05, 0.27, -cos(a) * 0.05 - 0.01), Vector3(-cos(a) * 42, 0, -sin(a) * 42))
	Tex.add(head, Tex.loft([[0.208, 0.095, 0.115], [0.245, 0.092, 0.112]], 14, 0.9), red)
	for sx: float in [-1.0, 1.0]:
		var tail := Node3D.new()
		tail.position = Vector3(0.02 * sx, 0.225, -0.11)
		head.add_child(tail)
		Tex.box(tail, Vector3(0.03, 0.26, 0.008), red, Vector3(0.02 * sx, -0.12, -0.03), Vector3(14, 0, 8 * sx))
		cloth.append(tail)
	# Coat tails and front sash.
	for panel: Array in [[0.075, -0.115, 0.42], [-0.075, -0.115, 0.42], [0.0, 0.125, 0.34]]:
		var flap := Node3D.new()
		flap.position = Vector3(panel[0], 0.05, panel[1])
		parts.hips.add_child(flap)
		var front: bool = panel[1] > 0.0
		Tex.box(flap, Vector3(0.1 if front else 0.145, panel[2], 0.012), red if front else coat, Vector3(0, -panel[2] / 2, 0))
		Tex.box(flap, Vector3(0.1 if front else 0.145, 0.02, 0.016), gold, Vector3(0, -panel[2] + 0.02, 0))
		cloth.append(flap)

	# Sword: left hand.
	var hand: Node3D = parts.hand_l
	Tex.add(hand, Tex.loft([[-0.13, 0.016, 0.016], [0.08, 0.016, 0.016]], 8), leather)
	Tex.add(hand, Tex.ball(0.028, 0.028, 0.028), gold, Vector3(0, -0.14, 0))
	Tex.add(hand, Tex.loft([[0.075, 0.085, 0.02], [0.09, 0.1, 0.026], [0.105, 0.085, 0.02]], 8), gold)
	var blade := Tex.mat("smooth", Color("e6eefb"), 0.18, 0.5)
	blade.emission_enabled = true
	blade.emission = Color("33506e")
	blade.emission_energy_multiplier = 0.5
	Tex.add(hand, Tex.loft([[0.1, 0.034, 0.011], [0.5, 0.038, 0.01], [0.84, 0.044, 0.008], [0.93, 0.03, 0.006], [1.02, 0.001, 0.001]], 4), blade)
	Tex.box(hand, Vector3(0.012, 0.6, 0.022), gold, Vector3(0, 0.42, 0))
	# Banh mi: right hand.
	bread = make_bread()
	parts.hand_r.add_child(bread)


static func make_bread() -> Node3D:
	var root := Node3D.new()
	var crust := Tex.mat("stone", Color("e79a45"), 0.65)
	var pale := Tex.mat("smooth", Color("ffe3a6"), 0.9)
	Tex.add(root, Tex.loft([[-0.17, 0.012, 0.012], [-0.15, 0.036, 0.034], [-0.08, 0.06, 0.054], [0.12, 0.072, 0.064],
		[0.32, 0.06, 0.054], [0.4, 0.036, 0.034], [0.43, 0.012, 0.012]], 12), crust)
	for i in 4:
		Tex.add(root, Tex.ball(0.013, 0.05, 0.012, 6), pale, Vector3(-0.004, -0.03 + i * 0.1, 0.057), Vector3(0, 0, 35))
		Tex.add(root, Tex.ball(0.013, 0.05, 0.012, 6), pale, Vector3(0.004, -0.03 + i * 0.1, -0.057), Vector3(0, 0, -35))
	# Fillings along the cut.
	Tex.add(root, Tex.loft([[-0.12, 0.01, 0.012, 0, 0.05], [0.0, 0.02, 0.02, 0, 0.062], [0.26, 0.02, 0.02, 0, 0.062], [0.36, 0.01, 0.012, 0, 0.045]], 6), pale)
	for i in 8:
		Tex.add(root, Tex.ball(0.018, 0.034, 0.02, 6), Tex.mat("smooth", Color("55b530"), 0.8), Vector3(0.074, -0.06 + i * 0.05, 0.014 * (-1) ** i), Vector3(0, i * 40, 20))
		Tex.box(root, Vector3(0.014, 0.055, 0.012), Tex.mat("smooth", Color("ff7a1c") if i % 2 else Color("c65a55"), 0.7),
			Vector3(0.082, -0.05 + i * 0.048, -0.012 * (-1) ** i), Vector3(20 * (-1) ** i, 0, 12))
	return root


func _build_dummy() -> void:
	var sack := Tex.mat("burlap", Color("d9b57c"), 1.0)
	var patch := Tex.mat("burlap", Color("a9793f"), 1.0)
	var rope := Tex.mat("cloth", Color("6e4a26"), 1.0)
	var red := Tex.mat("cloth", Color("cc2f2a"), 0.9)
	var white := Tex.mat("cloth", Color("f3ead6"), 0.9)
	var black := Tex.mat("cloth", Color("1d1712"), 0.9)
	var straw := Tex.mat("smooth", Color("f0ce55"), 1.0)
	_build_limbs(sack, sack, patch, sack, sack, 1.2)
	Tex.add(parts.hips, Tex.loft([[-0.13, 0.1, 0.09], [-0.06, 0.165, 0.125], [0.04, 0.165, 0.125], [0.1, 0.145, 0.11]], 12, 0.9), patch)
	Tex.add(parts.hips, Tex.loft([[0.06, 0.168, 0.13], [0.1, 0.165, 0.128]], 12, 0.9), rope)
	Tex.add(parts.belly, Tex.loft([[-0.03, 0.145, 0.11], [0.06, 0.16, 0.125], [0.16, 0.16, 0.12]], 12, 0.9), sack)
	Tex.add(parts.chest, Tex.loft([[-0.04, 0.16, 0.12], [0.08, 0.19, 0.14], [0.19, 0.205, 0.14], [0.28, 0.18, 0.11], [0.34, 0.07, 0.07]], 14, 0.9), sack)
	for i in 4:
		for back: float in [-1.0, 1.0]:
			var r := 0.115 - i * 0.03
			Tex.add(parts.chest, Tex.loft([[0, r, r], [0.008, r, r]], 18), red if i % 2 == 0 else white,
				Vector3(0, 0.12, back * (0.134 + i * 0.004)), Vector3(90 * back, 0, 0))
	for s: String in ["_l", "_r"]:
		for band: Array in [["fore", -0.25, 0.042], ["arm", -0.28, 0.054], ["shin", -0.38, 0.056], ["thigh", -0.42, 0.074]]:
			Tex.add(parts[band[0] + s], Tex.loft([[band[1], band[2], band[2]], [band[1] + 0.035, band[2], band[2]]]), rope)
		for i in 5:
			Tex.add(parts["hand" + s], Tex.loft([[0, 0.006, 0.006], [0.12, 0.002, 0.002]], 4), straw, Vector3(0.03, 0, 0), Vector3(i * 24 - 48, 0, -90 + i * 13 - 26))
	var head: Node3D = parts.head
	Tex.add(head, Tex.loft([[-0.05, 0.07, 0.07], [0.04, 0.07, 0.072], [0.1, 0.1, 0.108], [0.2, 0.115, 0.12], [0.28, 0.09, 0.095], [0.32, 0.04, 0.04]], 14), sack)
	Tex.add(head, Tex.loft([[0.0, 0.08, 0.08], [0.035, 0.08, 0.082]], 12), rope)
	for sx: float in [-1.0, 1.0]:
		for tilt: float in [-45.0, 45.0]:
			Tex.box(head, Vector3(0.014, 0.062, 0.012), black, Vector3(0.045 * sx, 0.2, 0.112), Vector3(0, 14 * sx, tilt))
	Tex.box(head, Vector3(0.1, 0.01, 0.01), black, Vector3(0, 0.115, 0.108))
	for i in 5:
		Tex.box(head, Vector3(0.008, 0.032, 0.012), black, Vector3(-0.04 + i * 0.02, 0.115, 0.109))
	for i in 9:
		Tex.add(head, Tex.loft([[0, 0.009, 0.009], [0.15, 0.002, 0.002]], 4), straw, Vector3(0, 0.3, 0), Vector3(cos(i * 0.7) * 38, 0, sin(i * 0.7) * 38))
