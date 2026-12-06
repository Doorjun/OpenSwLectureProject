extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	create_timer(30, true).timeout.connect(func(): quit(2))
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	dungeon.spawn_enemies = false
	root.add_child(dungeon)
	check(dungeon.regenerate(42), dungeon.last_error)
	var tools = dungeon.get_node("DeveloperTools")
	var selection = dungeon.get_node("AugmentSelection")
	var toggle = selection.get_node("Acquire")
	var tabs = tools.tabs
	check(toggle.text == "개발자 기능" and not tools.window.visible, "Developer entry or initial visibility incorrect")
	toggle.pressed.emit()
	check(tools.window.visible and paused, "Developer button did not open and pause")
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/developer-panel.png")
	toggle.pressed.emit()
	check(not tools.window.visible and not paused, "Developer button did not close and resume")
	toggle.pressed.emit()
	var old_health = dungeon.player.max_health
	tabs.get_node("Augments/Apply").pressed.emit()
	check(dungeon.player.max_health == old_health + 25, "Selected augment was not applied")
	for index in range(tools._augments.size()):
		if not tools._augments[index].repeatable:
			tools.augment_choice.select(index)
			tabs.get_node("Augments/Apply").pressed.emit()
			check(not selection.apply_augment(tools._augments[index]), "Single-use augment applied twice")
			break
	dungeon.player.health = 1
	dungeon.player.cur_stamina = 0
	tabs.get_node("Player/Recover").pressed.emit()
	check(dungeon.player.health == dungeon.player.max_health and dungeon.player.cur_stamina == dungeon.player.max_stamina, "Recovery failed")
	var tenfold = tabs.get_node("Player/TenfoldAttack")
	var target = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	dungeon.generated.add_child(target)
	target.defense = 0
	target.magic_defense = 0
	var target_health: int = target.health
	tenfold.button_pressed = true
	target.take_damage(2, null, Vector2.ZERO, 0, 0, dungeon.player)
	target.take_damage(3, null, Vector2.ZERO, 1, 0, dungeon.player)
	check(target.health == target_health - 50, "Tenfold attack did not multiply physical and magic damage")
	tenfold.button_pressed = false
	target.take_damage(2, null, Vector2.ZERO, 0, 0, dungeon.player)
	check(target.health == target_health - 52, "Disabling tenfold attack did not restore normal damage")
	tenfold.button_pressed = true
	target.queue_free()
	var unlimited = tabs.get_node("Player/UnlimitedStamina")
	unlimited.button_pressed = true
	check(dungeon.player.unlimited_stamina and dungeon.player.cur_stamina == dungeon.player.max_stamina, "Unlimited stamina toggle failed")
	dungeon.player.set_physics_process(false)
	for index in range(8):
		dungeon.player.current_state = 0
		dungeon.player.cur_stamina = 0
		dungeon.player.dash(Vector2.RIGHT)
		check(dungeon.player.current_state == 4 and dungeon.player.cur_stamina == dungeon.player.max_stamina, "Unlimited dash consumed or required stamina")
	unlimited.button_pressed = false
	dungeon.player.current_state = 0
	dungeon.player.cur_stamina = 1
	dungeon.player.dash(Vector2.RIGHT)
	check(dungeon.player.cur_stamina == 0, "Disabling unlimited stamina did not restore cost")
	dungeon.player.current_state = 0
	dungeon.player.dash(Vector2.RIGHT)
	check(dungeon.player.current_state != 4, "Empty stamina allowed a normal dash")
	dungeon.player.move_direction = Vector2.ZERO
	dungeon.player.set_physics_process(true)
	unlimited.button_pressed = true
	var pickup_count = get_nodes_in_group("weapon_pickups").size()
	tabs.get_node("Items/Spawn").pressed.emit()
	tabs.get_node("Items/Random").pressed.emit()
	tabs.get_node("Items/Chest").pressed.emit()
	check(get_nodes_in_group("weapon_pickups").size() == pickup_count + 3, "Item or chest creation failed")
	check(get_nodes_in_group("weapon_chests").size() == 1, "Chest action failed")
	tabs.get_node("Augments/Offer").pressed.emit()
	check(not tools.window.visible and selection.overlay.visible and paused, "Augment offer handoff failed")
	selection._select(selection.cards.get_child(0))
	check(not selection.overlay.visible and not paused, "Augment selection did not resume")
	toggle.pressed.emit()
	var old_level = dungeon.player.level
	tabs.get_node("Player/LevelUp").pressed.emit()
	await process_frame
	check(dungeon.player.level == old_level + 1 and selection.overlay.visible, "Level reward did not open")
	selection._select(selection.cards.get_child(0))
	toggle.pressed.emit()
	var old_player = dungeon.player
	tabs.get_node("Dungeon/SameSeed").pressed.emit()
	check(dungeon.current_seed == 42 and dungeon.player != old_player and not paused, "Same seed regeneration failed")
	check(dungeon.player.unlimited_stamina and unlimited.button_pressed, "Regeneration lost unlimited stamina setting")
	check(dungeon.player.outgoing_damage_multiplier == 10 and tenfold.button_pressed, "Regeneration lost tenfold attack setting")
	toggle.pressed.emit()
	old_player = dungeon.player
	tabs.get_node("Dungeon/NewSeed").pressed.emit()
	check(dungeon.player != old_player and not paused, "New seed regeneration failed")
	toggle.pressed.emit()
	var escape := InputEventAction.new()
	escape.action = "pause"
	escape.pressed = true
	root.push_input(escape)
	check(not tools.window.visible and not paused, "Escape did not close developer window")
	check(not dungeon.get_node("PauseMenuUI").visible, "Escape opened a second pause menu")
	dungeon.get_node("PauseMenuUI").pause()
	tools.toggle()
	check(not tools.window.visible and paused, "Developer window stole an existing pause")
	dungeon.get_node("PauseMenuUI").resume()
	var enemy_paths = tabs.get_node("Dungeon/EnemyPaths")
	var room = dungeon.rooms.back()
	room.spawn_enemies()
	var enemy = room._enemies.front()
	check(not enemy.nav_agent.debug_enabled, "Enemy path debugging was on by default")
	enemy_paths.button_pressed = true
	check(enemy.nav_agent.debug_enabled, "Path toggle did not update the existing enemy")
	check(dungeon.regenerate(42), dungeon.last_error)
	room = dungeon.rooms.back()
	room.spawn_enemies()
	enemy = room._enemies.front()
	check(enemy.nav_agent.debug_enabled, "New enemy did not inherit path debugging")
	enemy_paths.button_pressed = false
	check(not enemy.nav_agent.debug_enabled, "Path toggle did not hide the enemy path")
	var traveler = dungeon.player
	traveler.gold = 37
	var previous_stage: int = dungeon.stage
	toggle.pressed.emit()
	tabs.get_node("Dungeon/BossCorridor").pressed.emit()
	var in_connector := false
	for link in dungeon.dungeon_result.links:
		var connector = link.b if link.a == room else (link.a if link.b == room else null)
		if connector != null and connector.opened_directions.size() == 2:
			var local_cell := Vector2i((connector.to_local(traveler.global_position) / 16.0).floor())
			in_connector = connector.bounds.has_point(local_cell)
			if in_connector:
				break
	check(in_connector and not paused and not room.encounter_active, "Boss corridor teleport did not land outside the encounter")
	toggle.pressed.emit()
	tabs.get_node("Dungeon/NextStage").pressed.emit()
	check(dungeon.stage == previous_stage + 1 and dungeon.player == traveler and traveler.gold == 37 and not paused, "Stage skip did not retain the current player")
	print("DEVELOPER TOOLS failures=", failures, " toggle/augments/items/recovery/level/seed/pause")
	dungeon.queue_free()
	await process_frame
	quit(1 if failures else 0)
