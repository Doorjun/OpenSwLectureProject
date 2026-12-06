extends RefCounted

const Module = preload("res://Dungeon/Modules/DungeonModule.gd")
const Room = preload("res://Dungeon/Modules/Room.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")

func read_scene(scene: PackedScene, is_room: bool) -> Dictionary:
	if scene == null:
		return {"error": "An empty module scene was registered."}
	var module := scene.instantiate()
	if not module is Module:
		module.free()
		return {"error": "Module root must use DungeonModule or Room."}
	if is_room and not module is Room:
		module.free()
		return {"error": "Room scene roots must use Room.gd."}
	var result := describe(module, is_room)
	if is_room and not result.has("error"):
		result.room_type = module.room_type
	module.free()
	if result.has("error"):
		result.error = "%s: %s" % [scene.resource_path, result.error]
	else:
		result.scene = scene
	return result

func describe(module: Node2D, is_room: bool) -> Dictionary:
	var error: String = module.validate(1)
	if not error.is_empty():
		return {"error": error}
	if not module.has_node("Connections") or module.get_node("Connections").transform != Transform2D.IDENTITY:
		return {"error": "Connections must have identity transform; Cell is module-local."}
	if not module.find_children("*", "PhysicsBody2D", true, false).is_empty():
		return {"error": "Use authored TileMapLayer collisions; separate physics bodies need a dedicated validator."}
	var ports: Array = []
	var gates: Array = []
	for point in module.get_node("Connections").get_children():
		if not point is Module.PointScript:
			continue
		var gate: TileMapLayer = module.gate_for(point.name)
		if gate == null or gate in gates or not gate.enabled or not gate.collision_enabled:
			return {"error": "Each ConnectionPort needs a distinct, enabled, collidable Gate TileMapLayer."}
		ports.append(point.port_data())
		gates.append(gate)
	if ports.is_empty() or (not is_room and ports.size() not in [1, 2]):
		return {"error": "Room needs ports; corridors need exactly one or two ports."}
	var walkable := floor_cells(module, gates)
	var all_openings := {}
	for index in range(ports.size()):
		var port: Dictionary = ports[index]
		var expected := Alignment.opening(port)
		var gate: TileMapLayer = gates[index]
		var actual := {}
		for cell in gate.get_used_cells():
			if not blocking(gate, cell):
				return {"error": "Gate contains a tile without solid collision."}
			actual[module.module_cell(gate, cell)] = true
		if actual.size() != expected.size():
			return {"error": "Gate must cover exactly the port width."}
		for cell in expected:
			if not actual.has(cell):
				return {"error": "Gate cells differ from ConnectionPort cells. Gate transform never changes placement."}
			if not walkable.has(cell):
				return {"error": "Port width contains a permanent wall, collision, or missing floor."}
			all_openings[cell] = true
	var anchor: Vector2i = ports[0].cell
	if is_room:
		if not module.has_node("PlayerSpawn"):
			return {"error": "Room needs PlayerSpawn."}
		anchor = Vector2i((module.relative_transform(module.get_node("PlayerSpawn")).origin / 16.0).floor())
	var reachable := flood(walkable, anchor)
	for cell in all_openings:
		if not reachable.has(cell):
			return {"error": "Port is disconnected from the module interior/spawn."}
	# Unregistered holes may not lead into the void.
	for cell in walkable:
		for normal in Alignment.NORMALS:
			if not module.bounds.has_point(cell + normal) and not all_openings.has(cell):
				return {"error": "An unregistered opening reaches outside Bounds."}
	return {"bounds": module.bounds, "ports": ports, "anchor": anchor, "walkable": walkable}

static func blocking(layer: TileMapLayer, cell: Vector2i) -> bool:
	if not layer.collision_enabled:
		return false
	var data := layer.get_cell_tile_data(cell)
	if data == null:
		return true
	for index in range(layer.tile_set.get_physics_layers_count()):
		if layer.tile_set.get_physics_layer_collision_layer(index) != 0 and data.get_collision_polygons_count(index) > 0:
			return true
	return false

static func floor_cells(module: Node2D, ignored_layers: Array = []) -> Dictionary:
	var floors := {}
	var walls := {}
	for layer in module.tile_layers():
		if layer in ignored_layers or not layer.enabled or layer.is_in_group(&"dungeon_decoration") or layer is Room.SpawnLayer:
			continue
		for cell in layer.get_used_cells():
			var module_cell: Vector2i = module.module_cell(layer, cell)
			if module.is_floor(layer) and layer.get_cell_tile_data(cell) != null:
				floors[module_cell] = true
			if blocking(layer, cell):
				walls[module_cell] = true
	for cell in walls:
		floors.erase(cell)
	return floors

static func flood(walkable: Dictionary, start: Vector2i) -> Dictionary:
	if not walkable.has(start):
		return {}
	var parents := {start: start}
	var queue: Array[Vector2i] = [start]
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for direction in Alignment.NORMALS:
			var next: Vector2i = cell + direction
			if walkable.has(next) and not parents.has(next):
				parents[next] = cell
				queue.append(next)
	return parents
