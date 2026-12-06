extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(35).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var boss = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	world.add_child(boss)
	boss.attack_speed = 4.0
	boss.right_hand_cooldown = 0.2
	boss.left_hand_cooldown = 0.2
	boss._pattern_rng.seed = 9125
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector2(200,80)
	player.max_health = 100000
	player.health = 100000
	boss.target = player
	check(boss.collision_layer == 0 and boss.collision_mask == 0 and boss.get_node("CollisionShape2D").disabled, "Boss still has solid collision")
	for path in ["Hitbox","LeftHand/Hitbox","RightHand/Hitbox"]:
		check(boss.get_node(path).collision_layer == 16 and boss.get_node(path).monitorable, "Boss hurtbox was disabled")
	for i in range(6):
		var clip := StringName("Attack%02d" % (i+1))
		check(boss.animation_tree.tree_root.has_node(clip) and boss.animation_player.has_animation(clip), "Pattern missing animation state: " + clip)
	var patterns: Array = []
	boss.pattern_started.connect(func(index):
		patterns.append(index)
		check(boss.animation_playback.get_current_node() == StringName("Attack%02d" % (index+1)) if index<3 else boss.get_node("LeftAnimationPlayer").current_animation == StringName("Attack%02d" % (index+1)), "Pattern did not enter its animation state")
	)
	var bt = boss.get_node("BTPlayer")
	check(bt.active and bt.behavior_tree.resource_path == "res://Entity/Enemy/Boss/AI/BossAI.tres", "Boss is not using its behavior tree")
	bt.active = false
	await create_timer(1.0).timeout
	check(patterns.is_empty(), "Boss scheduled patterns with BTPlayer disabled")
	bt.active = true
	await create_timer(16.0).timeout
	check(patterns.size() >= 12, "Boss stopped after first pattern set")
	for hand in [0,1]:
		var series: Array = patterns.filter(func(index): return (0 if index<3 else 1)==hand)
		for offset in [0,3]:
			var bag: Array = series.slice(offset,offset+3)
			bag.sort()
			check(bag == ([0,1,2] if hand==0 else [3,4,5]), "Hand random set skipped patterns")
		for i in range(1,series.size()):
			check(series[i] != series[i-1], "Hand repeated its previous pattern")
	boss.target = null
	await physics_frame
	await process_frame
	check(boss.target == player, "Boss failed to reacquire living player")
	boss.automatic_patterns = false
	boss.end_attack()
	boss.update_animation()
	boss.start_pattern(1,true)
	boss.animation_tree.active = false
	await create_timer(1.2).timeout
	check(boss.current_state != boss.State.ATTACKING and not boss.get_attack_coordinator().has_token(boss), "Stalled animation kept attack/token forever")
	boss.automatic_patterns = true
	var count = patterns.size()
	await create_timer(2).timeout
	check(patterns.size() > count, "Boss did not recover from stalled animation")
	# A player hit stop temporarily removes its body from the physics space.
	root.get_node("HitStop").cancel_for(player)
	player.position = Vector2(-80,0)
	await physics_frame
	var body_hit = player.move_and_collide(Vector2(160,0))
	check(body_hit == null or body_hit.get_collider() != boss, "Player cannot walk through boss")
	player.die()
	await create_timer(1.1).timeout
	count = patterns.size()
	await create_timer(1.2).timeout
	check(patterns.size() == count, "Boss attacked dead player")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("BOSS RANDOM AI failures=",failures," patterns=",patterns," no-body-collision/6-states/repeated-sets/reacquire/stall-recovery")
	quit(1 if failures else 0)
