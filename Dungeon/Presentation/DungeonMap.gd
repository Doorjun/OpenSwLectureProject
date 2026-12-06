extends Control

const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const CLEARED_ROOM_COLOR := Color("#35624e")
const TRAVEL_OUTLINE_COLOR := Color("#a9e6a6")
const MapData = preload("res://Dungeon/Presentation/DungeonMapData.gd")
const ROOM_COLOR := Color("#273b47")
const CURRENT_ROOM_COLOR := Color("#315f69")
const OUTLINE_COLOR := Color("#8ca9b1")
const ROUTE_COLOR := Color("#8bbbc4")
const PLAYER_COLOR := Color("#ffe18a")

@export_range(0.25, 1.0, 0.01) var panel_width_ratio := 0.74
@export_range(0.25, 1.0, 0.01) var panel_height_ratio := 0.78
@export_range(1.0, 40.0, 0.5) var max_pixels_per_cell := 24.0
@export_range(8.0, 100.0, 1.0) var map_padding := 42.0

@onready var dungeon = get_node("../..")
var map_data: MapData

func _ready() -> void:
	hide()
	add_to_group("dungeon_maps")
	resized.connect(queue_redraw)
	dungeon.dungeon_generated.connect(_on_dungeon_generated)

func _on_dungeon_generated(_seed: int) -> void:
	map_data = MapData.new(dungeon.dungeon_result)
	_update_player()

func _physics_process(_delta: float) -> void:
	if map_data != null and is_instance_valid(dungeon.player):
		_update_player()

func _update_player() -> void:
	map_data.update_player(dungeon.generated.to_local(dungeon.player.global_position))
	if visible:
		queue_redraw()

func _input(event: InputEvent) -> void:
	if map_data != null and event.is_action(&"toggle_map", true):
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"toggle_map", false, true):
			visible = not visible
			if visible:
				queue_redraw()
		return
	if not visible or map_data == null:
		return
	if event is InputEventMouseMotion:
		queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if _panel_rect().has_point(point):
			get_viewport().set_input_as_handled()
			if event.pressed:
				if is_instance_valid(dungeon.player):
					dungeon.player.suppress_attack_until_release()
				var room_id := _room_at(point)
				if room_id >= 0:
					try_fast_travel.call_deferred(room_id)

func _panel_rect() -> Rect2:
	var panel_size := size * Vector2(panel_width_ratio, panel_height_ratio)
	return Rect2((size - panel_size) * 0.5, panel_size)

## Player attacks poll Input directly, so consuming the click event alone is insufficient.
func blocks_attack_input() -> bool:
	return visible and map_data != null and _panel_rect().has_point(get_local_mouse_position())

func _room_at(point: Vector2) -> int:
	if map_data == null or not _panel_rect().has_point(point):
		return -1
	var cell_position := _map_transform(_panel_rect()).affine_inverse() * point
	for id in map_data.visited_rooms:
		if Rect2(map_data.room_rects[id]).has_point(cell_position):
			return id
	return -1

func _can_fast_travel() -> bool:
	var player = dungeon.player
	if get_tree().paused or not is_instance_valid(player):
		return false
	if player.current_state in [player.State.DEAD, player.State.DASHING, player.State.HURT] or is_instance_valid(player._active_class_skill):
		return false
	for room in dungeon.rooms:
		if room.encounter_active:
			return false
	return true

func try_fast_travel(room_id: int) -> bool:
	if map_data == null or not _can_fast_travel() or not map_data.visited_rooms.has(room_id):
		return false
	if room_id < 0 or room_id >= dungeon.rooms.size():
		return false
	var room = dungeon.rooms[room_id]
	if not room.encounter_cleared or room.encounter_active:
		return false
	var destination := _travel_destination(room)
	if destination.is_empty():
		return false
	dungeon.player.fast_travel_to(destination[0])
	_update_player()
	hide()
	return true

