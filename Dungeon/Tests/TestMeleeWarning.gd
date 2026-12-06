extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var enemy = load("res://Entity/Enemy/TinyRPG/Demon.tscn").instantiate()
	world.add_child(enemy)
	enemy.get_node("BTPlayer").active = false
	enemy.set_physics_process(false)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.health = 1000
	enemy.target = player
	for direction in [Vector2.RIGHT, Vector2(1,1).normalized(), Vector2.LEFT]:
		player.position = Vector2(1000, 1000)
		await physics_frame
		await process_frame
		enemy.current_state = enemy.State.IDLE
		enemy.attack_direction = direction
		enemy.attack_with_animation(&"Attack01", 90, 0.3)
		check(enemy._warning is NinePatchRect and enemy._warning.scale == Vector2.ONE, "Warning is not an unscaled nine patch")
		var bounds: Rect2 = enemy._melee_sweep_rect
		check(bounds.size.is_equal_approx(Vector2(enemy.attack_range + 90, enemy.melee_attack_width)), "Warning sweep dimensions differ from melee geometry")
		player.position = Vector2(20, enemy.melee_attack_width * 0.5 + 1).rotated(direction.angle())
		var before = player.health
		enemy.on_animation_attack_hit(&"Attack01")
		check(player.health == before, "Attack damaged target outside warning width")
		player.position = Vector2(20, enemy.melee_attack_width * 0.5 - 1).rotated(direction.angle())
		enemy._try_melee_hit()
		check(player.health == before - enemy.strength, "Attack missed target inside warning")
		enemy._try_melee_hit()
		check(player.health == before - enemy.strength, "Attack hit twice")
		root.get_node("HitStop").cancel()
		enemy.end_attack()
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(10,100)
	wall.add_child(shape)
	wall.position = Vector2(50,0)
	world.add_child(wall)
	await physics_frame
	enemy.attack_direction = Vector2.RIGHT
	enemy.attack_with_animation(&"Attack01", 90, 0.3)
	check(enemy._warning.size.x <= 45.1, "Warning extends through forward wall")
	enemy.die()
	check(not enemy._warning.visible, "Death left warning visible")
	world.queue_free()
	await process_frame
	print("MELEE WARNING failures=", failures, " nine-patch/rotated-boundaries/single-hit/wall/death")
	quit(1 if failures else 0)

