extends Weapon

@onready var holy_shield: AnimatedSprite2D = $HolyShield

var _guard_active := false

func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(attack_source):
		key_set_holy_guard(false)
		return
	if attack_source.current_state != Entity.State.ATTACKING:
		key_set_holy_guard(false)
	holy_shield.global_position = attack_source.body_sprite.global_position
	holy_shield.global_rotation = 0.0

func key_set_holy_guard(enabled: bool) -> void:
	_guard_active = enabled
	holy_shield.visible = enabled
	if enabled:
		holy_shield.global_position = attack_source.body_sprite.global_position
		holy_shield.frame = 0
		holy_shield.play("guard")
	else:
		holy_shield.stop()

func get_damage_taken_multiplier() -> float:
	if _guard_active and is_instance_valid(attack_source) and attack_source.current_state == Entity.State.ATTACKING:
		return 0.5
	return 1.0

func interrupt_attack() -> void:
	key_set_holy_guard(false)
	super()
