extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func settle() -> void:
	for i in range(5):
		await physics_frame
		await process_frame
func run() -> void:
	create_timer(40).timeout.connect(func(): quit(2))
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	dungeon.room_count = 3
	root.add_child(dungeon)
	check(dungeon.regenerate(42), dungeon.last_error)
	dungeon.player.set_physics_process(false)
	dungeon.player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	check(is_equal_approx(dungeon.player.dash_speed * dungeon.player.dash_duration, 88.0), "Player dash distance was not reduced to 55 percent")
	check(get_nodes_in_group("enemies").is_empty(), "Enemies spawned before room entry")
	var combat = dungeon.rooms.filter(func(room): return room.room_type != &"boss" and room.has_node("MonsterSpawns") and room.get_node("MonsterSpawns").get_used_cells().size() > 0)[0]
	var boss = dungeon.rooms.filter(func(room): return room.room_type == &"boss")[0]
	for room in [combat, boss]:
		if room.room_type == &"boss":
			room.boss_intro_enabled = false
		var states := {}
		for point in room.get_node("Connections").get_children():
			states[point.name] = room.gate_for(point.name).enabled
		var center = (Vector2(room.bounds.position) + Vector2(room.bounds.size) * 0.5) * 16
		dungeon.player.global_position = room.to_global(center)
		await settle()
		check(room.encounter_active and room._enemies_spawned, "Entry did not spawn and lock encounter")
		check(not room._enemies.is_empty(), "Entry spawned no enemies")
		check(not get_nodes_in_group("enemy_spawn_effects").is_empty(), "No spawn effects")
		for enemy in room._enemies:
			check(enemy.process_mode == Node.PROCESS_MODE_DISABLED, "Spawning enemy attacked before materialization")
			enemy.get_node("BTPlayer").active = false
		for point in room.get_node("Connections").get_children():
			check(room.gate_for(point.name).enabled, "Encounter did not close every gate")
			if not states[point.name]:
				var port = point.port_data()
				var outward = Vector2(room.get_door(point.direction).outward())
				dungeon.player.global_position = room.to_global(Vector2(port.cell * 16) + Vector2(8, 11) - outward * 32)
				check(dungeon.player.move_and_collide(outward * 64) != null, "Closed gate was physically passable")
		dungeon.player.global_position = room.to_global(center)
		await create_timer(0.6).timeout
		for enemy in room._enemies:
			check(enemy.process_mode != Node.PROCESS_MODE_DISABLED and is_equal_approx(enemy.modulate.a, 1.0), "Spawn did not activate enemy")
		check(get_nodes_in_group("enemy_spawn_effects").is_empty(), "Spawn effect did not clean up")
		var extra = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
		room.add_child(extra)
		extra.get_node("BTPlayer").active = false
		room.enemy_spawned.emit(extra)
		var initial: Array = room._enemies.duplicate()
		initial.erase(extra)
		for enemy in initial:
			enemy.die()
		await settle()
		check(room.encounter_active, "Room cleared while an enemy was still alive")
		extra.die()
		await settle()
		check(room.encounter_cleared and not room.encounter_active, "Last enemy did not clear room")
		for point in room.get_node("Connections").get_children():
			check(room.gate_for(point.name).enabled == states[point.name], "Clear did not restore original gate state")
		dungeon.player.global_position = Vector2(-3000,-3000)
		await settle()
		dungeon.player.global_position = room.to_global(center)
		await settle()
		check(not room.encounter_active and room._enemies.is_empty(), "Cleared room spawned or locked again")
	check(dungeon.regenerate(42), dungeon.last_error)
	await settle()
	check(get_nodes_in_group("enemies").is_empty(), "Regeneration eagerly spawned enemies")
	dungeon.spawn_enemies = false
	check(dungeon.regenerate(42), dungeon.last_error)
	dungeon.player.set_physics_process(false)
	boss = dungeon.rooms.filter(func(room): return room.room_type == &"boss")[0]
	dungeon.player.global_position = boss.to_global((Vector2(boss.bounds.position) + Vector2(boss.bounds.size) * 0.5) * 16)
	await settle()
	check(not boss.encounter_active and get_nodes_in_group("enemies").is_empty(), "Disabled spawning caused a lock or spawn")
	dungeon.queue_free()
	await process_frame
	print("ROOM ENCOUNTERS failures=",failures," dash/entry-spawn/effect/physical-gates/all-enemies/reentry/regeneration/disabled")
	quit(1 if failures else 0)

