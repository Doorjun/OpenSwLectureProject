extends SceneTree
var failures := 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func enemy(world: Node2D, position_value: Vector2, hp: int) -> Node2D:
	var node = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
	world.add_child(node)
	node.position = position_value
	node.get_node("BTPlayer").active = false
	node.set_physics_process(false)
	node.max_health = 1000
	node.health = hp
	node.defense = 0
	node.hit_knockback_power = 0
	return node
func run() -> void:
	create_timer(15).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	player.class_data = load("res://Entity/Player/Classes/Archer.tres")
	world.add_child(player)
	player.position = Vector2.ZERO
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.strength = 20
	var front = enemy(world,Vector2(80,0),1000)
	var further = enemy(world,Vector2(150,0),1000)
	var behind = enemy(world,Vector2(-80,0),1000)
	player.attack_direction = Vector2.RIGHT
	var health_before = player.health
	check(player.use_class_skill(),"Archer could not cast Q dash")
	check(player._class_skill_invulnerable and player.class_skill_time_left==12.0,"Cast did not start invulnerability and 12s cooldown")
	player.take_damage(10000)
	check(player.health==health_before,"Cast did not block immediate damage")
	check(not player.use_class_skill(),"Cast allowed duplicate skill")
	await create_timer(0.2).timeout
	player.take_damage(10000)
	check(player.health==health_before,"Dash did not block damage during movement")
	await create_timer(0.4).timeout
	check(player.position.x>150 and player.position.x<170,"Dash did not move 160px through enemies")
	check(front.health==940 and further.health==940 and behind.health==1000,"Dash strength*300% or single-hit direction failed")
	check(not player._class_skill_invulnerable and player.get_collision_exceptions().is_empty(),"Cast leaked invulnerability/collision exceptions")
	player.take_damage(1)
	check(player.health==health_before-1,"Invulnerability did not end")
	check(player.class_skill_time_left>10 and not player.use_class_skill(),"Nonlethal hit reset cooldown")
	player.set_physics_process(false)
	player.position = Vector2.ZERO
	player.class_skill_time_left = 0
	var victim = enemy(world,Vector2(80,0),50)
	player.attack_direction = Vector2.RIGHT
	player.set_physics_process(true)
	check(player.use_class_skill(),"Could not cast kill test")
	await create_timer(0.6).timeout
	check(victim.current_state==victim.State.DEAD if is_instance_valid(victim) else true,"Dash failed to kill low-health enemy")
	check(player.class_skill_time_left==0,"Skill last hit did not reset cooldown")
	check(player.use_class_skill(),"Reset did not allow immediate recast after animation")
	await create_timer(0.55).timeout
	player.set_physics_process(false)
	player.position = Vector2.ZERO
	player.class_skill_time_left = 0
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.shape.size = Vector2(10,180)
	wall.add_child(collision)
	wall.position = Vector2(50,0)
	world.add_child(wall)
	var protected_enemy = enemy(world,Vector2(90,0),1000)
	player.attack_direction = Vector2.RIGHT
	player.set_physics_process(true)
	check(player.use_class_skill(),"Could not cast wall test")
	await create_timer(0.6).timeout
	check(player.position.x<45 and protected_enemy.health==1000,"Dash crossed or damaged through wall")
	player.class_skill_time_left = 6
	protected_enemy.take_damage(10000)
	await create_timer(0.1).timeout
	check(player.class_skill_time_left>5,"Unrelated kill reset dash cooldown")
	player.current_state = player.State.DEAD
	player.class_skill_time_left = 0
	check(not player.use_class_skill(),"Dead player cast skill")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("ARCHER SKILL failures=",failures," 300-percent/160px/invulnerability/12s/kill-reset/recast/wall/cleanup")
	quit(1 if failures else 0)
