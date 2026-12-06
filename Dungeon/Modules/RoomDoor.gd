extends Resource

@export_enum("North", "East", "South", "West") var direction: int = 0
@export var cell: Vector2i = Vector2i.ZERO
@export_range(1, 16, 1) var depth: int = 4
@export_range(2, 15, 1) var max_width: int = 7

func outward() -> Vector2i:
	return [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][direction]
