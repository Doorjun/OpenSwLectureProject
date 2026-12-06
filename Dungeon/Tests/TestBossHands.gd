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
	var boss = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	boss.automatic_patterns = false
	world.add_child(boss)
	boss.attack_speed = 2.0
	boss.right_hand_cooldown = 2.0
	boss.left_hand_cooldown = 3.0
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(180,80)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 100000
	player.health = 100000
	boss.target = player
	check(boss.request_attack_turn(),"Could not acquire token")
	check(boss.start_pattern(1) and boss.start_pattern(4),"Hands cannot run simultaneously")
	check(boss._hand_patterns.size()==2,"Both hands are not active")
	check(not boss.start_pattern(0),"Right hand started a second concurrent action")
	await create_timer(1.85).timeout
	check(not boss.is_pattern_active(1) and boss.is_pattern_active(4),"Finishing right hand cancelled left hand")
	check(boss._hand_cooldowns[0]>1.5 and boss._hand_cooldowns[1]==0,"Right cooldown affected the active left hand")
	check(boss.get_attack_coordinator().has_token(boss),"Right finish released shared token during left attack")
	check(not boss.start_pattern(2),"Right cooldown was ignored")
	await create_timer(1.6).timeout
	check(boss._hand_patterns.is_empty(),"Left hand did not finish independently")
	check(boss._hand_cooldowns[1]>2.5 and boss._hand_cooldowns[0]<1.1,"Hands did not preserve separate cooldowns")
	check(not boss.get_attack_coordinator().has_token(boss),"Both hands finished without releasing token")
	await create_timer(1.2).timeout
	check(boss.start_pattern(2),"Right hand remained blocked by left cooldown")
	check(not boss.start_pattern(3),"Left cooldown expired with right cooldown")
	await create_timer(1.9).timeout
	check(boss.start_pattern(3),"Left hand did not become ready independently")
	boss.end_attack()
	var shots := [0]
	var counts := {0:0,5:0}
	boss.projectile_fired.connect(func(_o,_d,_s): shots[0]+=1)
	boss.pattern_event.connect(func(index,_event):
		if counts.has(index): counts[index]+=1
	)
	check(boss.start_pattern(0,true) and boss.start_pattern(5,true),"Could not start simultaneous multihit patterns")
	await create_timer(2.5).timeout
	check(not boss.is_pattern_active(0) and boss.is_pattern_active(5),"Right multihit completion cancelled left follow-up")
	await create_timer(0.65).timeout
	check(shots[0]==48 and counts[0]==3 and counts[5]==3,"Parallel pattern callbacks used the wrong hand context")
	boss.die()
	await process_frame
	check(get_nodes_in_group("boss_lasers").is_empty() and get_nodes_in_group("boss_shockwaves").is_empty(),"Death leaked dual-hand attacks")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("BOSS HANDS failures=",failures," simultaneous/separate-completion/independent-cooldowns/shared-token/death")
	quit(1 if failures else 0)
