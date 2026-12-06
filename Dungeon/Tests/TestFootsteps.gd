extends SceneTree
var failures := 0
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func _initialize():
	call_deferred("run")
func run():
	create_timer(30).timeout.connect(func(): quit(2))
	var world = Node2D.new()
	root.add_child(world)
	var scenes = ["res://Entity/Player/Player.tscn", "res://Entity/Enemy/Enemy.tscn"]
	for name in ["Soldier", "Orc", "Demon", "BloodMonster"]:
		scenes.append("res://Entity/Enemy/TinyRPG/%s.tscn" % name)
	for path in scenes:
		var entity = load(path).instantiate()
		world.add_child(entity)
		var shadow = entity.get_node("CollisionShape2D/Shadow")
		check(shadow.texture.resource_path == "res://asset/Shadow.png", "Incorrect shadow texture")
		check(shadow.global_position == entity.movement_shape.to_global(Vector2(0, 3)), "Shadow offset is incorrect")
		check(shadow.z_index < entity.body_sprite.z_index and shadow.material == null, "Shadow overlaps body or inherits hit flash")
		entity.set_physics_process(false)
		if entity.has_node("BTPlayer"):
			entity.get_node("BTPlayer").active = false
		entity.move_speed = 600
		for i in range(6):
			await physics_frame
			entity.update_movement(Vector2.RIGHT)
		var effects = get_nodes_in_group("footstep_effects")
		check(shadow.global_position == entity.movement_shape.to_global(Vector2(0, 3)), "Shadow did not follow movement")
		check(not effects.is_empty(), path + " did not emit while moving")
		if not effects.is_empty():
			var effect = effects[0]
			var footprint = effect.global_position
			check(effect.get_parent() == world, "Footstep attached to moving entity")
			check(effect.sprite_frames.get_frame_count("Step") == 11, "Incorrect sheet slicing")
			check(effect.sprite_frames.get_animation_speed("Step") == 20.0, "Incorrect footstep speed")
			check(Vector2.RIGHT.rotated(effect.global_rotation).dot(Vector2.LEFT) > 0.99, "Footstep does not trail movement")
			await physics_frame
			entity.update_movement(Vector2.RIGHT)
			check(effect.global_position == footprint, "Footstep followed entity")
		entity.update_movement(Vector2.ZERO)
		await create_timer(1.25).timeout
		check(get_nodes_in_group("footstep_effects").is_empty(), "Effects did not finish and clean up")
		for index in range(8):
			var direction := Vector2.RIGHT.rotated(index * TAU / 8.0)
			entity.update_movement(Vector2.ZERO)
			for step in range(4):
				await physics_frame
				entity.update_movement(direction)
			var directional_effects = get_nodes_in_group("footstep_effects")
			check(not directional_effects.is_empty(), "Directional footstep was not emitted")
			if not directional_effects.is_empty():
				var latest = directional_effects.back()
				check(Vector2.RIGHT.rotated(latest.global_rotation).dot(-direction) > 0.99, "Footstep orientation mismatches movement")
		entity.update_movement(Vector2.ZERO)
		await create_timer(1.0).timeout
		entity.position = Vector2.ZERO
		var wall = StaticBody2D.new()
		var collision = CollisionShape2D.new()
		var rectangle = RectangleShape2D.new()
		rectangle.size = Vector2(30, 200)
		collision.shape = rectangle
		wall.position = Vector2(40, 0)
		wall.add_child(collision)
		world.add_child(wall)
		for i in range(15):
			await physics_frame
			entity.update_movement(Vector2.RIGHT)
		check(get_nodes_in_group("footstep_effects").is_empty(), "Pushing a wall emitted footsteps")
		wall.queue_free()
		await physics_frame
		entity.knockback_velocity = Vector2(300, 0)
		entity.update_movement(Vector2.ZERO)
		check(get_nodes_in_group("footstep_effects").is_empty(), "Knockback-only movement emitted footsteps")
		entity.knockback_velocity = Vector2.ZERO
		entity.cur_stamina = entity.max_stamina
		entity.dash(Vector2.RIGHT)
		for i in range(8):
			await physics_frame
			entity.update_dash(1.0 / 60.0)
		check(get_nodes_in_group("footstep_effects").is_empty(), "Dash emitted footsteps")
		entity.queue_free()
		await create_timer(1.25).timeout
		print("PASS ", path.get_file(), " movement/stationary/wall/knockback/dash/cleanup")
	world.queue_free()
	await process_frame
	print("FOOTSTEPS failures=", failures)
	quit(1 if failures else 0)
