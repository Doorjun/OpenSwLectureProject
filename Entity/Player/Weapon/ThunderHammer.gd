extends Weapon

const THUNDER_STRIKE = preload("res://Entity/Effects/ThunderStrike.tscn")
const STRIKE_COUNT := 5
const STRIKE_SPACING := 28.0
const STRIKE_INTERVAL := 0.08

func key_play_thunder_strike() -> void:
	if not is_instance_valid(attack_source):
		return
	var origin: Vector2 = $AttackPivot/Hand1Pivot/LightningPoint.global_position
	var direction := attack_direction.normalized()
	var damage := _calculate_damage(100, damage_type)
	var sequence := create_tween()
	for index in range(STRIKE_COUNT):
		if index > 0:
			sequence.tween_interval(STRIKE_INTERVAL / maxf(attack_source.attack_speed, 0.01))
		sequence.tween_callback(_spawn_strike.bind(origin + direction * STRIKE_SPACING * index, damage))

func _spawn_strike(impact_position: Vector2, damage: int) -> void:
	if not is_instance_valid(attack_source):
		return
	var effect := THUNDER_STRIKE.instantiate()
	effect.damage = damage
	effect.damage_type = damage_type
	effect.attack_source = attack_source
	effect.target_mask = target_hitbox_mask
	effect.hit_direction = attack_direction
	effect.defense_penetration = _get_defense_penetration(damage_type)
	effect.top_level = true
	effect.position = impact_position - Vector2(0, 16)
	attack_source.get_parent().add_child(effect)
