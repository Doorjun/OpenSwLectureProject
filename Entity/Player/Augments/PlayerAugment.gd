class_name PlayerAugment
extends RefCounted

enum Rarity { COMMON, RARE, UNIQUE, LEGENDARY }

var title: String
var description: String
var symbol: String
var accent: Color
var rarity: Rarity
var repeatable: bool

func _init(
	augment_title: String, effect: String, glyph: String, color: Color,
	tier: Rarity, can_repeat: bool = true
) -> void:
	title = augment_title
	description = effect
	symbol = glyph
	accent = color
	rarity = tier
	repeatable = can_repeat

func apply_to(_player: Player) -> void:
	push_error("PlayerAugment subclasses must implement apply_to().")
