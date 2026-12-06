extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(30).timeout.connect(func(): quit(2))
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	root.add_child(dungeon)
	check(dungeon.regenerate(42), dungeon.last_error)
	var player = dungeon.player
	player.set_physics_process(false)
	var room = dungeon.rooms.filter(func(r): return r.room_type == &"boss")[0]
	room._start_encounter(player)
	check(room.intro_active and room.encounter_active, "Boss entry did not begin introduction")
	var boss = room._enemies.filter(func(e): return e.get_meta(&"is_boss", false))[0]
	var camera = player.get_node("Camera2D")
	check(root.get_camera_2d() != camera, "Introduction did not take camera")
	for point in room.get_node("Connections").get_children():
		check(room.gate_for(point.name).enabled, "Introduction did not seal gates")
	await create_timer(1.0).timeout
	check(player.process_mode == Node.PROCESS_MODE_DISABLED and boss.process_mode == Node.PROCESS_MODE_DISABLED, "Actors resumed during introduction")
	check(root.get_camera_2d().global_position.distance_to(boss.global_position + Vector2(0, -30)) < 2, "Camera did not focus on boss")
	check(boss.active_pattern == -1, "Boss attacked during introduction")
	paused = true
	var elapsed = room._intro.elapsed
	await create_timer(0.15, true).timeout
	check(is_equal_approx(elapsed, room._intro.elapsed), "Pause did not suspend introduction")
	paused = false
	while room.intro_active:
		await process_frame
	check(root.get_camera_2d() == camera, "Camera was not restored")
	check(player.process_mode != Node.PROCESS_MODE_DISABLED and boss.process_mode != Node.PROCESS_MODE_DISABLED, "Actors were not restored")
	check(player.get_node("HUD").visible and boss.get_node("BossHealth").visible, "HUD was not restored")
	room._start_encounter(player)
	check(not room.intro_active, "Introduction replayed")
	check(dungeon.regenerate(42), dungeon.last_error)
	player = dungeon.player
	player.set_physics_process(false)
	room = dungeon.rooms.filter(func(r): return r.room_type == &"boss")[0]
	room._start_encounter(player)
	check(room.intro_active, "New room did not reset introduction")
	room._intro.finish_now()
	await create_timer(0.6).timeout
	check(not room.intro_active and room._enemies[0].process_mode != Node.PROCESS_MODE_DISABLED, "Early completion broke spawn activation")
	check(dungeon.regenerate(42), dungeon.last_error)
	room = dungeon.rooms.filter(func(r): return r.room_type == &"boss")[0]
	room._start_encounter(dungeon.player)
	dungeon.queue_free()
	await process_frame
	await process_frame
	print("BOSS INTRO failures=", failures)
	quit(1 if failures else 0)
