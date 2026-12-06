extends Node2D

const CLASSES: Array[PlayerClassData] = [
	preload("res://Entity/Player/Classes/Swordsman.tres"),
	preload("res://Entity/Player/Classes/Archer.tres"),
]
const DEFAULT_FRAMES = preload("res://Entity/Player/Classes/KnightFrames.tres")
const PORTRAIT_SIZE := Vector2(176, 176)

@onready var main_menu: MainMenuUI = $UILayer/MainMenuUI

var _selection: Control
var _stage: Control
var _portraits: Array[Button] = []
var _name_label: Label
var _detail: Label
var _start_button: Button
var _error: Label
var _target_slot := 0
var _wheel_position := 0.0
var _rotation_tween: Tween


func _ready() -> void:
	var menu_theme := main_menu.theme_data
	_selection = Control.new()
	$UILayer.add_child(_selection)
	_selection.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selection.hide()

	var background := ColorRect.new()
	background.color = menu_theme.bg_color
	_selection.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_selection.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", menu_theme.panel_stylebox())
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	panel.add_child(content)

	_add_label(content, "직업 선택", menu_theme.heading_font_size, menu_theme.text)
	_build_carousel(content)
	_name_label = _add_label(content, "", 42, menu_theme.accent_hover)
	_detail = _add_label(content, "", 24, menu_theme.text_dim)
	_detail.custom_minimum_size.y = 64
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_error = _add_label(content, "던전을 열 수 없습니다.", menu_theme.body_font_size, Color("#e78d81"))
	_error.hide()
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 14)
	content.add_child(actions)
	_add_button(actions, "뒤로", Vector2(130, 48)).pressed.connect(_close)
	_start_button = _add_button(actions, "던전 입장", Vector2(250, 48))
	_start_button.pressed.connect(_start_run)
	main_menu.play_pressed.connect(_open)


func _build_carousel(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	_add_arrow(row, "‹", "이전 직업", -1)

	_stage = Control.new()
	_stage.custom_minimum_size = Vector2(748, 248)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_stage)
	_stage.resized.connect(_layout_portraits)
	for index in range(CLASSES.size()):
		var data := CLASSES[index]
		var portrait := _add_button(_stage, "", PORTRAIT_SIZE)
		portrait.size = PORTRAIT_SIZE
		portrait.focus_mode = Control.FOCUS_NONE
		portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		portrait.tooltip_text = data.display_name
		portrait.pressed.connect(_choose_portrait.bind(index))
		_portraits.append(portrait)

		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = data.body_frames if data.body_frames != null else DEFAULT_FRAMES
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = PORTRAIT_SIZE / 2.0
		sprite.scale = Vector2.ONE * 4.25
		portrait.add_child(sprite)
		sprite.play(&"Idle")

	_add_arrow(row, "›", "다음 직업", 1)


func _add_arrow(parent: HBoxContainer, caption: String, hint: String, direction: int) -> void:
	var button := _add_button(parent, caption, Vector2(58, 58))
	button.add_theme_font_size_override("font_size", 34)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = hint
	button.pressed.connect(_step.bind(direction))


func _add_button(parent: Control, caption: String, minimum: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = minimum
	main_menu.theme_data.apply_to_button(button)
	parent.add_child(button)
	return button


func _add_label(parent: Control, caption: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _open() -> void:
	main_menu.hide()
	_error.hide()
	_selection.show()
	_update_selection()
	_layout_portraits()
	_start_button.grab_focus()


func _close() -> void:
	if _rotation_tween != null:
		_rotation_tween.kill()
	_wheel_position = float(_target_slot)
	_selection.hide()
	main_menu.show()
	main_menu.focus_default()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_selection) or not _selection.visible:
		return
	if event.is_action_pressed("ui_left", true):
		_step(-1)
	elif event.is_action_pressed("ui_right", true):
		_step(1)
	elif event.is_action_pressed("ui_cancel"):
		_close()
	else:
		return
	get_viewport().set_input_as_handled()


func _choose_portrait(index: int) -> void:
	var distance := posmod(index - _target_slot, CLASSES.size())
	if distance > CLASSES.size() / 2.0:
		distance -= CLASSES.size()
	_step(distance)


func _step(direction: int) -> void:
	if direction == 0 or CLASSES.size() < 2:
		return
	_target_slot += direction
	_update_selection()
	if _rotation_tween != null:
		_rotation_tween.kill()
	if Settings.get_value("a11y.reduce_motion", false):
		_move_wheel(float(_target_slot))
		return
	_rotation_tween = create_tween()
	_rotation_tween.tween_method(_move_wheel, _wheel_position, float(_target_slot), 0.34) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _update_selection() -> void:
	var selected_index := posmod(_target_slot, CLASSES.size())
	var selected := CLASSES[selected_index]
	_name_label.text = selected.display_name
	_detail.text = selected.description
	for index in range(_portraits.size()):
		var style := main_menu.theme_data.button_normal_stylebox()
		if index == selected_index:
			style.border_color = main_menu.theme_data.accent
			style.set_border_width_all(2)
		_portraits[index].add_theme_stylebox_override("normal", style)


func _move_wheel(position_value: float) -> void:
	_wheel_position = position_value
	_layout_portraits()


func _layout_portraits() -> void:
	for index in range(_portraits.size()):
		var angle := TAU * (index - _wheel_position) / CLASSES.size()
		var depth := (cos(angle) + 1.0) * 0.5
		var back := 1.0 - depth
		var offset := Vector2(sin(angle) * 167.0 + back * 190.0, -45.0 * back)
		var portrait := _portraits[index]
		portrait.pivot_offset = PORTRAIT_SIZE / 2.0
		portrait.position = _stage.size / 2.0 + offset - portrait.pivot_offset
		portrait.scale = Vector2.ONE * lerpf(0.70, 1.0, depth)
		portrait.modulate = Color.WHITE.lerp(Color(0.53, 0.59, 0.68, 0.88), back)
		portrait.z_index = roundi(depth * 8.0)


func _start_run() -> void:
	PlayerClassData.pending_selection = CLASSES[posmod(_target_slot, CLASSES.size())]
	if get_tree().change_scene_to_file("res://Dungeon/Dungeon.tscn") != OK:
		PlayerClassData.pending_selection = null
		_error.show()
