extends SceneTree
var failures := 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(25).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var boss = load("res://Entity/Enemy/Boss/SkeletonBoss.tscn").instantiate()
	boss.automatic_patterns = false
	world.add_child(boss)
	boss.attack_speed = 2.0
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 100000
	player.health = 100000
	boss.target = player
	var shots: Array = []
	var zones: Array = []
	var waves: Array = []
	var slam_positions: Array = []
	var event_frames: Array = []
	var event_windups: Array = []
	boss.projectile_fired.connect(func(origin,direction,speed): shots.append({"origin":origin,"direction":direction,"speed":speed}))
	boss.pattern_event.connect(func(index,event):
		event_frames.append(Engine.get_physics_frames())
		if index in [0,3,5]:
			zones.append(boss._attacks.back())
			event_windups.append(boss._attacks.back().windup)
			if index == 0:
				slam_positions.append(boss._attacks.back().global_position)
				player.position += Vector2(40,0)
		if index == 2:
			player.position = Vector2(160,-80) if event == 0 else Vector2(-140,80)
		if index == 4:
			var wave = boss._attacks.back()
			waves.append([wave.inner_radius,wave.outer_radius])
			check(is_equal_approx(wave.windup,0.22),"Donut warning should last twice as long")
	)
	for index in range(6):
		shots.clear()
		slam_positions.clear()
		event_frames.clear()
		event_windups.clear()
		zones.clear()
		waves.clear()
		player.position = Vector2(160,80)
		var start_frame := Engine.get_physics_frames()
		check(boss.start_pattern(index,true),"Could not start replacement pattern")
		if index == 1:
			var laser = get_nodes_in_group("boss_lasers")[0]
			await create_timer(0.55).timeout
			var angle = laser.global_rotation
			player.position = Vector2(160,-120)
			await create_timer(0.2).timeout
			var change = absf(wrapf(laser.global_rotation-angle,-PI,PI))
			check(change > 0.02 and change <= 0.095,"Laser did not turn slowly toward moved player")
			await create_timer(1.1).timeout
		elif index == 3:
			var zone = zones[0]
			check(is_equal_approx(zone.windup,0.8),"Tracked slam windup was not doubled")
			check(is_equal_approx(boss.left_tracking_speed,120.0),"Tracked hand speed was not restored to 120")
			await create_timer(0.1).timeout
			player.position += Vector2(50,20)
			var hand_before = boss.left_hand.global_position
			await create_timer(0.12).timeout
			await process_frame
			var hand_travel = boss.left_hand.global_position.distance_to(hand_before)
			check(hand_travel > 20.0 and hand_travel < 36.0,"Hand does not follow at the new capped speed")
			check(zone.global_position.distance_to(boss.left_hand.global_position+Vector2(0,boss.LEFT_HOVER_HEIGHT))<1.0,"Warning is not directly underneath the hand")
			check(zone.global_position.distance_to(player.global_position)>40.0,"Warning still snaps to the player's position")
			await create_timer(0.52).timeout
			var locked = zone.global_position
			check(zone._tracking_locked,"Tracked slam did not lock before impact")
			player.position += Vector2(80,0)
			await create_timer(0.1).timeout
			check(zone.global_position.is_equal_approx(locked),"Locked warning followed the player")
			check(absf(boss.left_hand.global_position.x-locked.x)<0.1,"Hand did not slam vertically at its locked position")
			await create_timer(2.5).timeout
		else:
			await create_timer(boss.animation_player.get_animation("Attack%02d" % (index+1)).length/2.0+0.15).timeout
		check(boss.current_state != boss.State.ATTACKING,"Pattern did not finish")
		match index:
			0:
				check(event_frames.size()==3 and absf((event_frames[1]-event_frames[0])-60.0*1.6/1.3/2.0)<=2 and absf((event_frames[2]-event_frames[1])-60.0*1.6/1.3/2.0)<=2,"Ring firing cadence is not 1.3x faster")
				check(zones.size()==3 and shots.size()==48,"Right hand did not slam and fire three rings")
				check(slam_positions.size()==3 and slam_positions[0].is_equal_approx(slam_positions[1]) and slam_positions[0].is_equal_approx(slam_positions[2]),"Right slam changed its first impact position")
				if shots.size()==48:
					check(absf(shots[0].direction.angle_to(shots[16].direction)-PI/16.0)<0.01,"Ring waves are not interleaved")
					check(is_equal_approx(shots[0].speed,71.5) and is_equal_approx(shots[16].speed,94.25),"Ring bullet speed is not 1.3x faster")
					check(shots[0].speed < shots[16].speed and shots[16].speed < shots[32].speed,"Following rings do not cross older waves")
			2:
				check(event_frames.size()==3 and absf((event_frames[1]-event_frames[0])-60.0/1.3/2.0)<=2 and absf((event_frames[2]-event_frames[1])-60.0/1.3/2.0)<=2,"Fan firing cadence is not 1.3x faster")
				check(shots.size()==21,"Fan did not fire three times")
				check(shots.is_empty() or is_equal_approx(shots[0].speed,100.75),"Fan bullet speed is not 1.3x faster")
				if shots.size()==21:
					check(absf(shots[3].direction.angle_to(shots[10].direction))>0.3 and absf(shots[10].direction.angle_to(shots[17].direction))>0.3,"Fan did not re-aim every volley")
			3:
				check(zones.size()==3,"Left hand did not perform three tracked slams")
			4:
				check(not event_frames.is_empty() and event_frames[0]-start_frame>=76,"Shockwave charge was not restored")
				check(event_frames.size()==5 and event_frames[1]-event_frames[0]>=22 and event_frames[4]-event_frames[3]>=22,"Shockwave explosion interval was not doubled")
				check(waves==[[0.0,56.0],[56.0,112.0],[112.0,168.0],[168.0,224.0],[224.0,280.0]],"Shockwaves are not five disjoint growing annuli")
			5:
				check(zones.size()==3,"Left hand did not scrape three times")
				check(event_frames.size()==3 and event_frames[1]-event_frames[0]>=55 and event_frames[2]-event_frames[1]>=55,"Scrape interval was not increased")
				check(event_windups.size()==3 and is_equal_approx(event_windups[0],0.65),"Scrape windup was not doubled")
		print("PASS NEW PATTERN ",index+1," shots=",shots.size()," zones=",zones.size()," rings=",waves)
	boss.current_state = boss.State.ATTACKING
	var ring = load("res://Entity/Enemy/Boss/BossShockwave.gd").new()
	ring.source = weakref(boss)
	ring.inner_radius = 56
	ring.outer_radius = 112
	ring.windup = 10.0
	world.add_child(ring)
	player.position = Vector2(0,3)
	var before = player.health
	ring._apply_damage(boss)
	check(player.health==before,"Donut shockwave damaged its excluded center")
	player.position = Vector2(80,3)
	ring._apply_damage(boss)
	check(player.health==before-ring.damage,"Donut shockwave missed its active band")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("BOSS PATTERNS failures=",failures," rings/slow-laser/reaim/tracked-slams/annuli/scrapes")
	quit(1 if failures else 0)
