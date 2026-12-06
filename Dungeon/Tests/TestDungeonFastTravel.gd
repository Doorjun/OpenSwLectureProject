extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	dungeon.spawn_enemies = false
	root.add_child(dungeon)
	current_scene = dungeon
	assert(dungeon.regenerate(42))
	var player = dungeon.player
	player.set_physics_process(false)
	var map = dungeon.get_node("DungeonUI/DungeonMap")
	await physics_frame
	await physics_frame
	map.show()
	var original: Vector2 = player.global_position
	assert(not map.try_fast_travel(1))
	map.map_data._reveal_room(1)
	assert(not map.try_fast_travel(1))
	dungeon.rooms[1].encounter_cleared = true
	dungeon.rooms[0].encounter_active = true
	assert(not map.try_fast_travel(1))
	dungeon.rooms[0].encounter_active = false
	player.current_state = player.State.DASHING
	assert(not map.try_fast_travel(1))
	player.current_state = player.State.IDLE
	var center: Vector2 = map._map_transform(map._panel_rect()) * Rect2(map.map_data.room_rects[1]).get_center()
	assert(map._room_at(center) == 1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = map.get_global_transform_with_canvas() * center
	Input.action_press("attack")
	root.push_input(click, true)
	await process_frame
	await process_frame
	assert(not player.global_position.is_equal_approx(original))
	assert(map.map_data.current_room == 1 and not map.visible)
	assert(player.velocity.is_zero_approx() and player.knockback_velocity.is_zero_approx())
	player.update_input()
	assert(player.current_state != player.State.ATTACKING)
	Input.action_release("attack")
	player.update_input()
	assert(not player._attack_input_blocked_until_release)
	Input.action_press("attack")
	player.update_input()
	assert(player.current_state == player.State.ATTACKING)
	Input.action_release("attack")
	assert(not paused)
	print("PASS: visited+cleared eligibility, encounter/dash lock, map hit testing, actual click teleport and motion/input cleanup")
	quit()
