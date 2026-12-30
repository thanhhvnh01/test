extends Node2D
## Debug overlay (F3): the boxes the rules really use, and the state of both fighters.

const PX := 36.0
const HURT := Color("4aa8ff")
const HIT := Color("ff3a3a")
const SHOT := Color("ffb03a")

var arena: Node


func _ready() -> void:
	z_index = 100


func _process(_delta: float) -> void:
	visible = arena.debug_on
	queue_redraw()


func _draw() -> void:
	for f: Node2D in [arena.p1, arena.dummy]:
		if f.can_be_hit():
			_box(f.hurtbox(), HURT)
		if f.move_phase() == "active" and f.move.ac > 0:
			_box(f.hitbox(), HIT)
		_text(f)
	if arena.shot:
		_box(arena.shot_box(), SHOT)


func _box(area: Rect2, color: Color) -> void:
	var r := Rect2(area.position.x * PX, -area.end.y * PX, area.size.x * PX, area.size.y * PX)
	draw_rect(r, Color(color, 0.25))
	draw_rect(r, color, false)


func _text(f: Node2D) -> void:
	var lines := [f.state, "%d/%d" % [f.t, f.duration], "combo %d" % f.combo]
	if f.state == "attack":
		lines[0] = "%s %s" % [f.move_id, f.move_phase()]
	# Each text runs away from the foe, so the two never overlap.
	var left: bool = f.pos.x < f.foe.pos.x
	var align := HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT
	# Drawn at a third of the size: the camera enlarges it back to sharp letters.
	draw_set_transform(Vector2(f.pos.x * PX, -(f.pos.y + 2.75) * PX), 0.0, Vector2.ONE / 3.0)
	for i in lines.size():
		var at := Vector2(-300 if left else 0, i * 20)
		draw_string_outline(arena.hud.font, at, lines[i], align, 300, 18, 6, Color("1a0508"))
		draw_string(arena.hud.font, at, lines[i], align, 300, 18)
	draw_set_transform(Vector2.ZERO)
