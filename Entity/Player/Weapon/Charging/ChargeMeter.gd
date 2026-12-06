extends Node2D

var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()

func _draw() -> void:
	var tint := Color("#ffdf75") if progress >= 1.0 else Color("#a4d5fa")
	draw_rect(Rect2(-15, -3, 30, 6), Color("#172033"))
	draw_rect(Rect2(-14, -2, 28, 4), Color("#596277"), false, 1.0)
	draw_rect(Rect2(-13, -1, floorf(26 * progress), 2), tint)
	if progress >= 1.0:
		draw_rect(Rect2(-18, -1, 2, 2), tint)
		draw_rect(Rect2(16, -1, 2, 2), tint)
