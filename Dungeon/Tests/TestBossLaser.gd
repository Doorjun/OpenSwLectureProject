extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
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
	boss.position = Vector2(-100,100)
	boss.current_state = boss.State.ATTACKING
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector2(100,13)
	player.max_health = 10000
	player.health = 10000
	player.magic_defense = 0
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.shape.size = Vector2(10,100)
	wall.add_child(collision)
	wall.position = Vector2(200,0)
	world.add_child(wall)
	var beam = load("res://Entity/Enemy/Boss/BossLaser.gd").new()
	beam.source = weakref(boss)
	beam.windup = 0.35
	beam.active_duration = 1.0
	beam.damage = 10
	world.add_child(beam)
	await create_timer(0.2).timeout
	check(player.health == 10000 and not beam.active, "Laser damaged during warning")
	check(beam.beam_length > 70.0 and beam.beam_length < 105.0, "Laser did not stop at player hurtbox")
	check(not beam._start_cap.visible and not beam._end_cap.visible, "Laser caps appeared during warning")
	check(beam._warning.size.is_equal_approx(Vector2(beam.beam_length, beam.beam_width)), "Warning differs from beam geometry")
	await create_timer(0.25).timeout
	check(player.health == 9990 and beam.active, "Active laser did not hit once")
	check(beam._start_cap.visible and beam._end_cap.visible, "Laser caps missing during firing")
	check(beam._start_cap.position == Vector2.ZERO and beam._end_cap.position.is_equal_approx(Vector2(beam.beam_length,0)), "Laser caps are not on the endpoints")
	check(beam._start_cap.texture.resource_path == "res://asset/Bullet_Circle.png", "Endpoint uses wrong texture")
	root.get_node("HitStop").play(player, 0.2)
	await create_timer(0.1).timeout
	check(player.health == 9990, "Laser hit every physics frame")
	check(beam.beam_length < 105.0, "Hit stop made laser pass through the player")
	player.position = Vector2(250,13)
	await create_timer(0.4).timeout
	check(player.health == 9990, "Laser hit behind wall")
	check(absf(beam.beam_length - 195.0) < 0.15, "Laser did not extend to wall after player moved away")
	player.position = Vector2(100,60)
	await create_timer(0.2).timeout
	check(player.health == 9990, "Laser hit outside visible width")
	wall.position.x = 1400.0
	await create_timer(0.1).timeout
	check(absf(beam.beam_length - 1395.0) < 0.15, "Laser stopped at old fixed range before distant wall")
	check(beam._end_cap.position.is_equal_approx(Vector2(beam.beam_length,0)), "End circle did not follow extended beam")
	await create_timer(0.6).timeout
	check(not is_instance_valid(beam), "Laser did not expire")
	boss.current_state = boss.State.IDLE
	boss.target = player
	boss.request_attack_turn()
	check(boss.start_pattern(1,true), "Boss could not start laser pattern")
	check(get_nodes_in_group("boss_lasers").size() == 1 and get_nodes_in_group("enemy_projectiles").is_empty(), "Laser was emitted as a projectile")
	await create_timer(3.6).timeout
	check(get_nodes_in_group("boss_lasers").is_empty() and not boss.get_attack_coordinator().has_token(boss), "Laser pattern did not release beam/token")
	boss.current_state = boss.State.IDLE
	boss.start_pattern(1,true)
	boss.die()
	await process_frame
	check(get_nodes_in_group("boss_lasers").is_empty(), "Death left laser damage active")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("BOSS LASER failures=",failures," warning/wall/width/tick-limit/stationary/pattern/death")
	quit(1 if failures else 0)
