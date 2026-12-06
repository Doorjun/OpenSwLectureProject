extends RefCounted

const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")

func validate(result: Dictionary) -> String:
	var rooms: Array = result.rooms
	var corridors: Array = result.corridors
	var plan: Dictionary = result.plan
	if rooms.is_empty() or plan.edges.size() != rooms.size() - 1 or corridors.size() != plan.edges.size() + plan.caps.size():
		return "Expected exactly one two-port corridor per room-tree edge, plus one-port end caps."
	if rooms[0].position != Vector2.ZERO:
		return "Start room must be at the origin."
	if result.links.size() != plan.edges.size() * 2 + plan.caps.size():
		return "Unexpected link count."
	var occupied: Array = []
	var walkable := {}
	for module in rooms + corridors:
		if module.transform.x != Vector2.RIGHT or module.transform.y != Vector2.DOWN or module.position.snapped(Vector2(16, 16)) != module.position:
			return "Module was rotated, scaled or moved off the tile grid."
		var origin := Vector2i(module.position / 16)
		var rect := Rect2i(origin + module.bounds.position, module.bounds.size)
		if not Alignment.fits(rect, occupied): return "Module Bounds overlap: " + String(module.name)
		occupied.append(rect)
		for cell in Catalog.floor_cells(module): walkable[cell + origin] = true
	var used := {}
	for link in result.links:
		if (link.a in rooms) == (link.b in rooms): return "Links must join a room and a corridor."
		var a: Dictionary = link.a.get_node("Connections/" + String(link.a_port)).port_data()
		var b: Dictionary = link.b.get_node("Connections/" + String(link.b_port)).port_data()
		if not Alignment.aligned(Vector2i(link.a.position / 16), a, Vector2i(link.b.position / 16), b):
			return "Full-width port alignment failed."
		for endpoint in [[link.a, a], [link.b, b]]:
			var key := str(endpoint[0].get_instance_id()) + ":" + String(endpoint[1].id)
			if used.has(key): return "A port has multiple connections."
			used[key] = true
			for cell in Alignment.opening(endpoint[1]):
				if not walkable.has(Vector2i(endpoint[0].position / 16) + cell): return "Connected port has missing floor or permanent collision."
	for index in range(corridors.size()):
		var module = corridors[index]
		var required := 2 if index < plan.edges.size() else 1
		if module.doors.size() != required or module.opened_directions.size() != required:
			return "Connector/end cap has incorrect port count."
	for module in rooms + corridors:
		for point in module.get_node("Connections").get_children():
			if not point is Catalog.Module.PointScript: continue
			var connected: bool = used.has(str(module.get_instance_id()) + ":" + String(point.name))
			var gate: TileMapLayer = module.gate_for(point.name)
			if gate == null or gate.enabled == connected: return "Gate state disagrees with port connection."
	var start := Vector2i((rooms[0].get_node("PlayerSpawn").position / 16).floor())
	var reachable := Catalog.flood(walkable, start)
	for room in rooms:
		var spawn := Vector2i(((room.position + room.get_node("PlayerSpawn").position) / 16).floor())
		if not reachable.has(spawn): return "Room spawn is unreachable: " + String(room.name)
	for link in result.links:
		for endpoint in [[link.a, link.a_port], [link.b, link.b_port]]:
			var port: Dictionary = endpoint[0].get_node("Connections/" + String(endpoint[1])).port_data()
			for cell in Alignment.opening(port):
				if not reachable.has(Vector2i(endpoint[0].position / 16) + cell): return "Port is not connected to the starting room."
	return ""
