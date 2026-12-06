extends CanvasLayer

@onready var dungeon = get_parent()
var active := false
var elapsed := 0.0
var _overlay: Control
var _card: VBoxContainer
var _stats: Label
var _error: Label
var _retry_button: Button
var _title_button: Button
var _camera: Camera2D
var _hidden: Array[Dictionary] = []
var _intro: Tween
var _pause_was_enabled := true
var _observed_player: Node2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	_build()
	dungeon.dungeon_generated.connect(_on_generated)

func _process(delta: float) -> void:
	if not active and not get_tree().paused and is_instance_valid(dungeon.player):
		elapsed += delta

func _on_generated(_seed: int) -> void:
	var player: Node2D = dungeon.player
	if player == _observed_player:
		return
	_reset()
	elapsed = 0.0
	_observed_player = player
	player.died.connect(_on_player_died.bind(weakref(player)), CONNECT_ONE_SHOT)

func _on_player_died(reference: WeakRef) -> void:
	var player = reference.get_ref()
	if active or not is_instance_valid(player) or player != dungeon.player:
		return
	active = true
	for room in dungeon.rooms:
		if room.room_type == &"boss" and room.intro_active:
			room._intro.finish_now()
	var pause_menu = dungeon.get_node("PauseMenuUI")
	_pause_was_enabled = pause_menu.listen_for_pause_action
	if pause_menu.visible:
		pause_menu.resume()
	var selection = dungeon.get_node("AugmentSelection")
	if selection.overlay.visible:
		selection._close()
	var developer = dungeon.get_node("DeveloperTools")
	developer.close()
	pause_menu.listen_for_pause_action = false
	for node in [player.get_node_or_null("HUD"), dungeon.get_node("DungeonUI"), developer.toggle_button]:
		_hidden.append({"ref": weakref(node), "visible": node.visible})
		node.hide()
	var cleared := 0
	for room in dungeon.rooms:
		if room._enemies_spawned and room.encounter_cleared:
			cleared += 1
	var seconds := int(elapsed)
	_stats.text = "%s  ·  레벨 %d\n생존 시간  %02d:%02d\n클리어한 방  %d" % [player.class_data.display_name if player.class_data != null else "모험가", player.level, seconds / 60, seconds % 60, cleared]
	var previous := get_viewport().get_camera_2d()
	if previous != null:
		_camera = Camera2D.new()
		_camera.position = previous.get_screen_center_position()
		_camera.zoom = previous.zoom
		dungeon.add_child(_camera)
		_camera.make_current()
	_overlay.show()
	_overlay.modulate.a = 0.0
	_card.modulate.a = 0.0
	_retry_button.disabled = true
	_title_button.disabled = true
	_error.hide()
	_intro = create_tween()
	_intro.tween_property(_overlay, "modulate:a", 1.0, 0.65)
	_intro.tween_callback(_freeze_run)
	_intro.tween_property(_card, "modulate:a", 1.0, 0.3)
	_intro.tween_callback(func():
		_retry_button.disabled = false
		_title_button.disabled = false
		_retry_button.grab_focus()
	)

func _freeze_run() -> void:
	if active:
		get_tree().paused = true

func _input(event: InputEvent) -> void:
	if active and (event.is_action("pause") or event.is_action("class_skill") or event.is_action("attack")):
		get_viewport().set_input_as_handled()

func _retry() -> void:
	if not active or _retry_button.disabled:
		return
	if not dungeon.regenerate(dungeon.current_seed):
		_error.text = "던전을 다시 생성하지 못했습니다. 다시 시도해 주세요."
		_error.show()

func _return_title() -> void:
	if not active or _title_button.disabled:
		return
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://UI/Title/Title.tscn")
	if error != OK:
		get_tree().paused = true
		_error.text = "시작 화면을 열지 못했습니다. 다시 시도해 주세요."
		_error.show()

func _reset() -> void:
	if _intro != null:
		_intro.kill()
	if active:
		get_tree().paused = false
		dungeon.get_node("PauseMenuUI").listen_for_pause_action = _pause_was_enabled
	active = false
	_overlay.hide()
	for saved in _hidden:
		var node = saved.ref.get_ref()
		if is_instance_valid(node):
			node.visible = saved.visible
	_hidden.clear()
	if is_instance_valid(_camera):
		_camera.queue_free()
	_camera = null
	if is_instance_valid(dungeon.player):
		dungeon.player.get_node("Camera2D").make_current()

func _build() -> void:
	_overlay = Control.new()
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.025, 0.012, 0.025, 0.88)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = VBoxContainer.new()
	_card.custom_minimum_size = Vector2(620, 0)
	_card.add_theme_constant_override("separation", 24)
	center.add_child(_card)
	_add_label("모험의 끝", 24, Color("b58d91"))
	_add_label("GAME OVER", 82, Color("e16b70"))
	_add_label("쓰러져도, 다음 모험은 계속됩니다.", 24, Color("c2b6bf"))
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = Color("68353f")
	_card.add_child(divider)
	_stats = _add_label("", 28, Color("f1ded0"))
	_stats.add_theme_constant_override("line_spacing", 16)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	_card.add_child(spacer)
	var theme_data = preload("res://addons/settings_menus/resources/default_menu_theme.tres")
	_retry_button = _button("다시 도전", theme_data)
	_retry_button.pressed.connect(_retry)
	_title_button = _button("시작 화면으로", theme_data)
	_title_button.pressed.connect(_return_title)
	_error = _add_label("", 20, Color("ff9898"))
	_overlay.hide()

func _add_label(text: String, size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	_card.add_child(result)
	return result

func _button(text: String, theme_data: Resource) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 64
	theme_data.apply_to_button(result)
	_card.add_child(result)
	return result
