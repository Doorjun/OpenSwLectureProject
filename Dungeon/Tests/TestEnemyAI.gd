extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func encounter(name: String, distance: float) -> Dictionary:
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.position = Vector2.ZERO
	player.set_physics_process(false)
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.max_health = 10000
	player.health = 10000
	var enemy = load("res://Entity/Enemy/TinyRPG/%s.tscn" % name).instantiate()
	enemy.position = Vector2(-distance, 0)
	world.add_child(enemy)
	var strikes: Array = []
	enemy.melee_strike_started.connect(func(_clip): strikes.append(Engine.get_physics_frames()))
	var attacks: Array = []
	var frames: Array = []
	var positions: Array = []
	var projectiles: Array = []
	enemy.body_sprite.animation_changed.connect(func():
		var clip = str(enemy.body_sprite.animation)
		if clip.begins_with("Attack"):
			attacks.append(clip)
			frames.append(Engine.get_physics_frames())
			positions.append(enemy.global_position)
	)
	world.child_entered_tree.connect(func(node):
		if node.is_in_group("enemy_projectiles"):
			projectiles.append(node.scene_file_path)
	)
	return {"world": world, "player": player, "enemy": enemy, "attacks": attacks, "frames": frames, "positions": positions, "projectiles": projectiles, "strikes": strikes}

func wait_attacks(test: Dictionary, count: int, seconds: float = 10.0) -> void:
	var end := Time.get_ticks_usec() + roundi(seconds * 1000000)
	while test.attacks.size() < count and Time.get_ticks_usec() < end:
		await process_frame
	check(test.attacks.size() >= count, "AI timeout: %s attacks=%s" % [test.enemy.name, test.attacks])

func cleanup(test: Dictionary) -> void:
	root.get_node("HitStop").cancel()
	test.world.queue_free()
	await process_frame

func run() -> void:
	create_timer(90).timeout.connect(func(): quit(2))
	var blood := encounter("BloodMonster", 140)
	await wait_attacks(blood, 2)
	check(blood.attacks == ["Attack02", "Attack02"], "Blood monster used the wrong attack")
	check(blood.strikes.size() == 3, "Blood rush set did not contain exactly three strikes")
	if blood.strikes.size() == 3:
		check(blood.strikes[1] - blood.strikes[0] < 48 and blood.strikes[2] - blood.strikes[1] < 48, "Blood follow-up strikes were not shortened")
	check(blood.frames[1] - blood.frames[0] > 190, "Blood monster did not recover after the set")
	check(blood.positions[1].x - blood.positions[0].x > 20.0, "Blood monster did not short-rush")
	check(blood.player.health < 10000 and blood.enemy.is_target_alive(), "Blood combo lost player during victim hit stop")
	print("BLOOD ", blood.attacks, " frames=", blood.frames)
	await cleanup(blood)
	var demon := encounter("Demon", 240)
	await wait_attacks(demon, 2)
	if demon.attacks.size() >= 2:
		check(demon.attacks[0] == "Attack01" and demon.attacks[1] == "Attack02", "Demon distance choice failed")
		check(demon.positions[1].x - demon.positions[0].x > 75, "Demon charge did not close distance")
	print("DEMON ", demon.attacks, " positions=", demon.positions)
	await cleanup(demon)
	var close_demon := encounter("Demon", 28)
	await wait_attacks(close_demon, 1)
	check(close_demon.attacks[0] == "Attack02", "Close demon charged instead of striking")
	await cleanup(close_demon)
	var orc := encounter("Orc", 130)
	var saw_retreat := false
	var maximum_gap := 0.0
	var end := Time.get_ticks_usec() + 10000000
	while orc.attacks.size() < 2 and Time.get_ticks_usec() < end:
		if orc.attacks.size() == 1:
			var offset = orc.enemy.global_position - orc.player.global_position
			if orc.enemy.move_direction.dot(offset) > 0:
				saw_retreat = true
			maximum_gap = maxf(maximum_gap, offset.length())
		await process_frame
	check(orc.attacks.size() >= 2 and orc.attacks[0] == "Attack01" and orc.attacks[1] == "Attack02", "Orc did not alternate melee attacks")
	check(saw_retreat and maximum_gap > 45, "Orc did not retreat after attacking")
	print("ORC ",orc.attacks," retreat_gap=",maximum_gap)
	await cleanup(orc)
	var soldier := encounter("Soldier", 380)
	await wait_attacks(soldier, 2)
	check(soldier.attacks.size() >= 2 and soldier.attacks[0] == "Attack03" and soldier.attacks[1] == "Attack03", "Soldier used melee attacks")
	for position in soldier.positions:
		check(position.distance_to(soldier.player.global_position) >= 180, "Soldier approached melee range")
	check(not soldier.projectiles.is_empty(), "Soldier did not shoot")
	for path in soldier.projectiles:
		check(path.ends_with("SoldierArrow.tscn"), "Soldier shot a non-arrow projectile")
	var other = load("res://Entity/Enemy/TinyRPG/Orc.tscn").instantiate()
	other.position = Vector2(10000,0)
	soldier.world.add_child(other)
	other.get_node("BTPlayer").active = false
	check(soldier.enemy.detection_area.get_node("CollisionShape2D").shape != other.detection_area.get_node("CollisionShape2D").shape, "Enemy detection shapes are shared")
	check(soldier.enemy.detection_area.get_node("CollisionShape2D").shape.radius == 480, "Soldier detection range changed with another enemy")
	print("SOLDIER ",soldier.attacks," projectiles=",soldier.projectiles)
	await cleanup(soldier)
	var close_soldier := encounter("Soldier", 60)
	await wait_attacks(close_soldier, 1)
	check(close_soldier.positions[0].distance_to(close_soldier.player.global_position) > 85, "Close soldier did not back away before shooting")
	await cleanup(close_soldier)
	var interrupted := encounter("BloodMonster", 100)
	await wait_attacks(interrupted, 1)
	interrupted.enemy.take_damage(1)
	var count = interrupted.attacks.size()
	for tick in range(6):
		await physics_frame
	check(interrupted.attacks.size() == count and interrupted.enemy.current_state == interrupted.enemy.State.HURT, "Hurt did not interrupt combo")
	await wait_attacks(interrupted, 3, 12.0)
	if interrupted.frames.size() >= 3:
		check(interrupted.frames[2] - interrupted.frames[1] > 190, "Interrupted blood set did not restart cleanly")
	interrupted.player.die()
	var before = interrupted.attacks.size()
	for tick in range(45):
		await physics_frame
	check(interrupted.attacks.size() == before, "Enemy continued attacking a dead target")
	await cleanup(interrupted)
	print("ENEMY AI failures=", failures)
	quit(1 if failures else 0)
