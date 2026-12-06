extends RefCounted

const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
var search_limit := 20000
var attempts := 0
var backtracks := 0
var rng := RandomNumberGenerator.new()

# Metadata only. Each recursive step accepts one room -> corridor -> room pair.
func generate(count: int, room_definitions: Array, seed_value: int, corridor_definitions: Array, width: int = 3) -> Dictionary:
	attempts = 0
	backtracks = 0
	rng.seed = seed_value
	if count < 2 or room_definitions.size() < 2 or corridor_definitions.is_empty():
		return {"error": "Register a start room, candidate rooms and two-port corridors."}
	var rooms: Array = [{"definition": 0, "origin": Vector2i.ZERO, "used": []}]
	var edges: Array = []
	var occupied: Array = [Alignment.placed_bounds(room_definitions[0], Vector2i.ZERO)]
	if not expand(count, room_definitions, corridor_definitions, width, rooms, edges, occupied):
		return {"error": "No valid room-corridor-room layout after %d proposals (budget %d)." % [attempts, search_limit]}
	var caps := add_end_caps(room_definitions, corridor_definitions, width, rooms, occupied)
	return {"rooms": rooms, "edges": edges, "caps": caps, "seed": seed_value}

func add_end_caps(room_defs: Array, corridor_defs: Array, width: int, rooms: Array, occupied: Array) -> Array:
	var caps: Array = []
	for room_index in range(rooms.size()):
		var room: Dictionary = rooms[room_index]
		for port in room_defs[room.definition].ports:
			if port.id in room.used or port.width != width: continue
			var candidates := indices(corridor_defs.size())
			shuffle(candidates)
			for index in candidates:
				var definition: Dictionary = corridor_defs[index]
				if definition.ports.size() != 1: continue
				var entry: Dictionary = definition.ports[0]
				if not Alignment.compatible(port, entry): continue
				var origin := Alignment.attach_origin(room.origin, port, entry)
				var rect := Alignment.placed_bounds(definition, origin)
				if not Alignment.fits(rect, occupied): continue
				caps.append({"room": room_index, "room_port": port.id, "definition": index, "origin": origin, "entry": entry.id})
				occupied.append(rect)
				break
	return caps

func expand(count: int, room_defs: Array, corridor_defs: Array, width: int, rooms: Array, edges: Array, occupied: Array) -> bool:
	if rooms.size() == count:
		return true
	var boss_indices: Array = []
	var regular_indices: Array = []
	for index in range(1, room_defs.size()):
		if room_defs[index].get("room_type", &"normal") == &"boss":
			boss_indices.append(index)
		else:
			regular_indices.append(index)
	var candidates := boss_indices if not boss_indices.is_empty() and rooms.size() == count - 1 else regular_indices
	var frontier: Array = []
	for index in range(rooms.size()):
		for port in room_defs[rooms[index].definition].ports:
			if not port.id in rooms[index].used and port.width == width:
				frontier.append({"room": index, "port": port})
	shuffle(frontier)
	for socket in frontier:
		var corridor_indices := indices(corridor_defs.size())
		shuffle(corridor_indices)
		for corridor_index in corridor_indices:
			var corridor: Dictionary = corridor_defs[corridor_index]
			if corridor.ports.size() != 2:
				continue
			for entry in corridor.ports:
				if not Alignment.compatible(socket.port, entry): continue
				var room_indices := candidates.duplicate()
				shuffle(room_indices)
				for room_index in room_indices:
					var ports: Array = room_defs[room_index].ports.duplicate()
					shuffle(ports)
					for room_port in ports:
						if attempts >= search_limit: return false
						attempts += 1
						var parent: Dictionary = rooms[socket.room]
						var next := Alignment.propose(parent.origin, socket.port, corridor, entry.id, room_defs[room_index], room_port.id, occupied)
						if next.has("error"): continue
						parent.used.append(socket.port.id)
						edges.append({"from": socket.room, "to": rooms.size(), "from_port": socket.port.id, "to_port": room_port.id,
							"corridor": {"definition": corridor_index, "origin": next.corridor_origin, "entry": next.entry, "exit": next.exit}})
						rooms.append({"definition": room_index, "origin": next.room_origin, "used": [room_port.id]})
						occupied.append(next.corridor_rect)
						occupied.append(next.room_rect)
						if expand(count, room_defs, corridor_defs, width, rooms, edges, occupied): return true
						occupied.pop_back()
						occupied.pop_back()
						rooms.pop_back()
						edges.pop_back()
						parent.used.erase(socket.port.id)
						backtracks += 1
	return false

func indices(size: int, start: int = 0) -> Array:
	var result: Array = []
	for index in range(start, size): result.append(index)
	return result

func shuffle(values: Array) -> void:
	for index in range(values.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var swap = values[index]
		values[index] = values[other]
		values[other] = swap
