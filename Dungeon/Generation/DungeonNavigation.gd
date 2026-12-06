extends RefCounted

const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const TILE_SIZE := 16
const AGENT_RADIUS := 8.0
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CORNERS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]

static func build_region(modules: Array) -> NavigationRegion2D:
	var walkable := {}
	for module in modules:
		var origin := Vector2i(module.position / TILE_SIZE)
		for cell in Catalog.floor_cells(module):
			walkable[origin + cell] = true

	# Shared cell edges are internal, including edges across module seams.
	var edges := {}
	for cell: Vector2i in walkable:
		for side in range(4):
			if not walkable.has(cell + SIDES[side]):
				var corner := cell + CORNERS[side]
				if not edges.has(corner):
					edges[corner] = []
				edges[corner].append((side + 1) % 4)

	var source := NavigationMeshSourceGeometryData2D.new()
	for start: Vector2i in edges.keys():
		while edges.has(start):
			var outline := trace_outline(edges, start)
			# Floor is on the right in screen coordinates, where Y points down.
			if Geometry2D.is_polygon_clockwise(outline):
				source.add_obstruction_outline(outline)
			else:
				source.add_traversable_outline(outline)

	var polygon := NavigationPolygon.new()
	polygon.agent_radius = AGENT_RADIUS
	NavigationServer2D.bake_from_source_geometry_data(polygon, source)
	if polygon.get_polygon_count() == 0:
		return null

	var region := NavigationRegion2D.new()
	region.name = "NavigationRegion2D"
	region.navigation_polygon = polygon
	return region

static func trace_outline(edges: Dictionary, start: Vector2i) -> PackedVector2Array:
	var corner := start
	var direction: int = edges[start].front()
	var outline := PackedVector2Array()
	while outline.is_empty() or corner != start:
		outline.append(Vector2(corner * TILE_SIZE))
		edges[corner].erase(direction)
		if edges[corner].is_empty():
			edges.erase(corner)
		corner += SIDES[direction]
		if corner == start:
			break
		# At diagonal contacts, follow the boundary with floor on the right.
		var next_edges: Array = edges[corner]
		var right_turn := (direction + 1) % 4
		direction = right_turn if right_turn in next_edges else next_edges.front()
	return outline

