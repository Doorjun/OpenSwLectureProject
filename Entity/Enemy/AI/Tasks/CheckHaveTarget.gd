@tool
extends BTCondition

func _tick(_delta: float) -> Status:
	var enemy := agent as Enemy

	if is_instance_valid(enemy) and enemy.is_target_alive():
		return SUCCESS
	return FAILURE
