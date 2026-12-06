extends SceneTree

const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const Assembler = preload("res://Dungeon/Generation/DungeonAssembler.gd")
var failures := 0
var steps := 0
var stage := "A"

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): stage = argument.trim_prefix("--stage=")
	var catalog := Catalog.new()
	var definitions: Array = []
	for name in ["StartRoom", "CombatRoom"]:
		definitions.append(catalog.read_scene(load("res://Dungeon/Authored/Rooms/%s.tscn" % name), true))
	var corridor_name := "StraightHorizontal" if stage == "A" else "CornerNorthEast"
	var from_port := &"East" if stage == "A" else &"South"
	var entry_port := &"West" if stage == "A" else &"North"
	var corridors: Array = [catalog.read_scene(load("res://Dungeon/Authored/Corridors/%s.tscn" % corridor_name), false)]
	for definition in definitions + corridors:
		if definition.has("error"):
			push_error(definition.error)
			quit(1)
			return
	var occupied: Array = [Alignment.placed_bounds(definitions[0], Vector2i.ZERO)]
	var proposal := Alignment.propose(Vector2i.ZERO, Alignment.find_port(definitions[0], from_port), corridors[0], entry_port, definitions[1], &"West", occupied)
	if proposal.has("error"):
		push_error(proposal.error)
		quit(1)
		return
	var plan := {"rooms": [{"definition": 0, "origin": Vector2i.ZERO}, {"definition": 1, "origin": proposal.room_origin}],
		"edges": [{"from": 0, "to": 1, "from_port": from_port, "to_port": &"West", "corridor": {
			"definition": 0, "origin": proposal.corridor_origin, "entry": proposal.entry, "exit": proposal.exit}}], "caps": []}
	if stage == "C":
		corridors.append(catalog.read_scene(load("res://Dungeon/Authored/Corridors/StraightHorizontal.tscn"), false))
		occupied.append(proposal.corridor_rect)
		occupied.append(proposal.room_rect)
		var next := Alignment.propose(proposal.room_origin, Alignment.find_port(definitions[1], &"East"), corridors[1], &"West", definitions[1], &"West", occupied)
		if next.has("error"):
			push_error(next.error)
			quit(1)
			return
		plan.rooms.append({"definition": 1, "origin": next.room_origin})
		plan.edges.append({"from": 1, "to": 2, "from_port": &"East", "to_port": &"West", "corridor": {
			"definition": 1, "origin": next.corridor_origin, "entry": next.entry, "exit": next.exit}})
	var result := Assembler.new().assemble(plan, definitions, corridors)
	root.add_child(result.world)
	for module in result.rooms + result.corridors:
		for layer in module.tile_layers(): layer.update_internals()
	await physics_frame
	await physics_frame
	var verification: Dictionary = await load("res://Dungeon/Tests/TraversalChecks.gd").new().run(self, result)
	failures += verification.failures
	steps += verification.steps
	DirAccess.make_dir_recursive_absolute("res://Dungeon/Tests/Generated")
	# Export a self-contained inspection snapshot, including nested Gate overrides.
	# The live generator still instantiates the original module PackedScenes.
	var snapshot: Node2D = result.world.duplicate(7)
	for child in snapshot.find_children("*", "", true, false):
		child.owner = snapshot
		child.scene_file_path = ""
	var packed := PackedScene.new()
	check(packed.pack(snapshot) == OK, "Could not pack stage " + stage)
	snapshot.free()
	var filename: String = {"A": "TestAStraight", "B": "TestBCorner", "C": "TestCThreeRooms"}[stage]
	check(ResourceSaver.save(packed, "res://Dungeon/Tests/Generated/%s.tscn" % filename) == OK, "Could not save stage " + stage)
	var restored := packed.instantiate()
	for module in result.rooms + result.corridors:
		var restored_module = restored.get_node(NodePath(module.name))
		check(restored_module.transform == module.transform, "Saved module placement changed")
		for layer in module.tile_layers():
			var saved_layer: TileMapLayer = restored_module.get_node(module.get_path_to(layer))
			check(saved_layer.tile_map_data == layer.tile_map_data and saved_layer.enabled == layer.enabled, "Saved scene lost geometry or Gate state")
	restored.free()
	if "--capture" in OS.get_cmdline_user_args():
		await capture(result, stage)
	print("STAGE ", stage, " failures=", failures, " rooms=", result.rooms.size(), " corridors=", result.corridors.size(), " physical_steps=", steps)
	result.world.queue_free()
	await process_frame
	quit(1 if failures else 0)

func capture(result: Dictionary, label: String) -> void:
	root.size = Vector2i(1280, 900)
	root.content_scale_size = Vector2i(1280, 900)
	RenderingServer.set_default_clear_color(Color("182229"))
	var rectangle := Rect2()
	for module in result.rooms + result.corridors:
		var rect := Rect2(module.position + Vector2(module.bounds.position * 16), Vector2(module.bounds.size * 16))
		rectangle = rect if rectangle.size == Vector2.ZERO else rectangle.merge(rect)
	var camera := Camera2D.new()
	root.add_child(camera)
	camera.position = rectangle.get_center()
	camera.zoom = Vector2.ONE * minf(1180 / rectangle.size.x, 800 / rectangle.size.y)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://Dungeon/Tests/Generated/Test%s.png" % label)
	camera.queue_free()
