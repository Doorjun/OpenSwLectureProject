extends MainMenuUI

const BUTTON_WIDTH := 354.0


func _build() -> void:
	var background := ColorRect.new()
	background.color = theme_data.bg_color
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var artwork := TextureRect.new()
	artwork.texture = theme_data.background_texture
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.33, 0.60])
	gradient.colors = PackedColorArray([
		Color(0.014, 0.025, 0.036, 0.68),
		Color(0.014, 0.025, 0.036, 0.36),
		Color(0.014, 0.025, 0.036, 0.0),
	])
	var scrim_texture := GradientTexture2D.new()
	scrim_texture.gradient = gradient
	scrim_texture.width = 512
	scrim_texture.height = 2
	var scrim := TextureRect.new()
	scrim.texture = scrim_texture
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var alignment := VBoxContainer.new()
	alignment.anchor_left = 0.083
	alignment.anchor_right = 0.92
	alignment.anchor_bottom = 1.0
	alignment.alignment = BoxContainer.ALIGNMENT_CENTER
	alignment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(alignment)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.custom_minimum_size.x = theme_data.menu_max_width
	column.add_theme_constant_override("separation", 12)
	alignment.add_child(column)

	var title := Label.new()
	title.text = theme_data.game_title.to_upper()
	title.add_theme_font_size_override("font_size", theme_data.title_font_size)
	title.add_theme_color_override("font_color", theme_data.text)
	title.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.04, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("line_spacing", -20)
	column.add_child(title)

	var rule := ColorRect.new()
	rule.color = theme_data.accent
	rule.custom_minimum_size = Vector2(72, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	column.add_child(_spacer(12))

	_first_button = _add_button(column, "게임 시작", _on_play)
	_style_action(_first_button, true)
	if show_options:
		_style_action(_add_button(column, "설정", _open_options))
	if show_credits:
		_style_action(_add_button(column, "제작 정보", _open_credits))
	if show_quit:
		_style_action(_add_button(column, "게임 종료", _on_quit))


func _style_action(button: Button, primary: bool = false) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size = Vector2(BUTTON_WIDTH, 66 if primary else 52)

	var normal := _button_box(theme_data.accent if primary else theme_data.button_bg)
	var hover := _button_box(theme_data.accent_hover if primary else theme_data.button_bg_hover)
	var pressed := _button_box(theme_data.accent.lerp(theme_data.bg_color, 0.14) if primary else theme_data.button_bg_pressed)
	hover.border_color = theme_data.accent
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	var focus := _button_box(Color.TRANSPARENT)
	focus.border_color = theme_data.accent_hover
	focus.set_border_width_all(2)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	button.add_theme_stylebox_override("focus", focus)

	if primary:
		for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			button.add_theme_color_override(color, theme_data.bg_color)


func _button_box(fill: Color) -> StyleBoxFlat:
	var box := theme_data.button_normal_stylebox()
	box.bg_color = fill
	box.border_color = theme_data.panel_border
	box.set_border_width_all(1)
	box.content_margin_left = 22.0
	return box
