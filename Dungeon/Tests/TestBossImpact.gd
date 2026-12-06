extends SceneTree
var failures := 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(12).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var boss = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	boss.automatic_patterns = false
	world.add_child(boss)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector2(300,100)
	player.max_health = 10000
	player.health = 10000
	boss.target = player
	check(boss.get_node("RightHand/Sprite2D").scale.is_equal_approx(boss.get_node("LeftHand/Sprite2D").scale),"Boss hand texel scales differ")
	var marker = load("res://Dungeon/Spawning/BossSpawn.tscn").instantiate()
	check(marker.get_node("Preview/RightHand").scale.is_equal_approx(marker.get_node("Preview/LeftHand").scale),"Editor hand texel scales differ")
	marker.free()
	var impacts: Array = []
	boss.ground_impact.connect(func(position,strength): impacts.append([position,strength]))
	boss.start_pattern(4,true)
	await create_timer(0.6).timeout
	var center = boss._shock_center
	player.position += Vector2(60,60)
	await create_timer(0.4).timeout
	check(boss._shock_center.distance_to(center)>20 and boss._shock_center.distance_to(center)<42,"Charging hand did not slowly pursue player")
	check(boss._shock_center.distance_to(boss.left_hand.global_position+Vector2(0,85))<1,"Shock center is not below pursuing hand")
	check(player.hit_shake_time_left==0,"Charge preparation shook camera before impact")
	await create_timer(1.5).timeout
	var locked = boss._shock_center
	check(boss._shock_tracking_locked,"Charged slam did not lock before impact")
	player.position += Vector2(90,0)
	await create_timer(0.1).timeout
	check(boss._shock_center.is_equal_approx(locked),"Shock center followed player after lock")
	var saw_shake := false
	var longest_shake := 0.0
	for i in range(30):
		await physics_frame
		await process_frame
		saw_shake = saw_shake or player.hit_shake_time_left>0
		longest_shake = maxf(longest_shake,player.hit_shake_time_left)
	check(saw_shake and impacts.size()==1 and impacts[0][1]==10.0,"Charged hand impact did not shake camera")
	check(longest_shake>0.5,"Charged impact shake was not extended")
	check(impacts.is_empty() or impacts[0][0].is_equal_approx(locked),"Charged impact left its locked center")
	await create_timer(0.4).timeout
	check(player.hit_shake_time_left==0,"Camera shake did not settle")
	boss.end_attack()
	boss.start_pattern(0,true)
	await create_timer(0.85).timeout
	check(player.hit_shake_time_left>0,"Right slam did not shake camera")
	boss.end_attack()
	player.hit_shake_time_left = 0
	player.position = Vector2(3000,0)
	boss._shake_impact(Vector2.ZERO,5)
	check(player.hit_shake_time_left==0,"Distant impact shook camera")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("BOSS IMPACT failures=",failures," chase/ground-center/lock/impact-only-shake/settle/distance")
	quit(1 if failures else 0)

