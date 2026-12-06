@tool
extends Node2D

const DoorData = preload("res://Dungeon/Modules/RoomDoor.gd")
const PointScript = preload("res://Dungeon/Modules/ConnectionPoint.gd")

@export var module_type: StringName = &"corridor"
@export var floor_layers: Array[NodePath] = [NodePath("Ground")]

# Legacy serialized data remains readable; visual nodes take precedence.
var _legacy_bounds := Rect2i(0, 0, 43, 29)
var _legacy_doors: Array[DoorData] = []
@export_storage var bounds: Rect2i:
	get:
		return $Bounds.cell_rect() if has_node("Bounds") else _legacy_bounds
	set(value):
		_legacy_bounds = value
@export_storage var doors: Array[DoorData]:
	get:
		var result: Array[DoorData] = []
		if not has_node("Connections"):
			return _legacy_doors
		for point in $Connections.get_children():
			if point is PointScript:
				var door := DoorData.new()
				door.direction = point.direction
				door.cell = Vector2i((relative_transform(point).origin / 16.0).floor())
				door.depth = point.depth
				door.max_width = point.width
				result.append(door)
		return result
	set(value):
		_legacy_doors = value

var opened_directions: Array[int] = []

func relative_transform(node: Node2D) -> Transform2D:
	var result := node.transform
	var parent := node.get_parent()
	while parent != self and parent != null:
		if parent is Node2D:
			result = parent.transform * result
		parent = parent.get_parent()
	return result

func tile_layers() -> Array[TileMapLayer]:
	var result: Array[TileMapLayer] = []
	for node in find_children("*", "TileMapLayer", true, false):
		result.append(node)
	return result

func is_floor(layer: TileMapLayer) -> bool:
	return get_path_to(layer) in floor_layers

func module_cell(layer: TileMapLayer, cell: Vector2i) -> Vector2i:
	return Vector2i(((relative_transform(layer) * layer.map_to_local(cell)) / 16.0).floor())

func get_door(direction: int) -> Resource:
	for door in doors:
		if door.direction == direction:
			return door
	return null

func connection_point(direction: int) -> Node2D:
	if has_node("Connections"):
		for point in $Connections.get_children():
			if point is PointScript and point.direction == direction:
				return point
	return null

func validate(width: int) -> String:
	var rectangle := bounds
	if rectangle.size.x < 1 or rectangle.size.y < 1 or floor_layers.is_empty():
		return "Module needs a positive Bounds rectangle and floor layers."
	if transform.x != Vector2.RIGHT or transform.y != Vector2.DOWN:
		return "Module roots must use unit scale and zero rotation."
	if has_node("Bounds"):
		var pixel_rect: Rect2 = $Bounds.rect
		if ($Bounds.position + pixel_rect.position).snapped(Vector2(16, 16)) != $Bounds.position + pixel_rect.position or pixel_rect.size.snapped(Vector2(16, 16)) != pixel_rect.size:
			return "Bounds must be snapped to the 16 px tile grid using the editor handles."
		if $Bounds.transform.x != Vector2.RIGHT or $Bounds.transform.y != Vector2.DOWN:
			return "Bounds must not be rotated or scaled."
	var seen := {}
	for door in doors:
		if door == null or door.direction < 0 or door.direction > 3 or seen.has(door.direction):
			return "Connections must have unique cardinal directions."
		seen[door.direction] = true
		if width > door.max_width or not rectangle.has_point(door.cell) or rectangle.has_point(door.cell + door.outward()):
			return "Connection must be on its outward boundary and support the requested width."
		var point := connection_point(door.direction)
		if point != null:
			var point_transform := relative_transform(point)
			if point_transform.x != Vector2.RIGHT or point_transform.y != Vector2.DOWN or (point_transform.origin - Vector2(8, 8)).snapped(Vector2(16, 16)) != point_transform.origin - Vector2(8, 8):
				return "ConnectionPoint must be at a tile center, with zero rotation and unit scale."
		var tangent := Vector2i(absi(door.outward().y), absi(door.outward().x))
		for index in range(door.max_width):
			var edge: Vector2i = door.cell + tangent * (index - door.max_width / 2)
			if not rectangle.has_point(edge) or not rectangle.has_point(edge - door.outward() * door.depth):
				return "Connection opening exceeds Bounds."
	for path in floor_layers:
		if not get_node_or_null(path) is TileMapLayer:
			return "A registered floor layer is missing."
	for layer in tile_layers():
		if layer.is_in_group(&"dungeon_decoration"):
			if is_floor(layer) or layer.collision_enabled or layer.navigation_enabled:
				return "Dungeon decoration layers cannot provide floor, collision, or navigation: %s." % get_path_to(layer)
			continue
		var local := relative_transform(layer)
		if layer.tile_set == null or layer.tile_set.tile_size != Vector2i(16, 16) or local.x != Vector2.RIGHT or local.y != Vector2.DOWN or local.origin.snapped(Vector2(16, 16)) != local.origin:
			return "TileMapLayers must be unscaled, unrotated and aligned to the 16 px grid: %s." % get_path_to(layer)
		for cell in layer.get_used_cells():
			if not rectangle.has_point(module_cell(layer, cell)):
				return "Module tiles extend outside Bounds."
	return ""

# Runtime changes only Gate.enabled. Authored tile data is immutable.
func gate_for(port_id: StringName) -> TileMapLayer:
	var point := get_node_or_null(NodePath("Connections/" + String(port_id)))
	return point.get_node_or_null(point.gate_path) as TileMapLayer if point is PointScript else null

func set_gate_open(port_id: StringName, opened: bool) -> void:
	var gate := gate_for(port_id)
	if gate != null:
		gate.enabled = not opened
	var point = get_node(NodePath("Connections/" + String(port_id)))
	if opened and not point.direction in opened_directions:
		opened_directions.append(point.direction)
	elif not opened:
		opened_directions.erase(point.direction)

# Compatibility entry point for existing authored scenes, without wall carving.
func open_door(direction: int, _width: int, _palette: Resource = null) -> void:
	var point := connection_point(direction)
	if point != null:
		set_gate_open(point.name, true)
