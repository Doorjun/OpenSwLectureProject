extends "res://Entity/StatusEffects/StatusEffect.gd"

@export_range(1, 100, 1, "or_greater") var damage_per_tick: int = 4

func get_tick_damage() -> int:
	return damage_per_tick

func apply_tick(target: Entity, damage: int) -> void:
	if damage <= 0 or target.current_state == Entity.State.DEAD:
		return
	play_particles(target)
	target.take_damage(
		damage, null, Vector2.ZERO, get_damage_type(), 0, null,
		0.0, [], Vector2i(-1, 0), get_display_color(), false
	)

func get_damage_type() -> Entity.DamageType:
	return Entity.DamageType.PHYSICAL
