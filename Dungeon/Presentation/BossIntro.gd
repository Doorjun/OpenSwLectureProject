extends Node2D
## A room-owned introduction. Normal pause menus also pause this timeline.
signal finished

const LANDING_DUST := preload("res://Entity/Effects/EnemySpawnEffect.tscn")
const LANDING_SOUND := preload("res://Audio/Sources/Original/boss_slam.wav")
const DEMON_LANDING_TIME := 0.84

var _actors: Dictionary = {}
var _hidden: Array[Dictionary] = []
var _poses: Array[Dictionary] = []
var _camera: Camera2D
var _previous_camera: Camera2D
var _boss: Node2D
var _player: Node2D
var _timeline: Tween
var _done := false
var elapsed := 0.0

func start(player: Node2D, boss: Node2D) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_player = player
	_boss = boss
	_previous_camera = get_viewport().get_camera_2d()
	for group in ["player", "enemies", "enemy_projectiles", "player_skill_effects"]:
		for actor in get_tree().get_nodes_in_group(group):
			hold(actor)
	var dungeon := get_tree().get_first_node_in_group("dungeon")
	# The authored dungeon owns these controls; room nesting may vary.
	if dungeon == null:
		dungeon = player.get_parent()
	var developer := dungeon.get_node_or_null("DeveloperTools") if dungeon != null else null
	var developer_button: Node = developer.get("toggle_button") if developer != null else null
	for node in [player.get_node_or_null("HUD"), boss.get_node_or_null("BossHealth"), dungeon.get_node_or_null("DungeonUI") if dungeon != null else null, developer_button]:
		if is_instance_valid(node):
			_hidden.append({"ref": weakref(node), "visible": node.visible})
			node.hide()
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.global_position = _previous_camera.get_screen_center_position() if is_instance_valid(_previous_camera) else player.global_position
	var original_zoom := _previous_camera.zoom if is_instance_valid(_previous_camera) else Vector2(3.5, 3.5)
	_camera.zoom = original_zoom
	_camera.make_current()
	var canvas := CanvasLayer.new()
	canvas.layer = 80
	add_child(canvas)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui)
	var top := panel(ui, 0.0, 0.0, 1.0, 0.10, Color(0.025, 0.018, 0.035, 0.96))
	var bottom := panel(ui, 0.0, 0.90, 1.0, 1.0, Color(0.025, 0.018, 0.035, 0.96))
	var banner := panel(ui, 0.0, 0.68, 1.0, 0.88, Color(0.07, 0.025, 0.04, 0.93))
	panel(banner, 0.0, 0.0, 1.0, 0.025, Color(0.85, 0.22, 0.25))
	var caption := label(banner, "보스 출현", 24, Color(0.95, 0.4, 0.38), 0.06, 0.30)
	var title := label(banner, str(boss.get("boss_display_name")) if boss.get("boss_display_name") != null else str(boss.name), 64, Color(1, 0.94, 0.82), 0.28, 0.87)
	banner.modulate.a = 0.0
	top.modulate.a = 0.0
	bottom.modulate.a = 0.0
	caption.modulate.a = 0.8
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.025, 0.045))
	_timeline = create_tween()
	_timeline.set_parallel(true)
	_timeline.tween_property(top, "modulate:a", 1.0, 0.2)
	_timeline.tween_property(bottom, "modulate:a", 1.0, 0.2)
	_timeline.tween_property(_camera, "global_position", boss.global_position + Vector2(0, -30), 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_timeline.tween_property(_camera, "zoom", original_zoom * 1.08, 0.65)
	var demon_entry := _animate_demon_entry(boss)
	_timeline.tween_property(banner, "modulate:a", 1.0, 0.22).set_delay(DEMON_LANDING_TIME if demon_entry else 0.55)
	for path in ["LeftHand", "RightHand"]:
		var hand := boss.get_node_or_null(path) as Node2D
		if hand == null:
			continue
		_save_pose(hand)
		_timeline.tween_property(hand, "position", hand.position + Vector2(0, -22), 0.65).set_delay(0.3).set_trans(Tween.TRANS_SINE)
		_timeline.tween_property(hand, "position", hand.position, 0.35).set_delay(1.85)
	_timeline.chain().tween_interval(1.55)
	_timeline.chain().set_parallel(true)
	_timeline.tween_property(banner, "modulate:a", 0.0, 0.3)
	_timeline.tween_property(top, "modulate:a", 0.0, 0.5)
	_timeline.tween_property(bottom, "modulate:a", 0.0, 0.5)
	_timeline.tween_property(_camera, "global_position", _previous_camera.global_position if is_instance_valid(_previous_camera) else player.global_position, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_timeline.tween_property(_camera, "zoom", original_zoom, 0.55)
	_timeline.chain().tween_callback(finish_now)

func _animate_demon_entry(boss: Node2D) -> bool:
	var body := boss.get_node_or_null("AnimatedSprite2D") as Node2D
	var front := boss.get_node_or_null("AnimatedSprite2D/FrontSword") as Node2D
	var rear := boss.get_node_or_null("AnimatedSprite2D/RearSword") as Node2D
	if body == null or front == null or rear == null:
		return false
	for effect in get_parent().get_children():
		if effect is Node2D and effect.is_in_group(&"enemy_spawn_effects") and effect.global_position.distance_squared_to(boss.global_position) < 16.0 ** 2:
			effect.queue_free()
	for part in [body, front, rear]:
		_save_pose(part)
	var body_rest := body.position
	var front_rest := front.transform
	var rear_rest := rear.transform
	body.position.y -= 170.0
	front.position = Vector2(9, -19)
	rear.position = Vector2(-10, -15)
	front.rotation = PI * 0.5
	rear.rotation = PI * 0.61
	_timeline.tween_property(body, "position", body_rest + Vector2(0, 6), 0.44) \
		.from(body.position).set_delay(DEMON_LANDING_TIME - 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_timeline.tween_callback(_on_demon_landing).set_delay(DEMON_LANDING_TIME)
	_timeline.tween_method(_shake_demon_camera, 0.0, 1.0, 0.30).set_delay(DEMON_LANDING_TIME)
	var lift_delay := DEMON_LANDING_TIME + 0.46
	_timeline.tween_property(body, "position", body_rest, 0.30).set_delay(lift_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(front, "position:y", -24.0, 0.26).set_delay(lift_delay)
	_timeline.tween_property(rear, "position:y", -19.0, 0.26).set_delay(lift_delay)
	_timeline.tween_property(front, "rotation", -1.25, 0.27).set_delay(lift_delay + 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(rear, "rotation", -1.75, 0.27).set_delay(lift_delay + 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(front, "transform", front_rest, 0.35).set_delay(1.86)
	_timeline.tween_property(rear, "transform", rear_rest, 0.35).set_delay(1.86)
	return true

func _on_demon_landing() -> void:
	if not is_instance_valid(_boss):
		return
	var dust := LANDING_DUST.instantiate() as Node2D
	add_child(dust)
	dust.global_position = _boss.global_position + Vector2(0, 2)
	dust.scale = Vector2.ONE * 2.0
	AudioManager.play_sfx(LANDING_SOUND, -3.0, 0.05)

func _shake_demon_camera(progress: float) -> void:
	_camera.offset = Vector2(sin(progress * TAU * 3.0) * 4.0, cos(progress * TAU * 4.0) * 6.0) * (1.0 - progress)

func _save_pose(node: Node2D) -> void:
	_poses.append({"ref": weakref(node), "transform": node.transform})

func panel(parent: Control, left: float, top: float, right: float, bottom: float, color: Color) -> ColorRect:
	var result := ColorRect.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result.anchor_left = left
	result.anchor_top = top
	result.anchor_right = right
	result.anchor_bottom = bottom
	result.color = color
	return result

func label(parent: Control, text: String, size: int, color: Color, top: float, bottom: float) -> Label:
	var result := Label.new()
	parent.add_child(result)
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result.anchor_top = top
	result.anchor_bottom = bottom
	result.text = text
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

func hold(actor: Node) -> void:
	if _actors.has(actor.get_instance_id()):
		return
	get_node("/root/HitStop").cancel_for(actor)
	_actors[actor.get_instance_id()] = {"ref": weakref(actor), "mode": actor.process_mode}
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	for child in actor.find_children("*", "", true, false):
		if child.process_mode != Node.PROCESS_MODE_INHERIT:
			_actors[child.get_instance_id()] = {"ref": weakref(child), "mode": child.process_mode}
			child.process_mode = Node.PROCESS_MODE_DISABLED

func _process(delta: float) -> void:
	elapsed += delta
	if not is_instance_valid(_player) or not is_instance_valid(_boss) or _player.health <= 0 or _boss.health <= 0:
		finish_now()

func finish_now() -> void:
	if _done:
		return
	_restore()
	finished.emit()
	queue_free()

func _restore() -> void:
	if _done:
		return
	_done = true
	if _timeline != null:
		_timeline.kill()
	if is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	for saved in _poses:
		var node = saved.ref.get_ref()
		if is_instance_valid(node):
			node.transform = saved.transform
	for saved in _actors.values():
		var node = saved.ref.get_ref()
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.process_mode = saved.mode
	for saved in _hidden:
		var node = saved.ref.get_ref()
		if is_instance_valid(node):
			node.visible = saved.visible

func _exit_tree() -> void:
	_restore()