func _travel_destination(room: Node2D) -> Array[Vector2]:
	var player = dungeon.player
	var preferred: Vector2 = room.get_node("PlayerSpawn").global_position
	var candidates: Array[Vector2] = [preferred]
	var interior := Rect2(Vector2(room.bounds.position * MapData.CELL_SIZE), Vector2(room.bounds.size * MapData.CELL_SIZE)).grow(-24.0)
	for cell in Catalog.floor_cells(room):
		var point := Vector2(cell * MapData.CELL_SIZE) + Vector2.ONE * MapData.CELL_SIZE * 0.5
		if interior.has_point(point):
			candidates.append(room.to_global(point))
	candidates.sort_custom(func(a: Vector2, b: Vector2): return a.distance_squared_to(preferred) < b.distance_squared_to(preferred))
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = player.movement_shape.shape
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	query.margin = player.safe_margin
	for point in candidates:
		query.transform = player.movement_shape.global_transform
		query.transform.origin += point - player.global_position
		if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			continue
		var occupied := false
		for pickup in get_tree().get_nodes_in_group("weapon_pickups"):
			if pickup.global_position.distance_squared_to(point) < 24.0 * 24.0:
				occupied = true
				break
		if not occupied:
			return [point]
	return []

func _map_transform(panel: Rect2) -> Transform2D:
	var padding := minf(map_padding, minf(panel.size.x, panel.size.y) * 0.2)
	var available := panel.size - Vector2.ONE * padding * 2.0
	var bounds := map_data.discovered_bounds
	var pixels_per_cell := minf(max_pixels_per_cell, minf(available.x / bounds.size.x, available.y / bounds.size.y))
	var offset := panel.get_center() - bounds.get_center() * pixels_per_cell
	return Transform2D(0.0, Vector2.ONE * pixels_per_cell, 0.0, offset)

func _draw() -> void:
	if map_data == null:
		return
	var panel := _panel_rect()
	if panel.size.x <= 0.0 or panel.size.y <= 0.0:
		return
	draw_rect(panel, Color(0.036, 0.058, 0.078, 0.85))
	draw_rect(panel, Color(0.55, 0.66, 0.70, 0.65), false, 1.0)
	var available := _can_fast_travel()
	var hint := "클리어한 초록색 방 클릭 · 순간이동" if available else "전투 중이거나 행동 중에는 순간이동할 수 없습니다"
	draw_string(get_theme_default_font(), panel.position + Vector2(16, 25), hint, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 32, 18, TRAVEL_OUTLINE_COLOR if available else OUTLINE_COLOR)
	var hovered := _room_at(get_local_mouse_position())
	var projection := _map_transform(panel)
	var stroke := clampf(projection.x.x * 0.65, 2.0, 7.0)
	for id in map_data.revealed_corridors:
		draw_polyline(projection * map_data.corridor_paths[id], ROUTE_COLOR, stroke, true)
	for id in map_data.visited_rooms:
		var room := Rect2(map_data.room_rects[id])
		var rect := Rect2(projection * room.position, room.size * projection.x.x)
		var is_current := id == map_data.current_room
		var cleared: bool = dungeon.rooms[id].encounter_cleared
		var selectable: bool = available and cleared
		var fill := CLEARED_ROOM_COLOR if cleared else ROOM_COLOR
		draw_rect(rect, fill.lightened(0.2) if is_current else fill)
		var outline := TRAVEL_OUTLINE_COLOR if selectable else (ROUTE_COLOR if is_current else OUTLINE_COLOR)
		draw_rect(rect, outline, false, 3.0 if selectable and hovered == id else (2.0 if is_current else 1.0))
	var player_dot := projection * map_data.player_position
	draw_circle(player_dot, 7.0, Color("#101820"), true, -1.0, true)
	draw_circle(player_dot, 5.0, PLAYER_COLOR, true, -1.0, true)
