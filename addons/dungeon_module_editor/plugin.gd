@tool
extends EditorPlugin

const BoundsScript = preload("res://Dungeon/Modules/ModuleBounds.gd")
const PointScript = preload("res://Dungeon/Modules/ConnectionPoint.gd")
var selected: Node2D
var handle: int = -1
var initial: Dictionary = {}
var drag_start: Vector2

func _enter_tree() -> void:
	if "--inspect-dungeon-stage" in OS.get_cmdline_user_args():
		call_deferred("inspect_dungeon_stage")
	if "--test-dungeon-editor" in OS.get_cmdline_user_args():
		call_deferred("run_editor_tests")

func inspect_dungeon_stage() -> void:
	await load("res://Dungeon/Tests/TestStageEditor.gd").new().run(self)

func run_editor_tests() -> void:
	await load("res://Dungeon/Tests/TestModuleEditor.gd").new().run(self)

func _handles(object: Object) -> bool:
	return object is BoundsScript or object is PointScript

func _edit(object: Object) -> void:
	selected = object as Node2D
	handle = -1
	update_overlays()

func _make_visible(visible: bool) -> void:
	if not visible:
		selected = null
		handle = -1
	update_overlays()

func handles() -> Array[Vector2]:
	if selected is BoundsScript:
		var rect: Rect2 = selected.rect
		return [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.get_center()]
	return [Vector2.ZERO, selected.tangent() * selected.width * 8.0, -Vector2(selected.outward()) * (selected.depth + 1) * 16.0, Vector2(selected.outward()) * 40.0]

func edit_transform() -> Transform2D:
	# Editor zoom/pan lives in the SubViewport's global canvas transform.
	return selected.get_viewport_transform() * selected.get_global_transform()

func _forward_canvas_draw_over_viewport(overlay: Control) -> void:
	if not is_instance_valid(selected):
		return
	var transform := edit_transform()
	var points := handles()
	if selected is PointScript:
		# Preview the snapped cell and its neighbours even while dragging.
		for offset in range(-2, 4):
			var pixel := offset * 16.0 - 8.0
			overlay.draw_line(transform * Vector2(pixel, -40), transform * Vector2(pixel, 40), Color(0.2, 1, 0.9, 0.25))
			overlay.draw_line(transform * Vector2(-40, pixel), transform * Vector2(40, pixel), Color(0.2, 1, 0.9, 0.25))
		overlay.draw_string(ThemeDB.fallback_font, transform * Vector2.ZERO + Vector2(10, 32), "CELL %s" % selected.cell, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.CYAN)
	for index in range(points.size()):
		var color := Color.CYAN if selected is BoundsScript else Color.ORANGE
		overlay.draw_circle(transform * points[index], 6.0, color)
		overlay.draw_circle(transform * points[index], 7.0, Color.BLACK, false, 1.0)
	var labels := ["", "", "", "", "MOVE"] if selected is BoundsScript else ["MOVE", "WIDTH", "DEPTH", "DIRECTION"]
	for index in range(points.size()):
		var label_offset := Vector2(-48, 18) if selected is PointScript and index == 0 else Vector2(9, -9)
		overlay.draw_string(ThemeDB.fallback_font, transform * points[index] + label_offset, labels[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if not is_instance_valid(selected):
		return false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and handle >= 0:
		for property in initial:
			selected.set(property, initial[property])
		handle = -1
		update_overlays()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var transform := edit_transform()
			var points := handles()
			for index in range(points.size() - 1, -1, -1):
				if (transform * points[index]).distance_to(event.position) <= 10.0:
					handle = index
					drag_start = transform.affine_inverse() * event.position
					initial = {"rect": selected.rect} if selected is BoundsScript else {"cell": selected.cell, "width": selected.width, "depth": selected.depth, "direction": selected.direction}
					return true
		elif handle >= 0:
			var undo := get_undo_redo()
			undo.create_action("Edit dungeon module", UndoRedo.MERGE_DISABLE, selected)
			for property in initial:
				undo.add_do_property(selected, property, selected.get(property))
				undo.add_undo_property(selected, property, initial[property])
			undo.commit_action()
			handle = -1
			update_overlays()
			return true
	if event is InputEventMouseMotion and handle >= 0:
		var local: Vector2 = edit_transform().affine_inverse() * event.position
		if selected is BoundsScript:
			var rect: Rect2 = initial.rect
			if handle == 4:
				rect.position = (rect.position + local - drag_start).snapped(Vector2(16, 16))
			else:
				var opposite: Vector2 = [rect.end, Vector2(rect.position.x, rect.end.y), rect.position, Vector2(rect.end.x, rect.position.y)][handle]
				var corner := local.snapped(Vector2(16, 16))
				if handle in [0, 3]: corner.x = minf(corner.x, opposite.x - 16.0)
				else: corner.x = maxf(corner.x, opposite.x + 16.0)
				if handle in [0, 1]: corner.y = minf(corner.y, opposite.y - 16.0)
				else: corner.y = maxf(corner.y, opposite.y + 16.0)
				rect = Rect2(corner.min(opposite), (corner - opposite).abs())
			selected.rect = rect
		else:
			match handle:
				0: selected.cell = PointScript.pixel_to_cell(selected.position + local - drag_start)
				1: selected.width = clampi(roundi(absf(local.dot(selected.tangent())) / 8.0), 2, 15)
				2: selected.depth = clampi(roundi(local.dot(-Vector2(selected.outward())) / 16.0) - 1, 0, 16)
				3: selected.direction = posmod(roundi((local.angle() + PI / 2.0) / (PI / 2.0)), 4)
		selected.queue_redraw()
		update_overlays()
		return true
	return false
