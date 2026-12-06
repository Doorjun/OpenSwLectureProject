extends Node

var _stops: Dictionary[int, Dictionary] = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	get_tree().scene_changed.connect(cancel)

func play(target: Node, duration: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree() or target.is_queued_for_deletion():
		return
	if target.get_meta(&"is_boss", false):
		return
	if duration <= 0.0 or get_tree().paused:
		return
	var id := target.get_instance_id()
	var end := Time.get_ticks_usec() + roundi(duration * 1000000.0)
	if _stops.has(id):
		_stops[id].end = maxi(_stops[id].end, end)
	else:
		_stops[id] = {"target": weakref(target), "mode": target.process_mode, "end": end}
		target.process_mode = Node.PROCESS_MODE_DISABLED
	set_process(true)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	for id in _stops.keys():
		if _stops[id].target.get_ref() == null or now >= _stops[id].end:
			_restore(id)
	if _stops.is_empty():
		set_process(false)

func cancel() -> void:
	for id in _stops.keys():
		_restore(id)
	set_process(false)

func cancel_for(target: Node) -> void:
	if is_instance_valid(target) and _stops.has(target.get_instance_id()):
		_restore(target.get_instance_id())

func _restore(id: int) -> void:
	var target: Node = _stops[id].target.get_ref()
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		target.process_mode = _stops[id].mode
	_stops.erase(id)

func _exit_tree() -> void:
	cancel()
