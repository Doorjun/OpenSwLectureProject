extends SceneTree

const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const Blackout = preload("res://Dungeon/Presentation/DungeonBlackout.gd")
const MapData = preload("res://Dungeon/Presentation/DungeonMapData.gd")
const DungeonMap = preload("res://Dungeon/Presentation/DungeonMap.gd")

var failures := 0
var moves := 0
var checked_bends := 0
var dungeon: Node
var overlay: DungeonMap

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.spawn_enemies = false
	dungeon.randomize_seed = false
	root.add_child(dungeon)
	overlay = dungeon.get_node("DungeonUI/DungeonMap")
	_check(not overlay.visible, "Map should start hidden")
	_check_reset()
	if overlay.map_data == null:
		quit(1)
		return
	_tab(true)
	_check(overlay.visible, "Tab did not open the map")
	for repeat in range(5):
		_tab(true, true)
	_check(overlay.visible, "Holding Tab toggled the map")
	_tab(false)
	_check(overlay.visible, "Tab release toggled the map")
	_tab(true)
	_check(not overlay.visible, "Second Tab did not close the map")
	_tab(false)
	_tab(true)
	_tab(false)

	await _check_gameplay()
	overlay.hide()
	for seed_value in range(12):
		dungeon.room_count = 5 if seed_value < 8 else 8
		if not dungeon.regenerate(seed_value):
			_check(false, dungeon.last_error)
			continue
		_check_reset()
		_check_blackout()
		await _explore()
		_check_fit()
	_check(checked_bends > 0, "Test seeds did not cover a corner corridor")

	overlay.show()
	var old_seed: int = dungeon.current_seed
	var previous_map := overlay.map_data
	dungeon.get_node("DeveloperTools/Window/Margin/Content/Tabs/Dungeon/SameSeed").pressed.emit()
	_check(dungeon.current_seed == old_seed and overlay.map_data != previous_map, "Same Seed did not rebuild the map")
	_check_reset()
	await _explore()
	previous_map = overlay.map_data
	dungeon.get_node("DeveloperTools/Window/Margin/Content/Tabs/Dungeon/NewSeed").pressed.emit()
	_check(overlay.map_data != previous_map, "New Seed did not rebuild the map")
	_check_reset()
	_check_blackout()
	_check(overlay.visible, "Regeneration changed map visibility")
	print("MAP RESULT failures=%d moves=%d corner_corridors=%d" % [failures, moves, checked_bends])
	dungeon.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _tab(pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = pressed
	event.echo = echo
	root.push_input(event)

func _check_gameplay() -> void:
	await physics_frame
	await physics_frame
	var player = dungeon.player
	var initial: Vector2 = player.position
	var movement := InputEventKey.new()
	movement.physical_keycode = KEY_S
	movement.pressed = true
	Input.parse_input_event(movement)
	Input.flush_buffered_events()
	for frame in range(4):
		await physics_frame
	movement = movement.duplicate()
	movement.pressed = false
	Input.parse_input_event(movement)
	Input.flush_buffered_events()
	_check(player.position.y > initial.y, "Player did not move while map was visible")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = overlay.size * 0.5
	Input.action_press("attack")
	root.push_input(click, true)
	await physics_frame
	await physics_frame
	_check(player.current_state != player.State.ATTACKING, "Map click incorrectly started an attack")
	click = click.duplicate()
	click.pressed = false
	Input.action_release("attack")
	root.push_input(click, true)
	_check(overlay.visible and not paused, "Map changed visibility or paused during combat input")

func _check_reset() -> void:
	var data := overlay.map_data
	_check(data != null, "Successful generation did not build map data")
	if data == null:
		return
	_check(data.visited_rooms.size() == 1 and data.visited_rooms.has(0), "Only the start room should be revealed")
	_check_revealed_corridors(data, {0: true})
	_check(data.current_room == 0 and data.player_position.is_equal_approx(dungeon.player.position / MapData.CELL_SIZE), "Start marker does not match the new player")

func _check_blackout() -> void:
	var blackout: Blackout = dungeon.get_node("WorldEffects/DungeonBlackout")
	var modules: Array = dungeon.rooms + dungeon.corridors
	var projection := Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(100, 50))
	var viewport := Rect2(Vector2(-100000, -100000), Vector2(200000, 200000))
	for module in modules:
		var local_center: Vector2 = module.position + Rect2(module.bounds).get_center() * Alignment.TILE_SIZE
		var id := blackout._module_at(local_center)
		_check(id == modules.find(module), "Blackout selected the wrong module")
		var visible_modules := {module: true}
		for step in range(2):
			var previous := visible_modules.duplicate()
			for link in dungeon.dungeon_result.links:
				if previous.has(link.a):
					visible_modules[link.b] = true
				if previous.has(link.b):
					visible_modules[link.a] = true
		var masked := Blackout._masked_rects(viewport, blackout._visible_rects(id, projection))
		for candidate in modules:
			var center: Vector2 = candidate.position + Rect2(candidate.bounds).get_center() * Alignment.TILE_SIZE
			var covered := false
			for rect in masked:
				if rect.has_point(projection * center):
					covered = true
					break
			_check(covered != visible_modules.has(candidate), "Blackout must reveal modules within two connections")

