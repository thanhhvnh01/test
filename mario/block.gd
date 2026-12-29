@tool
extends StaticBody2D
## Solid rectangle; origin is the top-left corner.

@export var size := Vector2(64, 64):
	set(value):
		size = value
		_update()
@export var color := Color("9c5a2e"):
	set(value):
		color = value
		_update()
@export var top_color := Color("5cb83c"):
	set(value):
		top_color = value
		_update()


func _ready() -> void:
	_update()


func _update() -> void:
	if not is_node_ready():
		return
	var shape := RectangleShape2D.new()
	shape.size = size
	$CollisionShape2D.shape = shape
	$CollisionShape2D.position = size / 2.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color)
	draw_rect(Rect2(0, 0, size.x, 14), top_color)
