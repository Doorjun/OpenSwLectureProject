@tool
extends BTAction
## One persistent branch per hand; the parallel parent ticks both every frame.
@export_enum("Right", "Left") var hand: int = 0

func _generate_name() -> String:
	return "Run right-hand patterns" if hand == 0 else "Run left-hand patterns"

func _tick(_delta: float) -> Status:
	var boss = agent
	if not is_instance_valid(boss) or boss.current_state == Entity.State.DEAD:
		return FAILURE
	if not boss.can_schedule_hand(hand):
		return RUNNING
	if not boss.request_attack_turn():
		return RUNNING
	var coordinator: Node = boss.get_attack_coordinator()
	if not coordinator.can_start(boss, boss.target):
		return RUNNING
	if boss.start_random_hand_pattern(hand):
		coordinator.attack_started(boss.target)
	elif not boss.is_attack_in_progress():
		boss.release_attack_turn()
	return RUNNING