func _explore() -> void:
	var data := overlay.map_data
	var player: CharacterBody2D = dungeon.player
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	var walkable := {}
	for module in dungeon.rooms + dungeon.corridors:
		var origin := _cell(module.position)
		for cell in Catalog.floor_cells(module):
			walkable[origin + cell] = true
	var start := _cell(player.position)
	var parents := Catalog.flood(walkable, start)
	var observed_rooms := {0: true}
	var targets: Array[Vector2i] = []
	for index in range(1, dungeon.rooms.size()):
		var room = dungeon.rooms[index]
		targets.append(_cell(room.position + room.get_node("PlayerSpawn").position))
	for index in range(dungeon.layout.edges.size(), dungeon.corridors.size()):
		var cap = dungeon.corridors[index]
		var door: Resource = cap.doors[0]
		var inward: Vector2i = -Alignment.NORMALS[door.direction]
		targets.append(_cell(cap.position) + door.cell + inward * 2)
	for target in targets:
		_check(parents.has(target), "Room or end cap not reachable in test")
		if not parents.has(target):
			continue
		var path: Array[Vector2i] = [target]
		while path.back() != start:
			path.append(parents[path.back()])
		path.reverse()
		player.position = Vector2(start * MapData.CELL_SIZE) + Vector2(8, 11)
		for step in range(1, path.size()):
			var cell := path[step]
			var motion := Vector2((cell - path[step - 1]) * MapData.CELL_SIZE)
			_check(player.move_and_collide(motion) == null, "Physical exploration path blocked")
			overlay._physics_process(0.0)
			moves += 1
			var room_id: int = data.room_by_cell.get(cell, -1)
			if room_id != -1 and not observed_rooms.has(room_id):
				observed_rooms[room_id] = true
				_check_revealed_corridors(data, observed_rooms)
			_check(data.current_room == room_id and data.visited_rooms == observed_rooms, "Room was revealed before entry or forgotten")
			_check(data.player_position.is_equal_approx(player.position / MapData.CELL_SIZE), "Position marker drifted")
		var destination_room: int = data.room_by_cell.get(target, -1)
		_check(data.current_room == destination_room, "Destination room or end cap did not become current")
	_check(observed_rooms.size() == dungeon.rooms.size(), "Not all rooms were visited")
	_check_corridor_geometry(data)

func _check_revealed_corridors(data: MapData, visited: Dictionary) -> void:
	var expected := {}
	for id in range(dungeon.layout.edges.size()):
		var edge: Dictionary = dungeon.layout.edges[id]
		if visited.has(edge.from) or visited.has(edge.to):
			expected[id] = true
	var first_cap: int = dungeon.layout.edges.size()
	for index in range(dungeon.layout.caps.size()):
		if visited.has(dungeon.layout.caps[index].room):
			expected[first_cap + index] = true
	_check(data.revealed_corridors == expected, "Revealed corridors must belong to a visited room")
	var bounds := Rect2(data.room_rects[0])
	for id in visited:
		bounds = bounds.merge(Rect2(data.room_rects[id]))
	for id in expected:
		for point in data.corridor_paths[id]:
			bounds = bounds.expand(point)
	_check(data.discovered_bounds == bounds, "Map framing must fit only revealed geometry")

func _check_corridor_geometry(data: MapData) -> void:
	for id in range(dungeon.corridors.size()):
		var corridor = dungeon.corridors[id]
		var origin := _cell(corridor.position)
		var floor_cells := Catalog.floor_cells(corridor)
		var path := data.corridor_paths[id]
		var has_exit: bool = corridor.doors.size() == 2
		var path_cells := {}
		for point in path.slice(1, path.size() - int(has_exit)):
			var local := Vector2i(point.floor()) - origin
			_check(floor_cells.has(local), "Centerline left the authored floor")
			path_cells[local] = true
		if has_exit and corridor.doors[0].direction % 2 != corridor.doors[1].direction % 2:
			for cell in path_cells:
				if path_cells.has(cell + Vector2i.RIGHT) or path_cells.has(cell + Vector2i.LEFT):
					if path_cells.has(cell + Vector2i.UP) or path_cells.has(cell + Vector2i.DOWN):
						checked_bends += 1
						break

func _check_fit() -> void:
	for resolution in [Vector2(640, 360), Vector2(1920, 1080), Vector2(2560, 1080), Vector2(600, 900)]:
		var panel_size: Vector2 = resolution * Vector2(overlay.panel_width_ratio, overlay.panel_height_ratio)
		var panel := Rect2((resolution - panel_size) * 0.5, panel_size)
		var projection := overlay._map_transform(panel)
		var bounds := overlay.map_data.discovered_bounds
		_check(panel.has_point(projection * bounds.position) and panel.has_point(projection * bounds.end), "Discovered layout clipped on " + str(resolution))
		_check(is_equal_approx(projection.x.length(), projection.y.length()), "Map aspect ratio distorted")

func _cell(position: Vector2) -> Vector2i:
	return Vector2i((position / MapData.CELL_SIZE).floor())

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 20:
			push_error(message)
