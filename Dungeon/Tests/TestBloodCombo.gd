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
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2(28,0)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 10000
	player.health = 10000
	var enemy = load("res://Entity/Enemy/TinyRPG/BloodMonster.tscn").instantiate()
	world.add_child(enemy)
	enemy.get_node("BTPlayer").active = false
	enemy.target = player
	var strikes: Array = []
	var warnings: Array = []
	enemy.melee_strike_started.connect(func(_clip):
		strikes.append(Engine.get_physics_frames())
		warnings.append(enemy._warning_duration)
		check(enemy.get_attack_coordinator().has_token(enemy), "Rush lost its shared attack token")
		check(enemy.current_state == enemy.State.ATTACKING, "Rush left attacking state inside set")
	)
	for speed in [1.0, 2.0]:
		strikes.clear()
		warnings.clear()
		enemy.position = Vector2.ZERO
		enemy.attack_speed = speed
		enemy.current_state = enemy.State.IDLE
		check(enemy.request_attack_turn(), "Failed to reserve combo token")
		enemy.aim_at(player.global_position)
		enemy.attack_with_animation(&"Attack02",24.0,0.14)
		await create_timer(2.5 / speed + 0.15).timeout
		check(strikes.size() == 3, "Rush set did not execute exactly three strikes")
		if strikes.size() == 3:
			check(is_equal_approx(warnings[0], 0.6/speed) and is_equal_approx(warnings[1], 0.2/speed) and is_equal_approx(warnings[2], 0.2/speed), "Follow-up windup does not match warning")
		check(not enemy.get_attack_coordinator().has_token(enemy), "Completed set leaked token")
	strikes.clear()
	enemy.attack_speed = 1.0
	enemy.current_state = enemy.State.IDLE
	check(enemy.request_attack_turn(), "Failed to reserve interruption token")
	enemy.attack_with_animation(&"Attack02",24.0,0.14)
	await create_timer(0.85).timeout
	enemy.take_damage(1)
	check(not enemy.get_attack_coordinator().has_token(enemy), "Interrupted set leaked token")
	var count = strikes.size()
	await create_timer(2.0).timeout
	check(strikes.size() == count and count == 1, "Interrupted set continued follow-up attacks")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("BLOOD COMBO failures=", failures, " three-strikes/short-windups/one-token/speed/interruption")
	quit(1 if failures else 0)
