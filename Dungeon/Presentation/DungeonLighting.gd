extends RefCounted

const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const ConnectionPoint = preload("res://Dungeon/Modules/ConnectionPoint.gd")
const WallTiles = preload("res://Dungeon/Tiles/Wall.tres")
const PropTiles = preload("res://Dungeon/Tiles/Props.tres")
const WallShader = preload("res://Dungeon/Tiles/WallLighting.gdshader")
const SHADOW_MASK := 2

static func configure(modules: Array) -> void:
	var prop_material := ShaderMaterial.new()
	prop_material.shader = WallShader
	prop_material.set_shader_parameter(&"prop_face", true)
	for module in modules:
		for layer in module.tile_layers():
			if layer.tile_set == WallTiles:
				layer.light_mask |= SHADOW_MASK
				if layer.enabled and layer.get_used_rect().has_area():
					_configure_wall(layer)
			elif layer.tile_set == PropTiles and layer.get_used_rect().has_area():
				layer.material = prop_material
			elif module.is_floor(layer) or layer.name == &"Carpet":
				layer.light_mask |= SHADOW_MASK

static func _configure_wall(layer: TileMapLayer) -> void:
	var used := layer.get_used_rect()
	var faces := Image.create_empty(used.size.x, used.size.y, false, Image.FORMAT_RGBA8)
	# Gates use the same brick in each orientation, so take their direction
	# from the authored port. The visible face points into the module.
	var gate_port := layer.get_parent() as ConnectionPoint
	for cell in layer.get_used_cells():
		var atlas := layer.get_cell_atlas_coords(cell)
		var face := _face_for(layer, cell, atlas)
		if gate_port != null:
			var inward: Vector2i = -Alignment.NORMALS[gate_port.direction]
			face = Vector3i(inward.x, inward.y, 8)
		if face != Vector3i.ZERO:
			var pixel := cell - used.position
			faces.set_pixelv(pixel, Color8(face.x + 1, face.y + 1, face.z + 32, 255))
	var material := ShaderMaterial.new()
	material.shader = WallShader
	material.set_shader_parameter(&"faces", ImageTexture.create_from_image(faces))
	material.set_shader_parameter(&"grid_origin", layer.to_global(layer.map_to_local(used.position) - Vector2.ONE * 8.0))
	layer.material = material

static func _face_for(layer: TileMapLayer, cell: Vector2i, atlas: Vector2i) -> Vector3i:
	# The atlas is painted for a camera looking down from the south.
	# Rows 1 and 2 form the upper and lower bricks of that facade.
	if atlas.x < 3:
		match atlas.y:
			1:
				var below := layer.get_cell_atlas_coords(cell + Vector2i.DOWN)
				var extends_to_next_tile := below.x >= 0 and below.x < 3 and below.y in [2, 6]
				return Vector3i(0, 1, 24 if extends_to_next_tile else 8)
			2, 6:
				return Vector3i(0, 1, 8)
			3:
				# The bottom rim starts four pixels below its tile center.
				return Vector3i(0, -1, -4)
	if atlas.y == 5 and atlas.x in [3, 4]:
		return Vector3i(1 if atlas.x == 3 else -1, 0, 8)
	return Vector3i.ZERO
