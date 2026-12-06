extends "res://Entity/StatusEffects/DamageOverTime.gd"

func get_display_name() -> String:
	return "독"

func get_display_color() -> Color:
	return Color("#cf83ff")

func get_particle_scene() -> PackedScene:
	return preload("res://Entity/StatusEffects/Effects/PoisonBurst.tscn")

func get_damage_type() -> Entity.DamageType:
	return Entity.DamageType.MAGIC
