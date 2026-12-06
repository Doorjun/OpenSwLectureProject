extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func owns_node(scene: PackedScene, name: StringName, type: StringName) -> bool:
	var state := scene.get_state()
	for index in range(state.get_node_count()):
		if state.get_node_name(index) == name and state.get_node_type(index) == type:
			return true
	return false

func run() -> void:
	create_timer(10).timeout.connect(func(): quit(2))
	var core = load("res://Entity/Entity.tscn").instantiate()
	for name in ["AnimatedSprite2D","AnimationPlayer","AnimationTree"]:
		check(not core.has_node(name), "Entity still owns animation node " + name)
	core.free()
	var player_scene = load("res://Entity/Player/Player.tscn")
	var enemy_scene = load("res://Entity/Enemy/Enemy.tscn")
	for scene in [player_scene, enemy_scene]:
		check(owns_node(scene, &"AnimationPlayer", &"AnimationPlayer"), scene.resource_path + " inherits AnimationPlayer from Entity")
		check(owns_node(scene, &"AnimationTree", &"AnimationTree"), scene.resource_path + " inherits AnimationTree from Entity")
	var world := Node2D.new()
	root.add_child(world)
	var player = player_scene.instantiate()
	var enemy = enemy_scene.instantiate()
	world.add_child(player)
	world.add_child(enemy)
	player.set_physics_process(false)
	enemy.set_physics_process(false)
	enemy.get_node("BTPlayer").active = false
	player.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector2(-1000,0)
	enemy.position = Vector2(1000,0)
	check(player.animation_tree.tree_root != enemy.animation_tree.tree_root, "Player and enemy share an animation graph")
	check(player.animation_tree.tree_root.has_node("Locomotion") and not enemy.animation_tree.tree_root.has_node("Locomotion"), "Player locomotion graph leaked into enemy")
	check(enemy.animation_tree.tree_root.has_node("Hurt"), "Enemy graph has no Hurt state")
	player.facing_back = true
	player.current_state = player.State.RUNNING
	player.update_animation()
	player.animation_tree.advance(0.15)
	check(player.body_sprite.animation == "Run_Back", "Player back-facing blend broke")
	enemy.take_damage(1)
	check(enemy.animation_playback.get_current_node() == "Hurt", "Base enemy did not use AnimationTree Hurt")
	await create_timer(0.3).timeout
	check(enemy.current_state == enemy.State.IDLE, "Base enemy Hurt did not finish")
	for name in ["Soldier","Orc","Demon","BloodMonster"]:
		var scene = load("res://Entity/Enemy/TinyRPG/%s.tscn" % name)
		var tiny = scene.instantiate()
		world.add_child(tiny)
		tiny.set_physics_process(false)
		tiny.get_node("BTPlayer").active = false
		tiny.position = Vector2(2000,0)
		var animator = tiny.get_node("AnimationPlayer")
		check(tiny.animation_tree.active and not tiny.body_sprite.is_playing(), name + " bypasses the inherited animation controller")
		check(animator.has_animation("Hurt") and animator.has_animation("Attack01"), name + " animation library missing actions")
		check(animator.has_animation("RESET"), name + " cannot reset AnimationPlayer preview")
		tiny.attack_speed = 2.0
		check(tiny.attack(), name + " could not start inherited attack animation")
		await create_timer(0.65).timeout
		check(tiny.current_state == tiny.State.IDLE, name + " inherited attack speed or end track failed")
		tiny.animation_tree.active = false
		animator.play("Hurt")
		animator.advance(0.2)
		check(tiny.body_sprite.animation == "Hurt" and tiny.body_sprite.frame == 2, name + " AnimationPlayer cannot preview Hurt")
		tiny.queue_free()
	player.die()
	await create_timer(0.75).timeout
	check(not is_instance_valid(player), "Player Death did not use its own AnimationPlayer")
	world.queue_free()
	await process_frame
	print("ANIMATION STRUCTURE failures=", failures, " separate-player-enemy/inherited-tiny/preview/hurt/death")
	quit(1 if failures else 0)
