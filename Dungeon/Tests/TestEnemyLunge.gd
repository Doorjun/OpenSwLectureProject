extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func advance(enemy, frames: int = 48) -> void:
	for tick in range(frames):
		await physics_frame
		enemy._physics_process(1.0 / 60.0)

func run() -> void:
	create_timer(70).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	for name in ["Soldier", "Orc", "Demon", "BloodMonster"]:
		var enemy = load("res://Entity/Enemy/TinyRPG/%s.tscn" % name).instantiate()
		world.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.get_node("BTPlayer").active = false
		for index in range(2):
			enemy.current_state = enemy.State.IDLE
			enemy.body_sprite.stop()
			enemy._attack_index = index
			var direction := Vector2.RIGHT if index == 0 else Vector2(-1, -1).normalized()
			enemy.attack_direction = direction
			var start = enemy.position
			check(enemy.attack(), name + " could not start melee")
			await advance(enemy, 12)
			check(enemy.position == start, name + " moved during windup")
			check(enemy._warning.visible, name + " missing windup warning")
			check(enemy._warning.modulate.a > 0 and enemy._warning.modulate.a < 0.5, name + " warning is not translucent")
			check(enemy._warning.texture.resource_path == "res://asset/Red_Box.png", name + " warning uses wrong texture")
			check(is_equal_approx(enemy._warning_duration, 0.6), name + " windup was not doubled")
			var size = enemy._warning.size
			check(enemy._warning is NinePatchRect and enemy._warning.scale == Vector2.ONE and enemy._warning.patch_margin_left == 1, name + " warning border scales")
			check(size.is_equal_approx(Vector2(enemy.attack_range + 12, enemy.melee_attack_width)), name + " warning does not cover strike sweep")
			await advance(enemy, 36)
			check(not enemy._warning.visible, name + " warning remained after strike")
			check(enemy.position.distance_to(start + direction * 12) < 0.1, name + " melee lunge distance/direction incorrect")
			enemy.end_attack()
		enemy.current_state = enemy.State.IDLE
		enemy.body_sprite.stop()
		enemy._attack_index = 0
		enemy.attack_direction = Vector2.RIGHT
		enemy.attack_speed = 2
		var start = enemy.position
		enemy.attack()
		await advance(enemy)
		check(absf(enemy.position.x - start.x - 12) < 0.1, name + " attack speed changed lunge distance")
		enemy.end_attack()
		enemy.attack_speed = 1
		enemy.current_state = enemy.State.IDLE
		enemy.body_sprite.stop()
		enemy._attack_index = 0
		enemy.attack()
		await advance(enemy, 2)
		enemy.take_damage(1)
		start = enemy.position
		await advance(enemy)
		check(enemy.position == start and enemy._lunge_time_left == 0, name + " hurt did not stop lunge")
		check(not enemy._warning.visible, name + " hurt left warning visible")
		if name == "Soldier":
			enemy.current_state = enemy.State.IDLE
			enemy.body_sprite.stop()
			enemy._attack_index = 2
			start = enemy.position
			enemy.attack()
			await advance(enemy)
			check(enemy.position == start, "Bow attack lunged")
		enemy.current_state = enemy.State.IDLE
		enemy.body_sprite.stop()
		enemy._attack_index = 0
		enemy.position = Vector2.ZERO
		enemy.attack_direction = Vector2.RIGHT
		var wall := StaticBody2D.new()
		var collision := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(10, 100)
		collision.shape = rectangle
		wall.position = Vector2(20, 0)
		wall.add_child(collision)
		world.add_child(wall)
		await physics_frame
		enemy.attack()
		await advance(enemy)
		check(enemy.position.x > 0 and enemy.position.x < 8.1, name + " lunge passed through wall")
		wall.queue_free()
		enemy.queue_free()
		await process_frame
		print("PASS ", name, " melee/direction/speed/hurt/wall/ranged")
	var generic = load("res://Entity/Enemy/Enemy.tscn").instantiate()
	var bow = generic.get_node("wood_bow")
	generic.remove_child(bow)
	bow.free()
	var sword = load("res://Entity/Player/Weapon/Sword.tscn").instantiate()
	generic.add_child(sword)
	generic.equipped_weapon = sword
	world.add_child(generic)
	generic.set_physics_process(false)
	generic.get_node("BTPlayer").active = false
	sword.process_mode = Node.PROCESS_MODE_DISABLED
	generic.attack_direction = Vector2.RIGHT
	generic.attack()
	sword.key_play_attack_effect1()
	await advance(generic)
	check(absf(generic.position.x - 12) < 0.1, "Weapon-based enemy melee did not lunge")
	generic.queue_free()
	await process_frame
	var ranged = load("res://Entity/Enemy/Enemy.tscn").instantiate()
	world.add_child(ranged)
	ranged.set_physics_process(false)
	ranged.get_node("BTPlayer").active = false
	ranged.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	ranged.attack_direction = Vector2.RIGHT
	ranged.attack()
	await advance(ranged)
	check(ranged.position == Vector2.ZERO, "Weapon-based ranged enemy lunged")
	world.queue_free()
	await process_frame
	print("ENEMY LUNGE failures=", failures)
	quit(1 if failures else 0)

