extends SceneTree
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const Generator = preload("res://Dungeon/Generation/DungeonGenerator.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	var catalog := Catalog.new()
	var rooms: Array = []
	var corridors: Array = []
	for name in ["StartRoom", "CombatRoom", "OffsetRoom"]:
		rooms.append(catalog.read_scene(load("res://Dungeon/Authored/Rooms/%s.tscn" % name), true))
	for name in ["StraightHorizontal", "StraightVertical", "CornerNorthEast", "CornerEastSouth", "CornerSouthWest", "CornerWestNorth"]:
		corridors.append(catalog.read_scene(load("res://Dungeon/Authored/Corridors/%s.tscn" % name), false))
	for definition in rooms + corridors:
		if definition.has("error"):
			push_error(definition.error)
			quit(1)
			return
	var generator := Generator.new()
	for seed_value in range(100):
		var first := generator.generate(16, rooms, seed_value, corridors)
		check(first == generator.generate(16, rooms, seed_value, corridors), "Seed replay mismatch")
		if first.has("error"):
			check(false, first.error)
			continue
		var occupied: Array = []
		check(first.rooms[0].origin == Vector2i.ZERO and first.edges.size() == 15, "Invalid start/tree")
		for placement in first.rooms:
			var rect := Alignment.placed_bounds(rooms[placement.definition], placement.origin)
			check(Alignment.fits(rect, occupied), "Overlapping rooms")
			occupied.append(rect)
		for edge in first.edges:
			var rect := Alignment.placed_bounds(corridors[edge.corridor.definition], edge.corridor.origin)
			check(Alignment.fits(rect, occupied), "Overlapping corridor")
			occupied.append(rect)
	var start: Dictionary = rooms[0].duplicate()
	start.ports = start.ports.filter(func(p): return p.id == &"East")
	var trap: Dictionary = rooms[0].duplicate()
	trap.ports = trap.ports.filter(func(p): return p.id == &"West")
	var backtracked := false
	for seed_value in range(20):
		check(not generator.generate(4, [start, trap, rooms[1]], seed_value, corridors).has("error"), "Alternate combination search failed")
		backtracked = backtracked or generator.backtracks > 0
	check(backtracked, "Backtracking was not exercised")
	check(generator.generate(3, [start, trap], 0, corridors).has("error"), "Impossible room palette accepted")
	var boss := catalog.read_scene(load("res://Dungeon/Authored/Rooms/BossRoom.tscn"), true)
	check(not boss.has("error"), "Boss room catalog validation failed")
	if not boss.has("error"):
		var boss_rooms := rooms + [boss, boss]
		for count in [2, 3, 16, 32]:
			for seed_value in range(25):
				var plan := generator.generate(count, boss_rooms, seed_value, corridors)
				check(not plan.has("error"), "Boss room layout failed: %s" % plan.get("error", ""))
				if plan.has("error"):
					continue
				var boss_count := 0
				for placement in plan.rooms:
					if boss_rooms[placement.definition].room_type == &"boss":
						boss_count += 1
				check(plan.rooms.size() == count and boss_count == 1, "Expected exactly one boss within room_count")
				check(plan == generator.generate(count, boss_rooms, seed_value, corridors), "Boss seed replay mismatch")
	print("LAYOUT SEARCH failures=", failures, " seeds=100 rooms_per_seed=16 backtracking=", backtracked)
	quit(1 if failures else 0)
