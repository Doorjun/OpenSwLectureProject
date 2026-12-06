extends SceneTree

const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
var failures := 0
var steps := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for example in range(3):
		var preview: Node2D = load("res://Dungeon/Tests/PlayAlignmentStage.tscn").instantiate()
		preview.example = example
		root.add_child(preview)
		var world: Node2D = preview.get_child(0)
		var player: Node2D = world.get_child(world.get_child_count() - 1)
		player.set_process(false)
		player.set_physics_process(false)
		await physics_frame
		await physics_frame
		var walkable := {}
		var rooms: Array = []
		for module in world.get_children():
			if module == player: continue
			for cell in Catalog.floor_cells(module): walkable[Vector2i(module.position / 16) + cell] = true
			if module.has_node("PlayerSpawn"): rooms.append(module)
		var start := Vector2i((player.position / 16).floor())
		var parents := Catalog.flood(walkable, start)
		for room in rooms:
			var target := Vector2i(((room.position + room.get_node("PlayerSpawn").position) / 16).floor())
			if not parents.has(target):
				failures += 1
				push_error("Saved stage has a closed or disconnected entrance")
				continue
			var path: Array[Vector2i] = [target]
			while path.back() != start: path.append(parents[path.back()])
			path.reverse()
			player.position = Vector2(start * 16) + Vector2(8, 11)
			for index in range(1, path.size()):
				if player.move_and_collide(Vector2((path[index] - path[index - 1]) * 16)) != null:
					failures += 1
					push_error("Saved stage blocked the actual player")
				steps += 1
		preview.queue_free()
		await process_frame
	print("SAVED STAGES failures=", failures, " examples=3 physical_steps=", steps)
	quit(1 if failures else 0)
