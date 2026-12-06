extends RefCounted
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
var failures := 0
var steps := 0
var seam_steps := 0
var closed_gates := 0
var end_caps := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run(tree: SceneTree, result: Dictionary, existing_player: Node2D = null) -> Dictionary:
	var modules: Array = result.rooms + result.corridors
	var occupied: Array = []
	var walkable := {}
	for module in modules:
		var origin := Vector2i(module.position / 16)
		var rect := Rect2i(origin + module.bounds.position, module.bounds.size)
		check(Alignment.fits(rect, occupied), "Modules overlap")
		occupied.append(rect)
		var original = load(module.scene_file_path).instantiate()
		for layer in module.tile_layers():
			var source: TileMapLayer = original.get_node(module.get_path_to(layer))
			# Flush inherited TileMap overrides before comparing serialized data.
			source.update_internals()
			check(source.tile_map_data == layer.tile_map_data and source.transform == layer.transform, "Runtime changed authored geometry: %s/%s data=%s transform=%s / %s" % [module.name, layer.name, source.tile_map_data == layer.tile_map_data, source.transform, layer.transform])
		original.free()
		for cell in Catalog.floor_cells(module): walkable[cell + origin] = true
	for link in result.links:
		var a: Dictionary = link.a.get_node("Connections/" + String(link.a_port)).port_data()
		var b: Dictionary = link.b.get_node("Connections/" + String(link.b_port)).port_data()
		check(Alignment.aligned(Vector2i(link.a.position / 16), a, Vector2i(link.b.position / 16), b), "Port seam mismatch")
		for cell in Alignment.opening(a):
			var world_cell: Vector2i = cell + Vector2i(link.a.position / 16)
			check(walkable.has(world_cell) and walkable.has(world_cell + Alignment.NORMALS[a.direction]), "Blocked width or missing floor at seam")
	var player = existing_player
	if player == null:
		player = load("res://Entity/Player/Player.tscn").instantiate()
		result.world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	var start := Vector2i((result.rooms[0].get_node("PlayerSpawn").position / 16).floor())
	var parents := Catalog.flood(walkable, start)
	for room in result.rooms:
		var target := Vector2i(((room.position + room.get_node("PlayerSpawn").position) / 16).floor())
		check(parents.has(target), "Unreachable room")
		if not parents.has(target): continue
		var path: Array[Vector2i] = [target]
		while path.back() != start: path.append(parents[path.back()])
		path.reverse()
		player.position = Vector2(start * 16) + Vector2(8, 11)
		for index in range(1, path.size()):
			var hit = player.move_and_collide(Vector2((path[index] - path[index - 1]) * 16))
			steps += 1
			check(hit == null, "CharacterBody2D hit an obstruction at " + str(path[index]))
		check(player.position.distance_to(Vector2(target * 16) + Vector2(8, 11)) < 0.1, "Player failed to reach destination")
	# Sweep the actual player shape across every lane of both sides of every seam.
	for link in result.links:
		var port: Dictionary = link.a.get_node("Connections/" + String(link.a_port)).port_data()
		for cell in Alignment.opening(port):
			var world_cell: Vector2i = Vector2i(link.a.position / 16) + cell
			player.position = Vector2(world_cell * 16) + Vector2(8, 11)
			var motion := Vector2(Alignment.NORMALS[port.direction] * 16)
			check(player.move_and_collide(motion) == null, "Forward seam lane blocked")
			check(player.move_and_collide(-motion) == null, "Reverse seam lane blocked")
			seam_steps += 2
	for module in modules:
		for point in module.get_node("Connections").get_children():
			var gate: TileMapLayer = module.gate_for(point.name)
			if not gate.enabled: continue
			var normal: Vector2i = Alignment.NORMALS[point.direction]
			var inside: Vector2i = Vector2i(module.position / 16) + point.cell - normal
			player.position = Vector2(inside * 16) + Vector2(8, 11)
			check(player.move_and_collide(Vector2(normal * 32)) != null, "Unused Gate did not block the player")
			closed_gates += 1
	for module in result.corridors:
		if module.doors.size() != 1: continue
		var cells := Catalog.floor_cells(module)
		var entry: Vector2i = module.doors[0].cell
		var target: Vector2i = entry
		for cell in cells:
			if cell.distance_squared_to(entry) > target.distance_squared_to(entry): target = cell
		var world_target: Vector2i = Vector2i(module.position / 16) + target
		check(parents.has(world_target), "End cap interior is disconnected")
		if not parents.has(world_target): continue
		var path: Array[Vector2i] = [world_target]
		while path.back() != start: path.append(parents[path.back()])
		path.reverse()
		player.position = Vector2(start * 16) + Vector2(8, 11)
		for index in range(1, path.size()):
			check(player.move_and_collide(Vector2((path[index] - path[index - 1]) * 16)) == null, "End cap interior blocked")
			steps += 1
		check(player.move_and_collide(-Vector2(Alignment.NORMALS[module.doors[0].direction] * 32)) != null, "End cap terminal wall did not block movement")
		end_caps += 1
	if existing_player == null:
		player.queue_free()
		await tree.process_frame
	return {"failures": failures, "steps": steps, "seams": seam_steps, "closed_gates": closed_gates, "end_caps": end_caps}

