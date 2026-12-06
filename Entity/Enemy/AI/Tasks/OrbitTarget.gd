@tool
extends BTAction

@export_range(1.0, 1000.0, 1.0) var orbit_distance: float = 120.0
@export_range(0.1, 30.0, 0.1) var orbit_duration: float = 2.0
@export var clockwise: bool = true

var _time_left: float = 0.0
var _turn_time_left: float = 0.0
var _turn_direction: float = 1.0
var _desired_distance: float = 120.0

func _enter() -> void:
	_time_left = orbit_duration
	_turn_direction = 1.0 if clockwise else -1.0
	_start_leg()

func _tick(delta: float) -> Status:
	var enemy := agent as Enemy
	if not is_instance_valid(enemy) or enemy.current_state == Entity.State.DEAD:
		return FAILURE
	if not enemy.is_target_alive():
		return FAILURE

	_time_left -= delta
	if _time_left <= 0.0:
		return SUCCESS

	_turn_time_left -= delta
	if _turn_time_left <= 0.0:
		_turn_direction = -_turn_direction
		_start_leg()

	var offset := enemy.global_position - enemy.target.global_position
	var radial := offset.normalized()
	if offset.is_zero_approx():
		radial = Vector2.RIGHT

	# Aim along the circle while correcting any error in the desired radius.
	var tangent := Vector2(-radial.y, radial.x) * _turn_direction
	var radial_error := (_desired_distance - offset.length()) / orbit_distance
	enemy.move_direction = (tangent + radial * clampf(radial_error * 4.0, -2.0, 2.0)).normalized()
	return RUNNING

func _start_leg() -> void:
	_turn_time_left = randf_range(0.35, 0.75)
	_desired_distance = orbit_distance * randf_range(0.9, 1.1)

func _exit() -> void:
	var enemy := agent as Enemy
	if is_instance_valid(enemy):
		enemy.move_direction = Vector2.ZERO
