extends Node2D
## "Lo Banh Co": moonlit temple courtyard with a giant bread oven, in pixel layers.

const ART := "res://kombat/art/"

var layers := []   # [node, how much it follows the camera]
var glows: Array[Sprite2D] = []
var time := 0.0


func _ready() -> void:
	_layer("sky", 34.0, 0.85)
	var temple := _layer("temple", -24.0, 0.35)
	# Cooler, darker backdrop so the fighters stand out.
	temple.get_child(0).modulate = Color(0.6, 0.58, 0.74)
	_fire(temple, Vector2(0, -62), Vector2(22, 3), 40, 46.0)
	_glow(temple, Vector2(0, -80), 2.6)
	var ground := _layer("floor", 236.0, 0.0)
	ground.get_child(0).modulate = Color(0.86, 0.84, 0.95)
	for x: float in [-250, -112, 112, 250]:
		var brazier := Sprite2D.new()
		brazier.texture = load(ART + "brazier.png")
		brazier.position = Vector2(x, -36)
		ground.add_child(brazier)
		_glow(ground, Vector2(x, -54), 1.0)
		_fire(ground, Vector2(x, -51), Vector2(7, 1), 18, 26.0)


func _layer(id: String, bottom: float, follow: float) -> Node2D:
	var node := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.texture = load(ART + id + ".png")
	sprite.position.y = bottom - sprite.texture.get_height() / 2.0
	node.add_child(sprite)
	add_child(node)
	layers.append([node, follow])
	return node


## Call after the camera moved.
func scroll(camera_x: float) -> void:
	for layer: Array in layers:
		layer[0].position.x = roundf(camera_x * layer[1])


func _process(delta: float) -> void:
	time += delta
	for i in glows.size():
		# Stepped flicker keeps the hand-animated feel.
		glows[i].modulate.a = 0.75 + 0.25 * sin(floorf(time * 9.0) * 2.3 + i * 1.7)


func _glow(parent: Node2D, at: Vector2, size: float) -> void:
	var glow := Sprite2D.new()
	glow.texture = load(ART + "glow.png")
	glow.position = at
	glow.scale = Vector2.ONE * size
	glow.material = CanvasItemMaterial.new()
	glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	parent.add_child(glow)
	glows.append(glow)


func _fire(parent: Node2D, at: Vector2, extents: Vector2, amount: int, rise: float) -> void:
	var p := CPUParticles2D.new()
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.8])
	ramp.colors = PackedColorArray([Color("fff0a8"), Color("ffb035"), Color("ee5a1a"), Color("8a2018")])
	p.color_ramp = ramp
	p.amount = amount
	p.lifetime = 0.7
	p.preprocess = 1.0
	p.fixed_fps = 15
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = Vector2.UP
	p.spread = 10.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = rise * 0.5
	p.initial_velocity_max = rise
	p.scale_amount_min = 1.0
	p.scale_amount_max = 4.0
	p.position = at
	parent.add_child(p)
