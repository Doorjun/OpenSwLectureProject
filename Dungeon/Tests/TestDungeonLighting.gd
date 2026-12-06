extends SceneTree

const Lighting = preload("res://Dungeon/Presentation/DungeonLighting.gd")
const Module = preload("res://Dungeon/Modules/DungeonModule.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")

var failures := 0
var origin: Vector2
var wall: TileMapLayer
var fixture: Node2D
var lamp: PointLight2D
var lamp_texture: Texture2D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() != "headless":
		await _test_rendering()
		await _test_entity_and_weapon_shadows()
		await _test_generated_seam()
	else:
		print("Headless run: pixel checks skipped")
	_test_generation()
	print("LIGHTING RESULT failures=", failures)
	quit(1 if failures else 0)

func _test_rendering() -> void:
	origin = (root.get_visible_rect().size * 0.5).floor()
	fixture = Module.new()
	fixture.position = origin
	root.add_child(fixture)
	var ambient := CanvasModulate.new()
	ambient.color = Color(0.22, 0.22, 0.22)
	fixture.add_child(ambient)
	var ground := Polygon2D.new()
	ground.polygon = PackedVector2Array([Vector2(-100, -100), Vector2(100, -100), Vector2(100, 100), Vector2(-100, 100)])
	ground.color = Color(0.45, 0.45, 0.45)
	ground.light_mask = 3
	fixture.add_child(ground)
	wall = TileMapLayer.new()
	wall.tile_set = Lighting.WallTiles
	wall.light_mask = 3
	fixture.add_child(wall)
	wall.set_cell(Vector2i.UP, 0, Vector2i(1, 1))
	_set_wall_tile(Vector2i(1, 2))
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	var radial := GradientTexture2D.new()
	radial.gradient = gradient
	radial.width = 160
	radial.height = 160
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(1, 0.5)
	lamp_texture = radial
	lamp = _make_light()
	lamp.enabled = false
	var ambient_frame := await _frame()
	var face := Rect2(2, 1, 12, 9)
	var dark := _brightness(ambient_frame, face)

	lamp.enabled = true
	lamp.position = Vector2(8, 33)
	var front_frame := await _frame()
	var front := _brightness(front_frame, face)
	var behind_wall := Rect2(5, -22, 6, 5)
	lamp.shadow_enabled = false
	var unshadowed := await _frame()
	_check(front > dark + 0.015, "Front light did not brighten the south facade")
	var upper_face := Rect2(2, -12, 12, 8)
	_check(_brightness(front_frame, upper_face) > _brightness(ambient_frame, upper_face) + 0.01, "Upper facade remained in its own shadow")
	_check(_brightness(unshadowed, behind_wall) > _brightness(front_frame, behind_wall) + 0.015, "Wall did not block light behind its footprint")
	lamp.shadow_enabled = true
	lamp.position = Vector2(8, -23)
	var back_frame := await _frame()
	var back := _brightness(back_frame, face)
	_check(back <= dark + 0.004, "Rear light illuminated the south facade")
	_check(_brightness(back_frame, upper_face) <= _brightness(ambient_frame, upper_face) + 0.004, "Rear light illuminated the upper facade")
	lamp.position = Vector2(8, 61)
	_check(front > _brightness(await _frame(), face) + 0.01, "Wall light did not fall off with distance")
	lamp.position = Vector2(35, 36)
	var diagonal := _brightness(await _frame(), face)
	_check(diagonal > dark + 0.01, "Diagonal front light did not illuminate the facade")
	lamp.position = Vector2(18, 18)
	var corner := _brightness(await _frame(), face)
	_check(corner > dark + 0.003, "Near-corner light failed to illuminate the facing wall")

	lamp.position = Vector2(-8, 30)
	var single := _brightness(await _frame(), face)
	var second := _make_light()
	second.position = Vector2(24, 30)
	var combined := _brightness(await _frame(), face)
	_check(combined > single + 0.01, "Two lights did not accumulate on the front")
	second.queue_free()
	print("South face luminance ambient/front/back/diagonal/corner/multi: ", [dark, front, back, diagonal, corner, combined])

	wall.erase_cell(Vector2i.UP)
	for atlas_x in [3, 4]:
		_set_wall_tile(Vector2i(atlas_x, 5))
		var sign_x := 1 if atlas_x == 3 else -1
		lamp.position = Vector2(8 + sign_x * 27, 8)
		var side_front := _brightness(await _frame(), Rect2(1, 2, 14, 12))
		lamp.position = Vector2(8 - sign_x * 27, 8)
		var side_back := _brightness(await _frame(), Rect2(1, 2, 14, 12))
		_check(side_front > side_back + 0.01, "Side wall %d did not respond to the correct side" % atlas_x)
		print("Side atlas ", atlas_x, " facing/back: ", [side_front, side_back])
	ground.hide()
	await _test_props()
	fixture.queue_free()
	await process_frame

