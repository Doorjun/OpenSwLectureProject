extends Button

const PIXEL_NORMAL = preload("res://asset/UI/Augments/card_normal.png")
const PIXEL_HOVER = preload("res://asset/UI/Augments/card_hover.png")
const PIXEL_PRESSED = preload("res://asset/UI/Augments/card_pressed.png")
const PIXEL_FOCUS = preload("res://asset/UI/Augments/card_focus.png")

const RARITY_LABELS := {
	PlayerAugment.Rarity.COMMON: "일반",
	PlayerAugment.Rarity.RARE: "희귀",
	PlayerAugment.Rarity.UNIQUE: "유니크",
	PlayerAugment.Rarity.LEGENDARY: "레전더리",
}
const RARITY_COLORS := {
	PlayerAugment.Rarity.COMMON: Color("#b4bdcf"),
	PlayerAugment.Rarity.RARE: Color("#82baff"),
	PlayerAugment.Rarity.UNIQUE: Color("#d1a0ff"),
	PlayerAugment.Rarity.LEGENDARY: Color("#ffd080"),
}

@onready var rarity: Label = $Content/Rarity
@onready var symbol: Label = $Content/Symbol
@onready var title: Label = $Content/Title
@onready var description_scroll: ScrollContainer = $Content/DescriptionScroll
@onready var description: Label = $Content/DescriptionScroll/Description

var augment: PlayerAugment

func show_augment(choice: PlayerAugment) -> void:
	augment = choice
	var rarity_color: Color = RARITY_COLORS[choice.rarity]
	rarity.text = RARITY_LABELS[choice.rarity]
	rarity.add_theme_color_override("font_color", rarity_color)
	symbol.text = choice.symbol
	symbol.add_theme_color_override("font_color", choice.accent)
	title.text = choice.title
	description.text = choice.description
	description_scroll.scroll_vertical = 0
	add_theme_stylebox_override("normal", _card_style(PIXEL_NORMAL, rarity_color))
	add_theme_stylebox_override("hover", _card_style(PIXEL_HOVER, rarity_color.lightened(0.18)))
	add_theme_stylebox_override("pressed", _card_style(PIXEL_PRESSED, rarity_color))
	var focus := _card_style(PIXEL_FOCUS, rarity_color.lightened(0.3))
	focus.draw_center = false
	add_theme_stylebox_override("focus", focus)

func _card_style(texture: Texture2D, tint: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 6.0)
	return style
