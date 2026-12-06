extends SceneTree
var failures := 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(15).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	player.class_data = load("res://Entity/Player/Classes/Swordsman.tres")
	world.add_child(player)
	player.position = Vector2.ZERO
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.strength = 20
	player.attack_direction = Vector2.RIGHT
	var targets: Array = []
	for position in [Vector2(80,0),Vector2(70,30),Vector2(-70,0),Vector2(125,0)]:
		var enemy = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
		world.add_child(enemy)
		enemy.position = position
		enemy.get_node("BTPlayer").active = false
		enemy.set_physics_process(false)
		enemy.health = 1000
		enemy.max_health = 1000
		enemy.defense = 0
		enemy.hit_knockback_power = 0
		targets.append(enemy)
	var enemy_bullets: Array = []
	for position in [Vector2(70,-16),Vector2(-50,-16)]:
		var bullet = load("res://Entity/Enemy/Projectiles/EnemyCircle.tscn").instantiate()
		world.add_child(bullet)
		bullet.position = position
		bullet.set_bullet(10,Vector2.LEFT,0,3)
		enemy_bullets.append(bullet)
	var friendly = load("res://Entity/Player/Weapon/Bullet/Bullet.tscn").instantiate()
	world.add_child(friendly)
	friendly.position = Vector2(35,-16)
	friendly.hitbox.collision_mask = 16
	friendly.set_bullet(10,Vector2.RIGHT,0,3,0,0,0,player)
	check(InputMap.action_get_events("class_skill")[0].physical_keycode == KEY_Q,"Default class skill binding is not Q")
	check(player.use_class_skill(),"Swordsman could not cast Q skill")
	check(is_equal_approx(player.class_skill_time_left,8.0),"Skill cooldown not started")
	check(not player.use_class_skill(),"Cooldown permitted duplicate cast")
	await create_timer(0.65).timeout
	check(targets[0].health==900 and targets[1].health==900,"Large slash did not deal strength*500% exactly once")
	check(targets[2].health==1000 and targets[3].health==1000,"Slash hit behind player or outside range")
	check(not enemy_bullets[0].is_active and enemy_bullets[1].is_active,"Slash projectile block cone failed")
	check(friendly.is_active,"Slash destroyed a friendly projectile")
	check(get_nodes_in_group("player_skill_effects").is_empty(),"Skill effect did not clean up")
	check(player.current_state!=player.State.ATTACKING,"Cast did not restore player state")
	check(not player.use_class_skill(),"Skill ignored cooldown after effect finished")
	player.class_skill_time_left = 0.05
	await create_timer(0.1).timeout
	player.attack_direction = Vector2.LEFT
	check(player.use_class_skill(),"Cooldown did not recover")
	await create_timer(0.6).timeout
	check(targets[2].health==900,"Slash did not turn with aim")
	friendly.deactivate()
	for bullet in enemy_bullets:
		bullet.deactivate()
	var boss = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	boss.automatic_patterns = false
	world.add_child(boss)
	boss.position = Vector2(80,0)
	boss.defense = 0
	var boss_mode = boss.process_mode
	root.get_node("HitStop").play(boss, 0.2)
	check(boss.process_mode == boss_mode, "Boss was frozen by hit stop")
	player.class_skill_time_left = 0
	player.attack_direction = Vector2.RIGHT
	player.use_class_skill()
	await create_timer(0.6).timeout
	check(boss.health==boss.max_health-100,"Skill hit shared boss HP once per part")
	boss.position = Vector2(140,0)
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.shape.size = Vector2(8,300)
	wall.add_child(collision)
	wall.position = Vector2(50,0)
	world.add_child(wall)
	var protected_bullet = load("res://Entity/Enemy/Projectiles/EnemyCircle.tscn").instantiate()
	world.add_child(protected_bullet)
	protected_bullet.position = Vector2(80,-16)
	protected_bullet.set_bullet(10,Vector2.LEFT,0,3)
	player.class_skill_time_left = 0
	player.use_class_skill()
	await create_timer(0.6).timeout
	check(boss.health==boss.max_health-100 and protected_bullet.is_active,"Skill damaged or blocked through wall")
	player.get_node("HUD")._process(0)
	check(player.get_node("HUD/SkillSlot/IconFrame/KeyBadge/Key").text=="Q","HUD skill binding leaked technical text")
	player.class_skill_time_left = 0
	player.current_state = player.State.DEAD
	check(not player.use_class_skill(),"Dead player cast class skill")
	var archer = load("res://Entity/Player/Player.tscn").instantiate()
	archer.class_data = load("res://Entity/Player/Classes/Archer.tres")
	world.add_child(archer)
	archer.set_physics_process(false)
	check(archer.use_class_skill() and archer.class_skill_time_left==12.0,"Archer Q skill is not configured")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("SWORD SKILL failures=",failures," Q/500-percent/cone/single-hit/hostile-block/cooldown/aim/cleanup/archer")
	quit(1 if failures else 0)
