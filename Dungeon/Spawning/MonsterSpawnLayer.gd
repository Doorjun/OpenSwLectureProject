@tool
extends TileMapLayer

const SpawnMarker = preload("res://Dungeon/Spawning/MonsterSpawnMarker.gd")

func _init() -> void:
	collision_enabled = false
	navigation_enabled = false

## Read scene tiles directly so spawning never depends on deferred tile instances.
func spawn_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not enabled:
		return result
	for cell in get_used_cells():
		var source_id := get_cell_source_id(cell)
		if tile_set == null or not tile_set.has_source(source_id):
			return [{"error": "Monster spawn cell has no TileSet source."}]
		var source := tile_set.get_source(source_id) as TileSetScenesCollectionSource
		if source == null:
			return [{"error": "Monster spawn cells must use a scene collection."}]
		var tile_id := get_cell_alternative_tile(cell)
		if not source.has_scene_tile_id(tile_id):
			return [{"error": "Monster spawn cell has no scene tile."}]
		var scene := source.get_scene_tile_scene(tile_id)
		if scene == null:
			return [{"error": "Monster spawn cell has no marker scene."}]
		var marker := scene.instantiate()
		if not marker is SpawnMarker or marker.enemy_scene == null:
			marker.free()
			return [{"error": "Monster scene tiles must use MonsterSpawnMarker with an Enemy Scene."}]
		var cell_transform := Transform2D(0.0, map_to_local(cell))
		result.append({"scene": marker.enemy_scene, "transform": cell_transform * marker.transform, "is_boss": marker.is_boss})
		marker.free()
	return result
