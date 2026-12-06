@tool
extends BTCondition

@export_range(0.0, 1000.0, 1.0) var minimum_distance: float = 0.0
@export_range(0.0, 1000.0, 1.0) var maximum_distance: float = 1000.0

func _tick(_delta: float) -> Status:
	var enemy := agent as Enemy
	if not is_instance_valid(enemy) or not enemy.is_target_alive():
		return FAILURE
	var distance := enemy.global_position.distance_to(enemy.target.global_position)
	return SUCCESS if distance >= minimum_distance and distance <= maximum_distance else FAILURE