func _test_entity_and_weapon_shadows() -> void:
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	player.position = origin
	root.add_child(player)
	player.set_physics_process(false)
	var enemy = load("res://Entity/Enemy/Enemy.tscn").instantiate()
	enemy.position = origin + Vector2(80, 30)
	root.add_child(enemy)
	enemy.set_physics_process(false)
	var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D")
	var material := sprite.material as ShaderMaterial
	var weapon_material := player.equipped_weapon.hand1.material as ShaderMaterial
	for actor in [player, enemy]:
		var body_material: ShaderMaterial = actor.body_sprite.material
		_check(body_material.get_shader_parameter("shadow_from_feet"), "Entity did not enable its foot shadow")
		_check(body_material.get_shader_parameter("feet_offset") == actor.body_sprite.to_local(actor.get_shadow_anchor()), "Incorrect Entity shadow anchor")
		actor.play_hit_effect()
		_check(body_material.get_shader_parameter("flash_amount") == 1.0, "Entity no longer flashes on hit")
		var weapon = actor.equipped_weapon
		var hand_material: ShaderMaterial = weapon.hand1.material
		_check(weapon.hand2.material == hand_material and weapon.hand1.get_node("AnimatedSprite2D").material == hand_material, "Hand or bow sprite is missing the weapon shadow material")
		_check(hand_material.get_shader_parameter("feet_in_world_space"), "Weapon shadow is tied to the moving hand pivot")
		_check(hand_material.get_shader_parameter("feet_offset") == actor.get_shadow_anchor(), "Weapon shadow is not anchored at the owner")
		_check(hand_material != body_material and not hand_material.get_shader_parameter("flash_amount"), "Entity hit flash leaked onto the weapon")
	enemy.position += Vector2(5, 9)
	enemy.equipped_weapon.update_pivot(enemy.position + Vector2(-70, -20))
	await process_frame
	await process_frame
	_check(enemy.equipped_weapon.hand1.material.get_shader_parameter("feet_offset") == enemy.get_shadow_anchor(), "Moving and aiming detached the weapon shadow from the owner")
	enemy.free()
	player.free()
	material.set_shader_parameter("flash_amount", 0.0)

	fixture = Node2D.new()
	fixture.position = origin
	root.add_child(fixture)
	var ambient := CanvasModulate.new()
	ambient.color = Color(0.22, 0.22, 0.22)
	fixture.add_child(ambient)
	var occluder := LightOccluder2D.new()
	occluder.occluder_light_mask = Lighting.SHADOW_MASK
	occluder.occluder = OccluderPolygon2D.new()
	occluder.occluder.polygon = PackedVector2Array([Vector2(-30, -18), Vector2(30, -18), Vector2(30, -7), Vector2(-30, -7)])
	fixture.add_child(occluder)
	var body := Polygon2D.new()
	body.position.y = -16
	body.light_mask = Lighting.SHADOW_MASK
	body.color = Color(0.45, 0.45, 0.45)
	body.polygon = PackedVector2Array([Vector2(-6, -6), Vector2(6, -6), Vector2(6, 16), Vector2(-6, 16)])
	fixture.add_child(body)
	lamp = _make_light()
	lamp.position = Vector2(0, 24)
	var upper_body := Rect2(-4, -16, 8, 5)
	var feet := Rect2(-4, -5, 8, 4)
	var per_pixel := await _frame()
	body.material = material
	var foot_anchored := await _frame()
	_check(_brightness(foot_anchored, upper_body) > _brightness(per_pixel, upper_body) + 0.02, "The wall split the player's upper-body lighting")
	body.material = weapon_material
	var weapon_anchored := await _frame()
	_check(absf(_brightness(weapon_anchored, upper_body) - _brightness(foot_anchored, upper_body)) < 0.004, "Weapon and Entity did not receive the same wall shadow")
	lamp.position = Vector2(0, -37)
	var shadowed := await _frame()
	lamp.enabled = false
	var unlit := await _frame()
	_check(absf(_brightness(shadowed, upper_body) - _brightness(unlit, upper_body)) < 0.004, "Upper body was lit while feet were behind the wall")
	_check(absf(_brightness(shadowed, feet) - _brightness(unlit, feet)) < 0.004, "Feet were lit behind the wall")
	fixture.queue_free()
	await process_frame

func _test_props() -> void:
	wall.queue_free()
	var props := TileMapLayer.new()
	props.tile_set = Lighting.PropTiles
	fixture.add_child(props)
	for source_id in [6, 7]:
		props.set_cell(Vector2i.ZERO, source_id, Vector2i.ZERO)
		Lighting.configure([fixture])
		var lower := Rect2(4, 2, 8, 8)
		var upper := Rect2(4, -20, 8, 8)
		lamp.enabled = false
		var ambient := await _frame()
		lamp.enabled = true
		lamp.position = Vector2(8, 22)
		var front := await _frame()
		lamp.position = Vector2(8, -12)
		var back := await _frame()
		_check(_brightness(front, lower) > _brightness(ambient, lower) + 0.01, "Prop base did not receive front light")
		_check(_brightness(front, upper) > _brightness(ambient, upper) + 0.01, "Tall prop did not receive front light above its cell")
		_check(_brightness(back, lower) <= _brightness(ambient, lower) + 0.004, "Rear light illuminated the prop base")
		_check(_brightness(back, upper) <= _brightness(ambient, upper) + 0.004, "Rear light illuminated the top of the prop face")
		print("Prop source ", source_id, " ambient/front/back at the base: ", [_brightness(ambient, lower), _brightness(front, lower), _brightness(back, lower)])

