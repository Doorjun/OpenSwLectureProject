extends Resource

@export var floor_tile_set: TileSet
@export var wall_tile_set: TileSet
@export var floor_source: int = 0
@export var floor_atlas: Vector2i = Vector2i(5, 1)
@export var wall_source: int = 0
@export var wall_atlas: Vector2i = Vector2i(1, 1)

func validate() -> String:
	for entry in [[floor_tile_set, floor_source, floor_atlas], [wall_tile_set, wall_source, wall_atlas]]:
		var tiles: TileSet = entry[0]
		if tiles == null or tiles.tile_size != Vector2i(16, 16) or not tiles.has_source(entry[1]):
			return "Dungeon palette requires existing 16 x 16 TileSets and source IDs."
		var atlas := tiles.get_source(entry[1]) as TileSetAtlasSource
		if atlas == null or not atlas.has_tile(entry[2]):
			return "Dungeon palette references a missing atlas tile."
	var wall_data: TileData = wall_tile_set.get_source(wall_source).get_tile_data(wall_atlas, 0)
	if wall_tile_set.get_physics_layers_count() == 0 or wall_data.get_collision_polygons_count(0) == 0:
		return "Corridor wall tile must have a collision polygon."
	return ""
