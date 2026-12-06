@tool
extends BTAction

const TARGET_REPATH_DISTANCE: float = 4.0

@export_range(1.0, 1000.0, 1.0) var approach_distance: float = 160.0

var _has_navigation_target := false

func _tick(delta: float) -> Status:
	var enemy := agent as Enemy
	if not is_instance_valid(enemy) or enemy.current_state == Entity.State.DEAD:
		return FAILURE
	if not enemy.is_target_alive():
		return FAILURE
	if enemy.current_state == Entity.State.HURT:
		enemy.move_direction = Vector2.ZERO
		return RUNNING
	var target_position := enemy.target.global_position
	var wait_radius := maxf(enemy.waiting_distance, approach_distance)
	if enemy.global_position.distance_to(target_position) <= wait_radius + 32.0:
		if not enemy.request_attack_turn():
			enemy.wait_and_surround(delta, wait_radius)
			return RUNNING
	if enemy.global_position.distance_to(target_position) <= approach_distance:
		return SUCCESS

	enemy.move_direction = _get_chase_direction(enemy, target_position)
	return RUNNING

func _exit() -> void:
	_has_navigation_target = false
	var enemy := agent as Enemy
	if is_instance_valid(enemy):
		enemy.move_direction = Vector2.ZERO

func _get_chase_direction(enemy: Enemy, target_position: Vector2) -> Vector2:
	var nav_agent := enemy.nav_agent
	var navigation_map := nav_agent.get_navigation_map()
	if NavigationServer2D.map_get_regions(navigation_map).is_empty():
		return enemy.global_position.direction_to(target_position)
	if NavigationServer2D.map_get_iteration_id(navigation_map) == 0:
		return Vector2.ZERO

	var target_movement := nav_agent.target_position.distance_to(target_position)
	if (
		not _has_navigation_target
		or target_movement >= TARGET_REPATH_DISTANCE
		or (target_movement > 0.0 and nav_agent.is_navigation_finished())
	):
		nav_agent.target_position = target_position
		_has_navigation_target = true
	if nav_agent.is_navigation_finished():
		return Vector2.ZERO
	return enemy.global_position.direction_to(nav_agent.get_next_path_position())
