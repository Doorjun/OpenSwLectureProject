extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(20).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	var enemy = load("res://Entity/Enemy/TinyRPG/Orc.tscn").instantiate()
	world.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.get_node("BTPlayer").active = false
	for actor in [player,enemy]:
		check(actor.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING, "Entity uses grounded movement")
		check(actor.platform_floor_layers == 0 and actor.platform_wall_layers == 0, "Entity follows moving platforms")
	for direction in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2(1,1).normalized()]:
		player.position = Vector2.ZERO
		enemy.position = direction * 15.0
		for i in range(6):
			await physics_frame
			player.update_movement(direction)
		check(player.get_slide_collision_count() > 0, "Actor collision was removed")
		check(not player.is_on_floor(), "Monster contact classified as floor")
		for i in range(6):
			await physics_frame
			enemy.update_movement(direction)
			player.update_movement(direction)
			check(player.get_platform_velocity().is_zero_approx(), "Player inherited monster velocity")
		var start = player.position
		for i in range(12):
			await physics_frame
			enemy.update_movement(direction)
			player.update_movement(-direction)
		check((player.position-start).dot(-direction) > player.move_speed * 0.16, "Player could not move away from monster")
		check(enemy.get_platform_velocity().is_zero_approx(), "Monster inherited player velocity")
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.shape.size = Vector2(10,200)
	wall.position = Vector2(50,0)
	wall.add_child(collision)
	world.add_child(wall)
	enemy.position = Vector2(500,500)
	player.position = Vector2.ZERO
	for i in range(30):
		await physics_frame
		player.update_movement(Vector2.RIGHT)
	check(player.position.x < 45, "Floating movement crossed solid wall")
	player.cur_stamina = player.max_stamina
	player.dash(Vector2.LEFT)
	var start = player.position
	for i in range(12):
		await physics_frame
		player.update_dash(1.0/60.0)
	check(player.position.x < start.x - 70, "Dash away from contact regressed")
	world.queue_free()
	await process_frame
	print("ACTOR CONTACT failures=",failures," floating/no-platform-carry/5-directions/solid-collision/wall/dash")
	quit(1 if failures else 0)
