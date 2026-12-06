extends RefCounted

# This is the only runtime scene-placement layer. It never paints tiles.
func assemble(plan: Dictionary, room_definitions: Array, corridor_definitions: Array) -> Dictionary:
	var world := Node2D.new()
	world.name = "GeneratedDungeon"
	world.y_sort_enabled = true
	var rooms: Array = []
	var corridors: Array = []
	var links: Array = []
	for placement in plan.rooms:
		rooms.append(place(world, room_definitions[placement.definition].scene, placement.origin, "Room_%02d" % rooms.size()))
	for edge in plan.edges:
		var corridor := place(world, corridor_definitions[edge.corridor.definition].scene, edge.corridor.origin, "Corridor_%02d" % corridors.size())
		corridors.append(corridor)
		connect_ports(rooms[edge.from], edge.from_port, corridor, edge.corridor.entry, links)
		connect_ports(corridor, edge.corridor.exit, rooms[edge.to], edge.to_port, links)
	for cap in plan.get("caps", []):
		var corridor := place(world, corridor_definitions[cap.definition].scene, cap.origin, "EndCap_%02d" % corridors.size())
		corridors.append(corridor)
		connect_ports(rooms[cap.room], cap.room_port, corridor, cap.entry, links)
	return {"world": world, "rooms": rooms, "corridors": corridors, "links": links, "plan": plan}

func place(parent: Node, scene: PackedScene, origin: Vector2i, name: String) -> Node2D:
	var module := scene.instantiate() as Node2D
	module.name = name
	module.position = Vector2(origin * 16)
	parent.add_child(module)
	return module

func connect_ports(a: Node2D, a_id: StringName, b: Node2D, b_id: StringName, links: Array) -> void:
	a.set_gate_open(a_id, true)
	b.set_gate_open(b_id, true)
	links.append({"a": a, "a_port": a_id, "b": b, "b_port": b_id})
