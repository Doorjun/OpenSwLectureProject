@tool
extends BTAction

@export_range(0.1, 30.0, 0.1, "or_greater") var flee_duration: float = 2.0

var _target: Entity
var _time_left: float = 0.0

func _enter() -> void:
	var enemy := agent as Enemy
	_target = enemy.target if is_instance_valid(enemy) else null
	_time_left = flee_duration

func _tick(delta: float) -> Status:
	var enemy := agent as Enemy
	if not is_instance_valid(enemy) or enemy.current_state == Entity.State.DEAD:
		return FAILURE
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		return FAILURE
	if _target.current_state == Entity.State.DEAD:
		return FAILURE
	if not enemy.is_target_alive() or enemy.target != _target:
		return FAILURE
	if enemy.current_state == Entity.State.HURT:
		enemy.move_direction = Vector2.ZERO
		return RUNNING
	if _time_left <= 0.0:
		return SUCCESS

	var direction := _target.global_position.direction_to(enemy.global_position)
	if direction.is_zero_approx():
		direction = Vector2.LEFT if enemy.body_sprite.flip_h else Vector2.RIGHT
	enemy.move_direction = direction
	_time_left -= delta
	return RUNNING

func _exit() -> void:
	var enemy := agent as Enemy
	if is_instance_valid(enemy):
		enemy.move_direction = Vector2.ZERO
	_target = null
