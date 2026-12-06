@tool
extends Marker2D

const TILE_SIZE: int = 16
const CELL_CENTER := Vector2(8, 8)
var snapping: bool = false

## Obstacle reference only. Its transform is never used for module placement.
@export var gate_path: NodePath = NodePath("Gate")

func port_data() -> Dictionary:
	return {"id": StringName(name), "cell": cell, "direction": direction, "width": width}

## Tile coordinate relative to Connections. This is the saved position.
@export var cell: Vector2i:
	get:
		return pixel_to_cell(position)
	set(value):
		position = Vector2(value * TILE_SIZE) + CELL_CENTER
		queue_redraw()

@export_enum("North", "East", "South", "West") var direction: int = 0:
	set(value):
		direction = posmod(value, 4)
		queue_redraw()
@export_range(2, 15, 1) var width: int = 3:
	set(value):
		width = maxi(2, value)
		queue_redraw()
@export_range(0, 16, 1) var depth: int = 0:
	set(value):
		depth = maxi(0, value)
		queue_redraw()

func _init() -> void:
	position = CELL_CENTER
	set_notify_local_transform(true)

func _enter_tree() -> void:
	snap_position()

func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and not snapping:
		snap_position()

func snap_position() -> void:
	snapping = true
	var snapped_position := Vector2(pixel_to_cell(position) * TILE_SIZE) + CELL_CENTER
	if position != snapped_position:
		position = snapped_position
	snapping = false
	queue_redraw()

static func pixel_to_cell(pixel: Vector2) -> Vector2i:
	return Vector2i(((pixel - CELL_CENTER) / float(TILE_SIZE)).round())

func _validate_property(property: Dictionary) -> void:
	# Keep old position data readable, but save/edit the integer Cell instead.
	if property.name == "position":
		property.usage &= ~(PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_STORAGE)

func outward() -> Vector2i:
	return [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][direction]

func tangent() -> Vector2:
	var normal := outward()
	return Vector2(absi(normal.y), absi(normal.x))

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_rect(Rect2(-CELL_CENTER, Vector2.ONE * TILE_SIZE), Color(0.2, 1.0, 0.9, 0.9), false, 1.0)
	var normal := Vector2(outward())
	var side := tangent()
	var first := -side * (floori(width / 2.0) * 16.0) - Vector2(8, 8)
	var last := first + Vector2(16, 16) + side * (width - 1) * 16.0
	var opening := Rect2(first, last - first).expand(first - normal * depth * 16.0).expand(last - normal * depth * 16.0)
	draw_rect(opening, Color(1.0, 0.65, 0.15, 0.15))
	draw_rect(opening, Color(1.0, 0.65, 0.15, 0.9), false, 1.0)
	draw_line(Vector2.ZERO, normal * 32.0, Color.YELLOW, 2.0)
	draw_line(normal * 32.0, normal * 23.0 + side * 6.0, Color.YELLOW, 2.0)
	draw_line(normal * 32.0, normal * 23.0 - side * 6.0, Color.YELLOW, 2.0)
