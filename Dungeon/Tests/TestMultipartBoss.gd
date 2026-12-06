extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(60).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var boss = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	boss.automatic_patterns = false
	world.add_child(boss)
	boss.defense = 0
	boss.magic_defense = 0
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(120, 80)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 10000
	player.health = 10000
	boss.target = player
	var areas = [boss.get_node("Hitbox"), boss.get_node("LeftHand/Hitbox"), boss.get_node("RightHand/Hitbox")]
	await physics_frame
	await process_frame
	var query := PhysicsShapeQueryParameters2D.new()
	var detection := CircleShape2D.new()
	detection.radius = 180.0
	query.shape = detection
	query.transform = boss.global_transform
	query.collision_mask = 16
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var overlaps: Array = []
	for result in boss.get_world_2d().direct_space_state.intersect_shape(query):
		overlaps.append(result.collider)
	for area in areas:
		check(overlaps.has(area), "A boss hurtbox is missing from physics queries")
	var effect = load("res://Entity/Player/Weapon/AttackEffect/slash_effect.tscn").instantiate()
	world.add_child(effect)
	effect.position = Vector2(3000,3000)
	effect.hit_effect_scene = null
	for area in areas:
		check(area.owner == boss and area.collision_layer == 16, "Boss part does not share damage owner")
		var before = boss.health
		effect.play_animation(10)
		effect._on_area_entered(area)
		check(boss.health == before - 10, "Boss part did not damage shared HP")
	var before = boss.health
	effect.play_animation(10)
	for area in areas:
		effect._on_area_entered(area)
	check(boss.health == before - 10, "One melee attack hit multiple parts repeatedly")
	effect.queue_free()
	var bullet = load("res://Entity/Player/Weapon/Bullet/Bullet.tscn").instantiate()
	world.add_child(bullet)
	bullet.position = Vector2(3000,3000)
	bullet.set_bullet(10, Vector2.RIGHT, 0, 5, 5)
	bullet.set_physics_process(false)
	before = boss.health
	for area in areas:
		bullet._on_hit_box_area_entered(area)
	check(boss.health == before - 10, "Piercing bullet dealt damage once per part")
	root.get_node("HitStop").cancel()
	bullet.queue_free()
	var shots: Array = []
	world.child_entered_tree.connect(func(node):
		if node.is_in_group("enemy_projectiles"):
			shots.append(node)
	)
	var events: Array = []
	boss.pattern_event.connect(func(index, event): events.append([index,event]))
	for pattern in range(6):
		var shots_before = shots.size()
		var health_before = player.health
		check(boss.request_attack_turn(), "Boss could not acquire attack token")
		check(boss.start_pattern(pattern,true), "Boss could not start pattern %d" % pattern)
		if pattern in [0,3,5]:
			check(not get_nodes_in_group("boss_attack_zones").is_empty(), "Pattern has no warning")
		if pattern == 1:
			await create_timer(0.35).timeout
			check(boss.body_sprite.frame == 4, "Mouth did not fully open using frames 4 and 5")
			await create_timer(3.1).timeout
		else:
			await create_timer(boss.animation_player.get_animation("Attack%02d" % (pattern+1)).length + 0.2).timeout
		check(boss.current_state != boss.State.ATTACKING, "Pattern did not finish")
		check(not boss.get_attack_coordinator().has_token(boss), "Pattern leaked attack token")
		if pattern == 0:
			check(shots.size() - shots_before == 48, "Right-hand slam did not fire 3 rings")
		if pattern == 2:
			check(shots.size() - shots_before == 21, "Tracked fan did not fire 3 volleys")
		if pattern in [0,3,4]:
			check(player.health < health_before, "Warned pattern did not damage player")
		check(boss.body_sprite.frame == 0, "Mouth failed to close after pattern")
		print("PASS Boss pattern ", pattern, " shots=", shots.size() - shots_before)
	var cycle: Array = []
	boss.pattern_started.connect(func(index): cycle.append(index))
	boss.automatic_patterns = true
	boss.attack_speed = 2.0
	boss.right_hand_cooldown = 0.2
	boss.left_hand_cooldown = 0.2
	boss._recovery = 0.0
	await create_timer(12.0).timeout
	check(cycle.size() >= 6, "Automatic AI did not continue choosing patterns")
	for hand in [0,1]:
		var hand_cycle: Array = cycle.filter(func(index): return (0 if index<3 else 1)==hand)
		var first_set: Array = hand_cycle.slice(0,3)
		first_set.sort()
		check(first_set == ([0,1,2] if hand==0 else [3,4,5]), "Hand random set skipped a pattern")
	boss.automatic_patterns = false
	boss.attack_speed = 1.0
	boss.end_attack()
	boss.current_state = boss.State.IDLE
	boss.start_pattern(2,true)
	await create_timer(0.95).timeout
	boss.die()
	await process_frame
	check(get_nodes_in_group("boss_attack_zones").is_empty(), "Boss death left damage zones")
	check(get_nodes_in_group("enemy_projectiles").is_empty(), "Boss death left projectiles")
	await create_timer(0.8).timeout
	check(not is_instance_valid(boss), "Boss death did not remove all parts")
	world.queue_free()
	await process_frame
	print("MULTIPART BOSS failures=",failures," shared-hp/3-hurtboxes/dedup/6-patterns/mouth/token/death")
	quit(1 if failures else 0)
