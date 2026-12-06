extends "res://UI/Augments/AugmentCard.gd"

var weapon_item: Resource

func show_weapon(item: Resource) -> void:
	weapon_item = item
	var color: Color = item.RARITY_COLORS[item.rarity]
	rarity.text = item.RARITY_LABELS[item.rarity]
	rarity.add_theme_color_override("font_color", color)
	title.text = item.display_name
	description.text = "선택하면 장착합니다.\n현재 무기는 바닥에 내려놓습니다."
	symbol.text = ""
	var image := TextureRect.new()
	image.texture = item.icon
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.offset_top = 12
	image.offset_bottom = -12
	add_theme_stylebox_override("normal", _card_style(PIXEL_NORMAL, color))
	add_theme_stylebox_override("hover", _card_style(PIXEL_HOVER, color.lightened(0.18)))
	add_theme_stylebox_override("pressed", _card_style(PIXEL_PRESSED, color))
	var focus := _card_style(PIXEL_FOCUS, color.lightened(0.3))
	focus.draw_center = false
	add_theme_stylebox_override("focus", focus)