func _set_wall_tile(atlas: Vector2i) -> void:
	wall.set_cell(Vector2i.ZERO, 0, atlas)
	Lighting._configure_wall(wall)
	wall.update_internals()

func _make_light() -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = lamp_texture
	light.range_item_cull_mask = 3
	light.shadow_item_cull_mask = Lighting.SHADOW_MASK
	light.shadow_enabled = true
	fixture.add_child(light)
	return light

func _frame() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _brightness(image: Image, area: Rect2) -> float:
	var scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var sample := Rect2i((area.position + origin) * scale, area.size * scale)
	var total := 0.0
	for y in range(sample.position.y, sample.end.y):
		for x in range(sample.position.x, sample.end.x):
			total += image.get_pixel(x, y).get_luminance()
	return total / float(sample.get_area())

func _test_generated_seam() -> void:
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.spawn_enemies = false
	dungeon.randomize_seed = false
	root.add_child(dungeon)
	if not is_instance_valid(dungeon.player):
		_check(false, dungeon.last_error)
		dungeon.queue_free()
		return
	dungeon.player.set_physics_process(false)
	dungeon.get_node("WorldEffects/DungeonBlackout").hide()
	for node in dungeon.find_children("*", "PointLight2D", true, false):
		node.enabled = false
	var seam: Dictionary = {}
	for link in dungeon.dungeon_result.links:
		if link.b.scene_file_path.contains("/Straight"):
			seam = link
			break
	_check(not seam.is_empty(), "Generated fixture needs a straight corridor")
	if not seam.is_empty():
		var room_side: Node2D = seam.a
		var port: Dictionary = room_side.get_node("Connections/" + String(seam.a_port)).port_data()
		var normal := Vector2(Alignment.NORMALS[port.direction])
		var contact := room_side.to_global(Vector2(port.cell * Alignment.TILE_SIZE) + Vector2(8, 8)) + normal * 8.0
		var light := dungeon.player.get_node("PointLight2D") as PointLight2D
		light.texture = lamp_texture
		for direction in [normal, -normal]:
			dungeon.player.global_position = contact - direction * 19.0
			dungeon.player.get_node("Camera2D").force_update_scroll()
			light.enabled = false
			var ambient := await _frame()
			var sample_point: Vector2 = dungeon.generated.get_canvas_transform() * (contact + direction * 17.0)
			origin = sample_point.floor()
			var sample := Rect2(-3, -3, 6, 6)
			light.enabled = true
			light.shadow_enabled = true
			var through_seam := _brightness(await _frame(), sample)
			light.shadow_enabled = false
			var unshadowed := _brightness(await _frame(), sample)
			_check(through_seam > _brightness(ambient, sample) + 0.015, "Light did not cross the open room/corridor seam")
			_check(absf(through_seam - unshadowed) < 0.015, "An open gate still cast a shadow")
		print("Rendered room/corridor seam in both directions")
	dungeon.queue_free()
	await process_frame

func _test_generation() -> void:
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.spawn_enemies = false
	dungeon.generate_on_ready = false
	root.add_child(dungeon)
	for seed_value in [2, 6, 13, 13, 42, 101]:
		if not dungeon.regenerate(seed_value):
			_check(false, dungeon.last_error)
			continue
		_check_generated_lighting(dungeon)
	var buttons := dungeon.get_node("DeveloperTools/Window/Margin/Content/Tabs/Dungeon") as Control
	for button_name in ["SameSeed", "NewSeed"]:
		if dungeon.rooms.is_empty():
			break
		var previous_material: Material = dungeon.rooms[0].get_node("Wall").material
		buttons.get_node(button_name).pressed.emit()
		_check(dungeon.rooms[0].get_node("Wall").material != previous_material, "Seed button did not rebuild lighting")
		_check_generated_lighting(dungeon)
	dungeon.queue_free()

func _check_generated_lighting(dungeon: Node) -> void:
	for module in dungeon.rooms + dungeon.corridors:
		var wall_layer: TileMapLayer = module.get_node("Wall")
		_check(wall_layer.tile_set == Lighting.WallTiles and wall_layer.material is ShaderMaterial, "Generated wall has no face lighting")
		_check(module.get_node("Ground").light_mask & Lighting.SHADOW_MASK != 0, "Generated floor does not receive shadows")
		for point in module.get_node("Connections").get_children():
			if point is Module.PointScript:
				var gate: TileMapLayer = module.gate_for(point.name)
				_check((gate.material is ShaderMaterial) == gate.enabled, "Gate lighting disagrees with its open state")
	_check(dungeon.player.get_node("PointLight2D").shadow_enabled, "New player light does not cast shadows")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
