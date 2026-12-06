extends "res://Entity/StatusEffects/DamageOverTime.gd"

func get_display_name() -> String:
	return "출혈"

func get_display_color() -> Color:
	return Color("#ff555d")

func get_particle_scene() -> PackedScene:
	return preload("res://Entity/StatusEffects/Effects/BleedBurst.tscn")

func get_damage_type() -> Entity.DamageType:
	return Entity.DamageType.PHYSICAL
