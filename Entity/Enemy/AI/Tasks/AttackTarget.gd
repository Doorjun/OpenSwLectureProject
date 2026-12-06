@tool
extends BTAction

@export var animation_name: StringName = &""
## Negative values use the enemy's normal attack range and lunge settings.
@export var start_distance: float = -1.0
@export var lunge_distance: float = -1.0
@export var lunge_duration: float = -1.0

var _attack_started := false

func _enter() -> void:
	_attack_started = false

func _tick(delta: float) -> Status:
	var enemy := agent as Enemy
	if not is_instance_valid(enemy) or enemy.current_state == Entity.State.DEAD:
		return FAILURE
	if not enemy.is_target_alive() or enemy.current_state == Entity.State.HURT:
		return FAILURE

	if not _attack_started:
		if enemy.current_state not in [Entity.State.IDLE, Entity.State.RUNNING]:
			return FAILURE
		var distance := enemy.attack_range if start_distance < 0.0 else start_distance
		if not enemy.request_attack_turn():
			enemy.wait_and_surround(delta, maxf(enemy.waiting_distance, distance))
			return RUNNING
		if enemy.global_position.distance_to(enemy.target.global_position) > distance:
			enemy.move_to_combat_position(enemy.target.global_position)
			return RUNNING
		if not enemy.get_attack_coordinator().can_start(enemy, enemy.target):
			enemy.move_direction = Vector2.ZERO
			return RUNNING
		enemy.move_direction = Vector2.ZERO
		enemy.aim_at(enemy.target.global_position)
		_attack_started = enemy.attack() if animation_name.is_empty() else enemy.attack_with_animation(animation_name, lunge_distance, lunge_duration)
		if not _attack_started:
			enemy.release_attack_turn()
			return FAILURE
		enemy.get_attack_coordinator().attack_started(enemy.target)

	if enemy.current_state == Entity.State.ATTACKING:
		return RUNNING
	return SUCCESS

func _exit() -> void:
	var enemy := agent as Enemy
	if is_instance_valid(enemy) and enemy.current_state != Entity.State.ATTACKING:
		enemy.release_attack_turn()
		if enemy.current_state != Entity.State.HURT:
			enemy.move_direction = Vector2.ZERO
