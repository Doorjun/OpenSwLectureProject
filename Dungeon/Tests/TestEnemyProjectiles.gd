extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize():
	call_deferred("run")
func run():
	create_timer(20).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	var enemy = load("res://Entity/Enemy/Enemy.tscn").instantiate()
	world.add_child(player)
	world.add_child(enemy)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector2(120, 0)
	player.max_health = 10000
	player.health = 10000
	enemy.set_physics_process(false)
	enemy.get_node("BTPlayer").active = false
	enemy.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.position = Vector2(45, 0)
	var names = ["Arrow", "Circle", "Diamond", "Laser"]
	for name in names:
		var bullet = load("res://Entity/Enemy/Projectiles/Enemy%s.tscn" % name).instantiate()
		world.add_child(bullet)
		check(bullet.get_node("Visual/Sprite2D").texture.resource_path == "res://asset/Bullet_%s.png" % name, "Wrong projectile texture")
		check(bullet.hitbox.collision_mask == 32, "Enemy projectile targets wrong faction")
		check(bullet.get_node("RedLight").color.r > bullet.get_node("RedLight").color.g and bullet.get_node("RedLight").energy < 1.0, "Missing subtle red light")
		bullet.position = Vector2(0, -13)
		var player_health = player.health
		var enemy_health = enemy.health
		bullet.set_bullet(10, Vector2.RIGHT, 300, 1.0, 0, 0, 0, enemy)
		await create_timer(0.7).timeout
		check(player.health == player_health - 10 and enemy.health == enemy_health, name + " damage/faction failed")
		check(not bullet.is_active and not bullet.get_node("RedLight").is_visible_in_tree(), "Inactive projectile still lights the floor")
		var wall := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(8, 80)
		shape.shape = rectangle
		wall.position = Vector2(60, -13)
		wall.add_child(shape)
		world.add_child(wall)
		bullet.position = Vector2(0, -13)
		player_health = player.health
		bullet.set_bullet(10, Vector2.RIGHT, 300, 1.0, 0, 0, 0, enemy)
		await create_timer(0.4).timeout
		check(not bullet.is_active and bullet.position.x <= 60 and player.health == player_health, name + " crossed wall")
		wall.queue_free()
		bullet.position = Vector2(0, -100)
		bullet.set_bullet(10, Vector2.UP, 0, 0.03)
		await create_timer(0.1).timeout
		check(not bullet.is_active, name + " did not expire")
		check(absf(angle_difference(bullet.global_rotation, Vector2.UP.angle())) < 0.001, "Direction was not applied")
		bullet.queue_free()
		await process_frame
		print("PASS ", name, " texture/player-only/glow/wall/expiry")
	enemy.position = Vector2(3000, 3000)
	var first = null
	for index in range(5):
		enemy.equipped_weapon.key_shoot_bullet(100, 0, 0.5)
		var active = enemy.equipped_weapon.bullets.filter(func(projectile): return projectile.is_active)
		check(active.size() == 1, "Weapon volley did not activate exactly one projectile")
		var bullet = active[0]
		check(bullet.scene_file_path.ends_with("Enemy%s.tscn" % names[index % 4]), "Weapon enemy projectile cycle failed")
		check(bullet.hitbox.collision_mask == 32, "Weapon projectile lost enemy mask")
		if index == 0: first = bullet
		if index == 4: check(bullet == first, "Weapon projectile pooling failed")
		bullet.deactivate()
	var soldier = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
	world.add_child(soldier)
	soldier.position = Vector2(3000, 3000)
	soldier.set_physics_process(false)
	soldier.get_node("BTPlayer").active = false
	soldier.target = player
	soldier.attack_direction = Vector2.RIGHT
	for name in names:
		soldier._shoot_projectile()
		var bullet = world.get_child(world.get_child_count() - 1)
		check(bullet.scene_file_path.ends_with("SoldierArrow.tscn"), "Soldier did not fire an arrow")
		bullet.deactivate()
	await process_frame
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("ENEMY PROJECTILES failures=", failures)
	quit(1 if failures else 0)
