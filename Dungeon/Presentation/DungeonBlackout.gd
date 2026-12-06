extends Control

const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")

@onready var dungeon = get_node("../..")

var _bounds: Array[Rect2] = []
var _visible_modules: Array[PackedInt32Array] = []
var _current_module := -1

func _ready() -> void:
	dungeon.dungeon_generated.connect(_on_dungeon_generated)
	set_process(false)

func _on_dungeon_generated(_seed: int) -> void:
	_bounds.clear()
	_visible_modules.clear()
	_current_module = -1
	var result: Dictionary = dungeon.dungeon_result
	var ids: Dictionary[Node2D, int] = {}
	var neighbors: Array[PackedInt32Array] = []
	for module in result.rooms + result.corridors:
		ids[module] = _bounds.size()
		var bounds: Rect2i = module.bounds
		_bounds.append(Rect2(
			module.position + Vector2(bounds.position * Alignment.TILE_SIZE),
			Vector2(bounds.size * Alignment.TILE_SIZE),
		))
		neighbors.append(PackedInt32Array())
	for link in result.links:
		var a := ids[link.a]
		var b := ids[link.b]
		neighbors[a].append(b)
		neighbors[b].append(a)
	for id in range(neighbors.size()):
		var visible_ids := {id: true}
		for neighbor in neighbors[id]:
			visible_ids[neighbor] = true
			for next_neighbor in neighbors[neighbor]:
				visible_ids[next_neighbor] = true
		_visible_modules.append(PackedInt32Array(visible_ids.keys()))
	set_process(true)
	queue_redraw()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(dungeon.player):
		return
	var world: Node2D = dungeon.generated
	var position_in_dungeon := world.to_local(dungeon.player.global_position)
	_current_module = _module_at(position_in_dungeon)
	var openings := _visible_rects(_current_module, world.get_global_transform_with_canvas())
	for rect in _masked_rects(Rect2(Vector2.ZERO, size), openings):
		draw_rect(rect, Color("#000000"))

func _visible_rects(module_id: int, to_screen: Transform2D) -> Array[Rect2]:
	var openings: Array[Rect2] = []
	if module_id != -1:
		for visible_id in _visible_modules[module_id]:
			openings.append(to_screen * _bounds[visible_id])
	return openings

func _module_at(position_in_dungeon: Vector2) -> int:
	if _current_module != -1 and _bounds[_current_module].has_point(position_in_dungeon):
		return _current_module
	for index in range(_bounds.size()):
		if _bounds[index].has_point(position_in_dungeon):
			return index
	return -1

static func _masked_rects(viewport_rect: Rect2, openings: Array[Rect2]) -> Array[Rect2]:
	var masked: Array[Rect2] = [viewport_rect]
	for opening in openings:
		var remainder: Array[Rect2] = []
		for rect in masked:
			var cut := rect.intersection(opening)
			if not cut.has_area():
				remainder.append(rect)
				continue
			# Keep the strips above and below the opening, then its two sides.
			for strip in [
				Rect2(rect.position, Vector2(rect.size.x, cut.position.y - rect.position.y)),
				Rect2(rect.position.x, cut.end.y, rect.size.x, rect.end.y - cut.end.y),
				Rect2(rect.position.x, cut.position.y, cut.position.x - rect.position.x, cut.size.y),
				Rect2(cut.end.x, cut.position.y, rect.end.x - cut.end.x, cut.size.y),
			]:
				if strip.has_area():
					remainder.append(strip)
		masked = remainder
	return masked
