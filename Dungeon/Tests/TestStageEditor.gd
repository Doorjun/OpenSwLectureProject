@tool
extends RefCounted

func run(plugin: EditorPlugin) -> void:
	await plugin.get_tree().create_timer(4.0).timeout
	while EditorInterface.get_resource_filesystem().is_scanning():
		await plugin.get_tree().process_frame
	var label := "A"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): label = argument.trim_prefix("--stage=")
	var names := {"A": "TestAStraight", "B": "TestBCorner", "C": "TestCThreeRooms"}
	var path: String = "res://Dungeon/Tests/Generated/%s.tscn" % names[label]
	EditorInterface.open_scene_from_path(path)
	EditorInterface.set_main_screen_editor("2D")
	await plugin.get_tree().create_timer(1.0).timeout
	var scene := EditorInterface.get_edited_scene_root()
	if scene == null or scene.scene_file_path != path:
		push_error("Stage scene failed to open in the editor")
		plugin.get_tree().quit(1)
		return
	var rectangle := Rect2()
	var count := 0
	for module in scene.get_children():
		var rect := Rect2(module.position + Vector2(module.bounds.position * 16), Vector2(module.bounds.size * 16))
		rectangle = rect if count == 0 else rectangle.merge(rect)
		count += 1
	EditorInterface.get_selection().clear()
	EditorInterface.edit_node(scene)
	var view := EditorInterface.get_editor_viewport_2d()
	var scale := minf((view.size.x - 120.0) / rectangle.size.x, (view.size.y - 120.0) / rectangle.size.y)
	view.global_canvas_transform = Transform2D(Vector2(scale, 0), Vector2(0, scale), Vector2(view.size) / 2.0 - rectangle.get_center() * scale)
	RenderingServer.viewport_set_update_mode(view.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.viewport_set_update_mode(plugin.get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.force_draw(false)
	var image := plugin.get_viewport().get_texture().get_image()
	var error := image.save_png("res://Dungeon/Tests/Generated/Editor%s.png" % label)
	print("EDITOR STAGE ", label, " modules=", count, " capture=", error)
	plugin.get_tree().quit(0 if error == OK else 1)
