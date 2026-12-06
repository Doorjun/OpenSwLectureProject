extends SceneTree
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
var failures := 0
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func _initialize():
	call_deferred("run")
func run():
	create_timer(30).timeout.connect(func(): quit(2))
	var catalog = Catalog.new()
	for name in ["StartRoom", "CombatRoom", "CombatRoom2", "CombatRoom3", "CombatRoom4", "OffsetRoom", "OffsetRoom2", "BossRoom"]:
		var scene = load("res://Dungeon/Authored/Rooms/%s.tscn" % name)
		var definition = catalog.read_scene(scene, true)
		check(not definition.has("error"), "%s catalog: %s" % [name, definition.get("error", "")])
	var room = load("res://Dungeon/Authored/Rooms/CombatRoom.tscn").instantiate()
	room.position = Vector2(320, -160)
	var layer = room.get_node("MonsterSpawns")
	check(layer.get_used_cells().size() == 2, "Migration lost cells")
	layer.clear()
	for i in range(5):
		layer.set_cell(Vector2i(18 + i, 10), 0, Vector2i.ZERO, i)
	check(not catalog.describe(room, true).has("error"), "Scene tiles affected geometry validation")
	var monster_tiles = layer.tile_set
	layer.tile_set = load("res://Dungeon/Tiles/Ground.tres")
	check(catalog.describe(room, true).has("error"), "Atlas tiles accepted as monster markers")
	layer.tile_set = monster_tiles
	root.add_child(room)
	room.spawn_enemies()
	room.spawn_enemies()
	var enemies = get_nodes_in_group("enemies")
	check(enemies.size() == 5, "Immediate mixed spawn or deduplication failed")
	for i in range(enemies.size()):
		enemies[i].get_node("BTPlayer").active = false
		var expected = layer.to_global(layer.map_to_local(Vector2i(18 + i, 10)))
		check(enemies[i].global_position.is_equal_approx(expected), "Wrong spawn transform")
	await process_frame
	await process_frame
	check(get_nodes_in_group("enemies").size() == 5, "Scene tiles spawned additional enemies")
	for marker in layer.get_children():
		if marker.has_node("Preview"):
			check(not marker.get_node("Preview").visible, "Editor preview visible during gameplay")
	room.queue_free()
	await process_frame
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	dungeon.spawn_enemies = false
	root.add_child(dungeon)
	check(dungeon.regenerate(42), dungeon.last_error)
	await process_frame
	check(get_nodes_in_group("enemies").is_empty(), "Spawn Enemies false created enemies")
	dungeon.spawn_enemies = true
	check(dungeon.regenerate(42), dungeon.last_error)
	var expected_count = 0
	for generated_room in dungeon.rooms:
		for generated_layer in generated_room.tile_layers():
			if generated_layer.has_method("spawn_entries"):
				expected_count += generated_layer.spawn_entries().size()
	check(get_nodes_in_group("enemies").is_empty(), "Dungeon spawned enemies before room entry")
	for generated_room in dungeon.rooms:
		generated_room.spawn_enemies()
	check(get_nodes_in_group("enemies").size() == expected_count, "Explicit dungeon spawn count mismatch")
	check(dungeon.regenerate(42), dungeon.last_error)
	await process_frame
	check(get_nodes_in_group("enemies").is_empty(), "Regeneration spawned enemies before entry")
	print("MONSTER SPAWNS failures=", failures, " dungeon_enemies=", expected_count)
	dungeon.queue_free()
	await process_frame
	quit(1 if failures else 0)
