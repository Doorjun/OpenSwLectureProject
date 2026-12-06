extends SceneTree
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const Traversal = preload("res://Dungeon/Tests/TraversalChecks.gd")
var failures := 0
var total_steps := 0
var total_seams := 0
var total_gates := 0
var total_caps := 0
var physical_runs := 0

func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	create_timer(90).timeout.connect(func(): push_error("Test timeout"); quit(2))
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	dungeon.spawn_enemies = false
	root.add_child(dungeon)
	verify_invalid_modules()
	for seed_value in range(24):
		if not dungeon.regenerate(seed_value):
			check(false, dungeon.last_error)
			continue
		await traverse(dungeon)
	dungeon.room_count = 8
	check(dungeon.regenerate(2026), "8-room generation failed")
	await traverse(dungeon)
	var first := signature(dungeon)
	check(dungeon.regenerate(2026), "Same seed regeneration failed")
	dungeon.player.set_physics_process(false)
	dungeon.player.set_process(false)
	await physics_frame
	await physics_frame
	check(signature(dungeon) == first, "Same seed changed module geometry or placement")
	check(get_nodes_in_group("player").size() == 1, "Regeneration duplicated player")
	var old_world = dungeon.generated
	var scenes: Array[PackedScene] = dungeon.corridor_scenes.duplicate()
	dungeon.corridor_scenes.assign([load("res://Dungeon/Authored/Corridors/DeadEndNorth.tscn")])
	check(not dungeon.regenerate(1) and dungeon.generated == old_world, "Impossible connector configuration destroyed existing world")
	dungeon.corridor_scenes = scenes
	await verify_combat(dungeon)
	print("DUNGEON RESULT failures=", failures, " physics_runs=", physical_runs, " swept_cells=", total_steps, " seam_lane_sweeps=", total_seams, " closed_gates=", total_gates, " end_caps=", total_caps)
	dungeon.queue_free()
	await process_frame
	quit(1 if failures else 0)

func traverse(dungeon: Node) -> void:
	dungeon.player.set_physics_process(false)
	dungeon.player.set_process(false)
	await physics_frame
	await physics_frame
	var result: Dictionary = await Traversal.new().run(self, dungeon.dungeon_result, dungeon.player)
	failures += result.failures
	total_steps += result.steps
	total_seams += result.seams
	total_gates += result.closed_gates
	total_caps += result.end_caps
	physical_runs += 1
	check(dungeon.layout.edges.size() == dungeon.rooms.size() - 1, "Wrong connector count")
	check(dungeon.corridors.size() == dungeon.layout.edges.size() + dungeon.layout.caps.size(), "Extra corridor instances")

func signature(dungeon: Node) -> String:
	var values: Array = [dungeon.layout]
	for module in dungeon.rooms + dungeon.corridors:
		values.append([module.scene_file_path, module.transform])
		for layer in module.tile_layers(): values.append([layer.tile_map_data.hex_encode(), layer.transform, layer.enabled])
	return str(values)

func verify_invalid_modules() -> void:
	var catalog := Catalog.new()
	var module = load("res://Dungeon/Authored/Corridors/StraightHorizontal.tscn").instantiate()
	check(not catalog.describe(module, false).has("error"), "Valid authored module rejected")
	var port: Dictionary = module.get_node("Connections/West").port_data()
	var original_origin := Alignment.attach_origin(Vector2i.ZERO, {"direction": 1, "cell": Vector2i(42, 14), "width": 3}, port)
	var gate: TileMapLayer = module.gate_for(&"West")
	gate.position.y += 16
	check(Alignment.attach_origin(Vector2i.ZERO, {"direction": 1, "cell": Vector2i(42, 14), "width": 3}, module.get_node("Connections/West").port_data()) == original_origin, "Gate transform influenced module placement")
	check(catalog.describe(module, false).has("error"), "Misplaced Gate accepted")
	gate.position.y -= 16
	var wall: TileMapLayer = module.get_node("Wall")
	wall.set_cell(Vector2i(0, 1), 0, Vector2i(1, 1))
	check(catalog.describe(module, false).has("error"), "Permanent wall across port width accepted")
	wall.erase_cell(Vector2i(0, 1))
	for y in range(1, 4): wall.set_cell(Vector2i(6, y), 0, Vector2i(1, 1))
	check(catalog.describe(module, false).has("error"), "Disconnected corridor interior accepted")
	module.free()

func verify_combat(dungeon: Node) -> void:
	var player = dungeon.player
	player.position = dungeon.rooms[0].position + dungeon.rooms[0].get_node("PlayerSpawn").position
	var original_position: Vector2 = player.position
	Input.action_press("move_down")
	# Input is collected after Entity movement in the current Player implementation.
	for frame in range(3):
		player._physics_process(1.0 / 60.0)
	check(player.position.y > original_position.y, "Player movement regressed")
	player.dash()
	check(player.cur_stamina == 2.0, "Dash stamina cost regressed")
	for step in range(10):
		player.update_dash(0.016)
	Input.action_release("move_down")
	check(player.position.y > original_position.y + 50.0, "Dash failed in room")
	player.position = original_position
	player.take_damage(10)
	player.get_node("HUD")._process(0.0)
	check(player.health == 90 and player.get_node("HUD").health_bar.value == 90, "HP HUD or damage regressed")
	var enemy = load("res://Entity/Enemy/Enemy.tscn").instantiate()
	enemy.position = original_position + Vector2(96, 0)
	dungeon.generated.add_child(enemy)
	enemy.set_physics_process(false)
	var effect_scene := load("res://Entity/Player/Weapon/AttackEffect/punch_effect.tscn") as PackedScene
	if effect_scene == null:
		check(false, "Current punch effect scene could not load")
		enemy.queue_free()
		return
	var effect = effect_scene.instantiate()
	effect.position = enemy.position
	dungeon.generated.add_child(effect)
	effect.play_animation()
	await create_timer(0.15).timeout
	check(enemy.health == enemy.max_health - effect.damage, "Punch failed to damage enemy")
	effect.queue_free()
	await process_frame
	enemy.position = original_position - Vector2(32, 0)
	var enemy_health: int = enemy.health
	var player_health: int = player.health
	enemy.set_physics_process(true)
	await create_timer(0.45).timeout
	check(player.health == player_health - enemy.strength, "Enemy weapon failed to damage player")
	check(enemy.health == enemy_health, "Enemy weapon damaged its wielder")
	enemy.queue_free()
	check(player.get_node("Camera2D").is_current(), "Player camera is not active")
	print("PASS: movement, dash, HP HUD, punch, enemy weapon and active camera")
