extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(55).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 10000
	player.health = 10000
	var enemies: Array = []
	var starts: Array = []
	var participants: Dictionary = {}
	for i in range(6):
		var enemy = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
		enemy.position = Vector2.from_angle(TAU * i / 6.0) * 220.0
		world.add_child(enemy)
		enemy.target = player
		enemies.append(enemy)
		enemy.body_sprite.animation_changed.connect(func():
			if enemy.body_sprite.animation == &"Attack03":
				starts.append(Engine.get_physics_frames())
				participants[enemy.get_instance_id()] = true
		)
	var coordinator = enemies[0].get_attack_coordinator()
	var max_attacking := 0
	var saw_waiting_move := false
	var saw_waiting_rest := false
	for tick in range(900):
		await physics_frame
		var attacking := 0
		for enemy in enemies:
			if enemy.current_state == enemy.State.ATTACKING:
				attacking += 1
			elif not coordinator.has_token(enemy):
				saw_waiting_move = saw_waiting_move or not enemy.move_direction.is_zero_approx()
				saw_waiting_rest = saw_waiting_rest or enemy.move_direction.is_zero_approx()
		max_attacking = maxi(max_attacking, attacking)
	check(max_attacking <= 2 and max_attacking > 0, "Attack token concurrency limit failed")
	check(participants.size() == 6, "Attack queue starved an enemy")
	for i in range(1, starts.size()):
		check(starts[i] - starts[i-1] >= 26, "Enemy attacks were not staggered")
	check(saw_waiting_move and saw_waiting_rest, "Waiting enemies did not surround and rest")
	for enemy in enemies:
		enemy.get_node("BTPlayer").active = false
		enemy.end_attack()
		enemy.target = player
	var first = enemies[0]
	check(first.request_attack_turn(), "Could not reserve token")
	first.take_damage(1)
	check(not coordinator.has_token(first), "Hurt leaked attack token")
	var second = enemies[1]
	check(second.request_attack_turn(), "Could not reserve death token")
	second.die()
	check(not coordinator.has_token(second), "Death leaked attack token")
	var third = enemies[2]
	check(third.request_attack_turn(), "Could not reserve target-loss token")
	third.target = null
	check(not coordinator.has_token(third), "Target loss leaked attack token")
	var fourth = enemies[3]
	check(fourth.request_attack_turn(), "Could not reserve removal token")
	fourth.queue_free()
	await process_frame
	coordinator._physics_process(0.0)
	check(not coordinator._holders.has(fourth.get_instance_id()) if is_instance_valid(fourth) else coordinator._holders.size() == 0, "Removed enemy leaked token")
	player.die()
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		check(not coordinator.has_token(enemy), "Dead target kept token")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	# Mixed melee and ranged enemies must share the same budget.
	world = Node2D.new()
	root.add_child(world)
	player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 10000
	player.health = 10000
	enemies.clear()
	for i in range(8):
		var name = ["Orc", "BloodMonster", "Demon", "Soldier"][i % 4]
		var enemy = load("res://Entity/Enemy/TinyRPG/%s.tscn" % name).instantiate()
		enemy.position = Vector2.from_angle(TAU * i / 8.0) * 180.0
		world.add_child(enemy)
		enemy.target = player
		enemies.append(enemy)
	var melee_attacks := 0
	var ranged_attacks := 0
	for tick in range(600):
		await physics_frame
		var active := 0
		for enemy in enemies:
			if enemy.current_state == enemy.State.ATTACKING:
				active += 1
				if enemy.body_sprite.animation == &"Attack03":
					ranged_attacks += 1
				else:
					melee_attacks += 1
		check(active <= 2, "Mixed enemies exceeded shared budget")
	check(melee_attacks > 0 and ranged_attacks > 0, "Mixed budget excluded melee or ranged attackers")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("ATTACK TOKENS failures=", failures, " max=", max_attacking, " participants=", participants.size(), " starts=", starts.size())
	quit(1 if failures else 0)
