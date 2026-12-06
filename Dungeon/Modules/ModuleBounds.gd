@tool
extends Node2D

@export var rect: Rect2 = Rect2(0, 0, 688, 464):
	set(value):
		rect = value
		queue_redraw()

func cell_rect() -> Rect2i:
	return Rect2i(Vector2i(((position + rect.position) / 16.0).round()), Vector2i((rect.size / 16.0).round()))

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(rect, Color(0.2, 0.85, 1.0, 0.05), true)
		draw_rect(rect, Color(0.2, 0.85, 1.0, 0.9), false, 1.5)
