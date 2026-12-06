extends Node
## One shared budget per target, including melee and ranged enemies.
@export_range(1, 8, 1) var max_attackers: int = 2
@export_range(0.0, 3.0, 0.05) var attack_start_interval: float = 0.45
@export_range(1.0, 10.0, 0.5) var approach_timeout: float = 3.0
var _time := 0.0
var _holders: Dictionary = {}
var _queues: Dictionary = {}
var _next_start: Dictionary = {}
var _last_request: Dictionary = {}

func _physics_process(delta: float) -> void:
	_time += delta
	_prune()

func _eligible(enemy: Node, victim: Node) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.is_inside_tree() and enemy.can_reserve_attack_turn(victim)

func _prune() -> void:
	for id in _holders.keys():
		var entry: Dictionary = _holders[id]
		var enemy: Node = entry.enemy.get_ref()
		var victim: Node = entry.target.get_ref()
		if not _eligible(enemy, victim) or (_time >= entry.expires and not enemy.is_attack_in_progress()):
			_holders.erase(id)
	for target_id in _queues.keys():
		var queue: Array = _queues[target_id]
		for i in range(queue.size() - 1, -1, -1):
			var enemy: Node = queue[i].get_ref()
			if not is_instance_valid(enemy) or not _eligible(enemy, enemy.get("target")) or enemy.get("target").get_instance_id() != target_id or _time - float(_last_request.get(enemy.get_instance_id(), -1.0)) > 0.75:
				queue.remove_at(i)
		if queue.is_empty():
			_queues.erase(target_id)
	for id in _last_request.keys():
		if _time - float(_last_request[id]) > approach_timeout:
			_last_request.erase(id)
	for id in _next_start.keys():
		if _time >= _next_start[id]:
			_next_start.erase(id)

func request(enemy: Node, victim: Node) -> bool:
	_prune()
	if not _eligible(enemy, victim):
		return false
	var id := enemy.get_instance_id()
	_last_request[id] = _time
	if _holders.has(id):
		return true
	var target_id := victim.get_instance_id()
	if not _queues.has(target_id):
		_queues[target_id] = []
	var queue: Array = _queues[target_id]
	if not queue.any(func(ref): return ref.get_ref() == enemy):
		queue.append(weakref(enemy))
	var count := 0
	for entry in _holders.values():
		if entry.target.get_ref() == victim:
			count += 1
	if count >= max_attackers or queue[0].get_ref() != enemy:
		return false
	queue.pop_front()
	_holders[id] = {"enemy": weakref(enemy), "target": weakref(victim), "expires": _time + approach_timeout}
	return true

func has_token(enemy: Node) -> bool:
	_prune()
	return _holders.has(enemy.get_instance_id())

func can_start(enemy: Node, victim: Node) -> bool:
	return has_token(enemy) and _time >= float(_next_start.get(victim.get_instance_id(), 0.0))

func attack_started(victim: Node) -> void:
	_next_start[victim.get_instance_id()] = _time + attack_start_interval

func release(enemy: Node) -> void:
	_last_request.erase(enemy.get_instance_id())
	_holders.erase(enemy.get_instance_id())
	for queue in _queues.values():
		for i in range(queue.size() - 1, -1, -1):
			if queue[i].get_ref() == enemy:
				queue.remove_at(i)
