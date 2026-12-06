@tool
extends RefCounted

const PointScript = preload("res://Dungeon/Modules/ConnectionPoint.gd")
var failures: int = 0

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func run(plugin: EditorPlugin) -> void:
	await plugin.get_tree().process_frame
	while EditorInterface.get_resource_filesystem().is_scanning():
		await plugin.get_tree().process_frame
	var fixture := Node2D.new()
	fixture.name = "ModuleEditorFixture"
	var test_view := SubViewport.new()
	test_view.size = Vector2i(800, 600)
	test_view.global_canvas_transform = Transform2D(Vector2(1.5, 0), Vector2(0, 1.5), Vector2(90, 150))
	plugin.add_child(test_view)
	test_view.add_child(fixture)
	var bounds = load("res://Dungeon/Modules/ModuleBounds.gd").new()
	bounds.name = "Bounds"
	bounds.rect = Rect2(0, 0, 80, 80)
	fixture.add_child(bounds)
	bounds.owner = fixture
	var point = load("res://Dungeon/Modules/ConnectionPoint.gd").new()
	point.name = "Connection"
	point.position = Vector2(40, 8)
	point.depth = 2
	fixture.add_child(point)
	point.owner = fixture
	plugin._edit(bounds)
	check(plugin.edit_transform() == test_view.global_canvas_transform * bounds.global_transform, "Editor zoom/pan transform ignored")
	drag(plugin, Vector2(80, 80), Vector2(111, 97))
	check(bounds.rect == Rect2(0, 0, 112, 96), "Bounds resize did not snap")
	var history: UndoRedo = plugin.get_undo_redo().get_history_undo_redo(plugin.get_undo_redo().get_object_history_id(bounds))
	history.undo()
	check(bounds.rect == Rect2(0, 0, 80, 80), "Bounds undo failed")
	history.redo()
	check(bounds.rect == Rect2(0, 0, 112, 96), "Bounds redo failed")
	drag(plugin, bounds.rect.get_center(), bounds.rect.get_center() + Vector2(17, 33))
	check(bounds.cell_rect() == Rect2i(1, 2, 7, 6), "Bounds move/grid conversion failed")
	plugin._edit(point)
	drag(plugin, Vector2.ZERO, Vector2(31, 17))
	check(point.position == Vector2(72, 24), "Connection movement did not snap to cell center")
	check(point.cell == Vector2i(4, 1), "Drag did not update integer Cell")
	history = plugin.get_undo_redo().get_history_undo_redo(plugin.get_undo_redo().get_object_history_id(point))
	history.undo()
	check(point.cell == Vector2i(2, 0) and point.position == Vector2(40, 8), "Cell move undo failed")
	history.redo()
	check(point.cell == Vector2i(4, 1), "Cell move redo failed")
	# The inspector uses this exported Vector2i property and editor undo history.
	var undo := plugin.get_undo_redo()
	undo.create_action("Inspector Cell test", UndoRedo.MERGE_DISABLE, point)
	undo.add_do_property(point, "cell", Vector2i(-3, 2))
	undo.add_undo_property(point, "cell", point.cell)
	undo.commit_action()
	check(point.cell == Vector2i(-3, 2) and point.position == Vector2(-40, 40), "Inspector Cell conversion failed")
	history.undo()
	check(point.cell == Vector2i(4, 1), "Inspector Cell undo failed")
	history.redo()
	check(point.cell == Vector2i(-3, 2), "Inspector Cell redo failed")
	history.undo()
	# Native Node2D moves also snap, independently of the editor's grid setting.
	point.position = Vector2(73, 23)
	check(point.position == Vector2(72, 24) and point.cell == Vector2i(4, 1), "Native transform was left between cells")
	drag(plugin, Vector2(24, 0), Vector2(40, 0))
	check(point.width == 5, "Visual width handle failed")
	drag(plugin, Vector2(0, 48), Vector2(0, 80))
	check(point.depth == 4, "Visual depth handle failed")
	drag(plugin, Vector2(0, -40), Vector2(40, 0))
	check(point.direction == 1, "Visual direction handle failed")
	history = plugin.get_undo_redo().get_history_undo_redo(plugin.get_undo_redo().get_object_history_id(point))
	history.undo()
	check(point.direction == 0, "Connection direction undo failed")
	history.redo()
	check(point.direction == 1, "Connection direction redo failed")
	var packed := PackedScene.new()
	check(packed.pack(fixture) == OK, "Editor fixture pack failed")
	check(ResourceSaver.save(packed, "res://.godot/module_editor_roundtrip.tscn") == OK, "Editor fixture save failed")
	var restored = load("res://.godot/module_editor_roundtrip.tscn").instantiate()
	check(restored.get_node("Bounds").cell_rect() == Rect2i(1, 2, 7, 6), "Bounds save/load failed")
	check(restored.get_node("Connection").position == Vector2(72, 24) and restored.get_node("Connection").width == 5 and restored.get_node("Connection").depth == 4 and restored.get_node("Connection").direction == 1, "Connection save/load failed")
	check(restored.get_node("Connection").cell == Vector2i(4, 1), "Cell save/load failed")
	var saved_text := FileAccess.get_file_as_string("res://.godot/module_editor_roundtrip.tscn")
	check(saved_text.contains("cell = Vector2i(4, 1)"), "Cell was not serialized")
	restored.free()
	plugin._edit(null)
	test_view.queue_free()
	print("EDITOR TEST RESULT failures=", failures, "; bounds move/resize, port move/width/depth/direction, undo/redo, scene roundtrip")
	if "--capture-module-editor" in OS.get_cmdline_user_args():
		await plugin.get_tree().create_timer(4.0).timeout
		EditorInterface.open_scene_from_path("res://Dungeon/Authored/Corridors/StraightVertical.tscn")
		EditorInterface.set_main_screen_editor("2D")
		await plugin.get_tree().create_timer(1.0).timeout
		var scene := EditorInterface.get_edited_scene_root()
		if scene == null or not scene.has_node("Bounds"):
			push_warning("Editor preview unavailable: scene selection is still loading.")
			plugin.get_tree().quit(1)
			return
		var selected_node: Node = scene.get_node("Connections/North")
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(selected_node)
		EditorInterface.edit_node(selected_node)
		await plugin.get_tree().create_timer(0.5).timeout
		RenderingServer.viewport_set_update_mode(plugin.get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		RenderingServer.force_draw(false)
		plugin.get_viewport().get_texture().get_image().save_png("res://.godot/single-corridor-editor.png")
	plugin.get_tree().quit(1 if failures else 0)

func drag(plugin: EditorPlugin, from: Vector2, to: Vector2) -> void:
	var transform: Transform2D = plugin.edit_transform()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = transform * from
	check(plugin._forward_canvas_gui_input(down), "Handle did not capture mouse press")
	var motion := InputEventMouseMotion.new()
	motion.position = transform * to
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	check(plugin._forward_canvas_gui_input(motion), "Handle did not capture mouse drag")
	if plugin.selected is PointScript:
		check(plugin.selected.position == Vector2(plugin.selected.cell * 16) + Vector2(8, 8), "Drag preview is not snapped before release")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = motion.position
	check(plugin._forward_canvas_gui_input(up), "Handle did not commit mouse release")
