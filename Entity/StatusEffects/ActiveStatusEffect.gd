extends RefCounted

const StatusEffectData = preload("res://Entity/StatusEffects/StatusEffect.gd")

var definition: StatusEffectData
var time_left: float
var stacks := 0
var max_stacks := 1
var damage_per_stack := 0
var _source: WeakRef
var _until_tick: float
var _interval: float

func _init(effect: StatusEffectData, tick_damage: int, stack_limit: int, source: Entity = null) -> void:
	_interval = maxf(effect.tick_interval, 0.1)
	_until_tick = _interval
	refresh(effect, tick_damage, stack_limit, source)

func refresh(effect: StatusEffectData, tick_damage: int, stack_limit: int, source: Entity = null) -> void:
	if tick_damage >= damage_per_stack or get_source() == null:
		_source = weakref(source) if is_instance_valid(source) else null
	damage_per_stack = maxi(damage_per_stack, tick_damage)
	max_stacks = maxi(max_stacks, stack_limit)
	stacks = mini(stacks + 1, max_stacks)
	definition = effect
	time_left = maxf(effect.duration, 0.0)
	_interval = maxf(effect.tick_interval, 0.1)
	# A stream of new hits must not keep postponing a pending damage tick.
	_until_tick = minf(_until_tick, _interval)

func get_source() -> Entity:
	return _source.get_ref() as Entity if _source != null else null

func remaining_damage() -> int:
	if time_left + 0.000001 < _until_tick:
		return 0
	var ticks := 1 + floori((time_left - _until_tick + 0.000001) / _interval)
	return ticks * damage_per_stack * stacks

func advance(target: Entity, delta: float) -> void:
	var active_time := minf(delta, time_left)
	time_left -= active_time
	_until_tick -= active_time
	while _until_tick <= 0.000001 and target.current_state != Entity.State.DEAD:
		_until_tick += _interval
		var previous_health := target.health
		var source := get_source()
		definition.apply_tick(target, damage_per_stack * stacks)
		if is_instance_valid(source):
			source.on_status_damage(definition, previous_health - maxi(target.health, 0))
