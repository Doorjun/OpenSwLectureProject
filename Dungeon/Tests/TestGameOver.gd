extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(20, true).timeout.connect(func(): quit(2))
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	root.add_child(dungeon)
	dungeon.player_class = load("res://Entity/Player/Classes/Archer.tres")
	dungeon.regenerate(42)
	var screen = dungeon.get_node("GameOver")
	var player = dungeon.player
	player.set_physics_process(false)
	var abandoned_room = dungeon.rooms.back()
	abandoned_room.boss_intro_enabled = false
	abandoned_room.clear_chest_chance = 1.0
	abandoned_room._start_encounter(player)
	check(abandoned_room.encounter_active, "Retry fixture did not start a boss encounter")
	check(not screen.active and not screen._overlay.visible, "Game over visible before death")
	player.level = 5
	screen.elapsed = 125
	player.die()
	check(screen.active and screen._retry_button.disabled, "Death did not begin game over")
	check(not dungeon.get_node("PauseMenuUI").listen_for_pause_action, "Pause menu can open over game over")
	await create_timer(1.1, true).timeout
	check(paused and not screen._retry_button.disabled, "Game over did not pause and enable actions")
	check(screen._stats.text.contains("05") and screen._stats.text.contains("레벨 5"), "Run stats incorrect")
	check(not is_instance_valid(player), "Player death animation did not finish")
	check(root.get_camera_2d() == screen._camera, "Death camera was lost")
	screen._retry()
	check(not paused and not screen.active and not screen._overlay.visible, "Retry did not reset game over")
	check(dungeon.current_seed == 42 and dungeon.player.class_data == load("res://Entity/Player/Classes/Archer.tres"), "Retry changed seed/class")
	check(dungeon.player.health == dungeon.player.max_health and dungeon.player.level == 1, "Retry did not create a fresh player")
	check(dungeon.get_node("PauseMenuUI").listen_for_pause_action, "Retry did not restore pause menu")
	await process_frame
	var detached = dungeon.boss_room_scene.instantiate()
	detached.encounter_active = true
	detached.clear_chest_chance = 1.0
	detached._finish_encounter()
	check(not detached.encounter_cleared, "A detached room processed encounter rewards")
	detached.free()
	dungeon.spawn_enemies = true
	dungeon.regenerate(42)
	dungeon.player.set_physics_process(false)
	var boss_room = dungeon.rooms.filter(func(room): return room.room_type == &"boss")[0]
	boss_room._start_encounter(dungeon.player)
	check(boss_room.intro_active, "Boss intro fixture did not start")
	dungeon.player.die()
	await create_timer(1.1, true).timeout
	check(screen.active and paused, "Second death was not handled")
	check(not boss_room.intro_active and root.get_camera_2d() == screen._camera, "Death during boss intro lost game-over camera")
	current_scene = dungeon
	screen._return_title()
	await process_frame
	await process_frame
	check(not paused and current_scene != dungeon and current_scene.scene_file_path == "res://UI/Title/Title.tscn", "Return to title failed")
	print("GAME OVER failures=", failures, " death/stats/pause/camera/retry/class/second-death/title")
	quit(1 if failures else 0)
