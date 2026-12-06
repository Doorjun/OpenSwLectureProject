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
	player.position = Vector2(28, 0)
	player.max_health = 10000
	player.health = 10000
	var shots = [0]
	world.child_entered_tree.connect(func(node):
		if node.is_in_group("enemy_projectiles"):
			shots[0] += 1
	)
	for name in ["Soldier", "Orc", "Demon", "BloodMonster"]:
		var enemy = load("res://Entity/Enemy/TinyRPG/%s.tscn" % name).instantiate()
		world.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.get_node("BTPlayer").active = false
		enemy.target = player
		var frames = enemy.body_sprite.sprite_frames
		var idle_image = frames.get_frame_texture("Idle", 0).get_image()
		var foot_y = enemy.body_sprite.position.y + (idle_image.get_used_rect().end.y - idle_image.get_height() * 0.5) * enemy.body_sprite.scale.y
		var shadow = enemy.get_node("CollisionShape2D/Shadow")
		check(absf(foot_y - enemy.to_local(shadow.global_position).y) < 0.1, name + " feet float above shadow")
		var marker = load("res://Dungeon/Spawning/%sSpawn.tscn" % name).instantiate()
		check(marker.get_node("Preview").transform == enemy.body_sprite.transform, name + " editor preview differs from runtime")
		marker.free()
		for clip in ["Idle", "Walk", "Run", "Attack", "Attack01", "Attack02", "Hurt", "Death"]:
			check(frames.has_animation(clip), name + " missing " + clip)
		var clips = ["Attack01", "Attack02"]
		if name == "Soldier":
			clips.append("Attack03")
			check(frames.get_frame_count("Attack03") == 9, "Soldier bow clip was not sliced correctly")
		var shots_before = shots[0]
		for clip in clips:
			var before = player.health
			enemy.aim_at(player.global_position)
			check(enemy.attack(), name + " could not attack")
			check(enemy.body_sprite.animation == clip, name + " selected wrong attack clip")
			await create_timer(enemy.animation_player.get_animation(clip).length + 0.1).timeout
			check(player.health == before - enemy.strength * (3 if name == "BloodMonster" and clip == "Attack02" else 1), name + " " + clip + " hit count differs")
			check(enemy.current_state != 2, name + " remained in attacking state")
		check(shots[0] - shots_before == (1 if name == "Soldier" else 0), "Unexpected arrow count")
		enemy.aim_at(player.global_position)
		check(enemy.attack() and enemy.body_sprite.animation == "Attack01", "Attack cycle did not wrap")
		await create_timer(0.8).timeout
		enemy.set_physics_process(true)
		enemy.move_direction = Vector2.RIGHT
		enemy.update_state()
		enemy.take_damage(1)
		check(enemy.body_sprite.animation == "Hurt", name + " hurt animation missing")
		var hurt_position = enemy.position
		enemy.move_direction = Vector2.RIGHT
		for tick in range(3):
			await physics_frame
		check(enemy.body_sprite.animation == "Hurt" and enemy.position == hurt_position, name + " movement interrupted hurt")
		check(not enemy.attack(), name + " attacked during hurt")
		await create_timer(0.5).timeout
		check(enemy.current_state != enemy.State.HURT, name + " stayed in hurt state")
		enemy.set_physics_process(false)
		enemy.position = Vector2.ZERO
		enemy.move_direction = Vector2.ZERO
		enemy.current_state = enemy.State.IDLE
		enemy._attack_index = 0
		enemy.aim_at(player.global_position)
		enemy.attack()
		var before_interruption = player.health
		enemy.take_damage(1)
		check(enemy.current_state == enemy.State.HURT and enemy.body_sprite.animation == "Hurt", name + " attack did not enter hurt")
		await create_timer(0.8).timeout
		check(player.health == before_interruption, name + " interrupted melee still dealt damage")
		if name == "Soldier":
			enemy._attack_index = 2
			enemy.attack()
			var before_shots = shots[0]
			enemy.take_damage(1)
			await create_timer(1.0).timeout
			check(shots[0] == before_shots, "Interrupted bow attack still fired")
		enemy.take_damage(1)
		enemy.take_damage(10000)
		check(enemy.body_sprite.animation == "Death", name + " hurt overrode death")
		await create_timer(0.7).timeout
		check(not is_instance_valid(enemy), name + " death animation did not clean up")
		print("PASS ", name, " clips/cycle/single-hit/hurt/death/projectiles")
	var archer = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
	world.add_child(archer)
	archer.set_physics_process(false)
	archer.get_node("BTPlayer").active = false
	archer.experience_reward = 0
	archer.target = player
	archer._attack_index = 2
	player.position = Vector2(220, 0)
	var before = player.health
	archer.aim_at(player.global_position)
	archer.attack()
	await create_timer(0.8).timeout
	archer.die()
	await create_timer(1.2).timeout
	check(not is_instance_valid(archer) and player.health == before - 12, "Arrow failed after archer death")
	await create_timer(2.1).timeout
	check(get_nodes_in_group("enemy_projectiles").is_empty(), "Enemy arrows did not clean up")
	world.queue_free()
	await process_frame
	print("TINY ANIMATIONS failures=", failures, " arrows=", shots[0])
	quit(1 if failures else 0)
