extends RefCounted

const TILE_SIZE := 16
const NORMALS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

static func opening(port: Dictionary) -> Array[Vector2i]:
	var normal: Vector2i = NORMALS[port.direction]
	var tangent := Vector2i(absi(normal.y), absi(normal.x))
	var cells: Array[Vector2i] = []
	for offset in range(port.width):
		cells.append(port.cell + tangent * (offset - port.width / 2))
	return cells

static func compatible(a: Dictionary, b: Dictionary) -> bool:
	return a.width == b.width and a.direction == (b.direction + 2) % 4

static func attach_origin(origin: Vector2i, from: Dictionary, to: Dictionary) -> Vector2i:
	return origin + from.cell + NORMALS[from.direction] - to.cell

static func aligned(a_origin: Vector2i, a: Dictionary, b_origin: Vector2i, b: Dictionary) -> bool:
	if not compatible(a, b):
		return false
	var a_cells := opening(a)
	var b_cells := opening(b)
	for index in range(a.width):
		if a_origin + a_cells[index] + NORMALS[a.direction] != b_origin + b_cells[index]:
			return false
	return true

# A single atomic room -> corridor -> room proposal. No Gate or Node transforms.
static func propose(parent_origin: Vector2i, parent_port: Dictionary, corridor: Dictionary,
		entry_id: StringName, room: Dictionary, room_port_id: StringName, occupied: Array) -> Dictionary:
	if corridor.ports.size() != 2:
		return {"error": "A room connector needs exactly two ports."}
	var entry := find_port(corridor, entry_id)
	var room_port := find_port(room, room_port_id)
	if entry.is_empty() or room_port.is_empty() or not compatible(parent_port, entry):
		return {"error": "Corridor entry direction/width is incompatible."}
	var exit_port: Dictionary = corridor.ports[1] if corridor.ports[0].id == entry_id else corridor.ports[0]
	if not compatible(exit_port, room_port):
		return {"error": "Room entry direction/width is incompatible."}
	var corridor_origin := attach_origin(parent_origin, parent_port, entry)
	var room_origin := attach_origin(corridor_origin, exit_port, room_port)
	var corridor_rect := placed_bounds(corridor, corridor_origin)
	var room_rect := placed_bounds(room, room_origin)
	if corridor_rect.intersects(room_rect) or not fits(corridor_rect, occupied) or not fits(room_rect, occupied):
		return {"error": "Proposed room or corridor overlaps occupied Bounds."}
	if not aligned(parent_origin, parent_port, corridor_origin, entry) or not aligned(corridor_origin, exit_port, room_origin, room_port):
		return {"error": "The full width of the port seam is not aligned."}
	return {"room_origin": room_origin, "room_rect": room_rect, "room_port": room_port.id,
		"corridor_origin": corridor_origin, "corridor_rect": corridor_rect, "entry": entry.id, "exit": exit_port.id}

static func find_port(definition: Dictionary, id: StringName) -> Dictionary:
	for port in definition.ports:
		if port.id == id:
			return port
	return {}

static func placed_bounds(definition: Dictionary, origin: Vector2i) -> Rect2i:
	return Rect2i(origin + definition.bounds.position, definition.bounds.size)

static func fits(rect: Rect2i, occupied: Array) -> bool:
	for other in occupied:
		if rect.intersects(other):
			return false
	return true
