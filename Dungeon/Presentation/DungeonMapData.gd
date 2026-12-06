extends RefCounted

const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const CELL_SIZE := Alignment.TILE_SIZE

# The room array index is the room ID for the lifetime of this dungeon.
var room_rects: Array[Rect2i] = []
var corridor_paths: Array[PackedVector2Array] = []
var corridors_by_room: Array[PackedInt32Array] = []
var room_by_cell: Dictionary[Vector2i, int] = {}

var visited_rooms: Dictionary[int, bool] = {}
var revealed_corridors: Dictionary[int, bool] = {}
var current_room := -1
var player_position := Vector2.ZERO
var discovered_bounds := Rect2()

func _init(result: Dictionary) -> void:
	for room in result.rooms:
		var origin := Vector2i(room.position / CELL_SIZE)
		var bounds := Rect2i(origin + room.bounds.position, room.bounds.size)
		var id := room_rects.size()
		room_rects.append(bounds)
		corridors_by_room.append(PackedInt32Array())
		for y in range(bounds.position.y, bounds.end.y):
			for x in range(bounds.position.x, bounds.end.x):
				room_by_cell[Vector2i(x, y)] = id

	# The assembler orders corridors by plan edge, then by end cap.
	for index in range(result.corridors.size()):
		var corridor = result.corridors[index]
		if index < result.plan.edges.size():
			var edge: Dictionary = result.plan.edges[index]
			corridor_paths.append(_corridor_path(corridor, edge.corridor.entry, edge.corridor.exit))
			corridors_by_room[edge.from].append(index)
			corridors_by_room[edge.to].append(index)
		else:
			var cap: Dictionary = result.plan.caps[index - result.plan.edges.size()]
			corridor_paths.append(_corridor_path(corridor, cap.entry, &""))
			corridors_by_room[cap.room].append(index)

	discovered_bounds = Rect2(room_rects[0])
	_reveal_room(0)

func update_player(local_position: Vector2) -> void:
	player_position = local_position / CELL_SIZE
	var cell := Vector2i(player_position.floor())
	current_room = room_by_cell.get(cell, -1)
	if current_room != -1 and not visited_rooms.has(current_room):
		_reveal_room(current_room)

func _reveal_room(room_id: int) -> void:
	visited_rooms[room_id] = true
	discovered_bounds = discovered_bounds.merge(Rect2(room_rects[room_id]))
	for corridor_id in corridors_by_room[room_id]:
		if revealed_corridors.has(corridor_id):
			continue
		revealed_corridors[corridor_id] = true
		for point in corridor_paths[corridor_id]:
			discovered_bounds = discovered_bounds.expand(point)

func _corridor_path(corridor: Node2D, entry_id: StringName, exit_id: StringName) -> PackedVector2Array:
	var floor_cells := Catalog.floor_cells(corridor)
	var entry: Dictionary = corridor.get_node("Connections/" + String(entry_id)).port_data()
	var entry_normal: Vector2i = Alignment.NORMALS[entry.direction]
	var origin := Vector2i(corridor.position / CELL_SIZE)
	var exit_normal := Vector2i.ZERO
	var path: Array[Vector2i] = [entry.cell]
	if exit_id == &"":
		var next: Vector2i = entry.cell - entry_normal
		while floor_cells.has(next):
			path.append(next)
			next -= entry_normal
	else:
		var exit: Dictionary = corridor.get_node("Connections/" + String(exit_id)).port_data()
		exit_normal = Alignment.NORMALS[exit.direction]
		path = _connector_path(floor_cells, entry.cell, exit.cell, entry_normal)

	var centerline := PackedVector2Array()
	for cell in path:
		centerline.append(Vector2(origin + cell) + Vector2(0.5, 0.5))
	# Extend the line from the tile center to the seam at each connected room.
	centerline.insert(0, centerline[0] + Vector2(entry_normal) * 0.5)
	if exit_normal != Vector2i.ZERO:
		centerline.append(centerline[-1] + Vector2(exit_normal) * 0.5)
	return centerline

func _connector_path(floor_cells: Dictionary, start: Vector2i, end: Vector2i, normal: Vector2i) -> Array[Vector2i]:
	# Prefer the straight or right-angle centerline defined by the two authored ports.
	var corner := Vector2i(start.x, end.y) if normal.x == 0 else Vector2i(end.x, start.y)
	var path: Array[Vector2i] = [start]
	var cell := start
	for target in [corner, end]:
		var offset: Vector2i = target - cell
		var step := offset.sign()
		while cell != target:
			cell += step
			path.append(cell)
	for point in path:
		if not floor_cells.has(point):
			# Authored routes with additional bends can still follow their real floor.
			var parents := Catalog.flood(floor_cells, start)
			path.clear()
			cell = end
			while cell != start:
				path.append(cell)
				cell = parents[cell]
			path.append(start)
			path.reverse()
			break
	return path
