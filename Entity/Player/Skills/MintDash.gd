extends "res://Entity/Player/Skills/SkySlash.gd"

signal killing_blow(target: Entity)
var dash_distance := 160.0
var dash_duration := 0.3
var _dash_time_left := 0.0
var _dash_started := false
var _original_exceptions: Array[WeakRef] = []
var _ignored_bodies: Dictionary = {}

func configure(source: Entity, data: Resource, facing: Vector2) -> void:
	super(source,data,facing)
	dash_distance = float(data.get("dash_distance"))
	dash_duration = maxf(float(data.get("dash_duration")),0.01)
	caster.knockback_velocity = Vector2.ZERO

func _ready() -> void:
	super()
	damage_dealt.connect(_check_kill)
	for body in caster.get_collision_exceptions():
		if is_instance_valid(body):
			_original_exceptions.append(weakref(body))
	_ignore_enemies()

func set_active(value: bool) -> void:
	super(value)
	if value and not _dash_started:
		_dash_started = true
		_dash_time_left = dash_duration

func get_cast_velocity(delta: float) -> Vector2:
	if _finished or _dash_time_left <= 0.0 or delta <= 0.0:
		return Vector2.ZERO
	var step := minf(delta,_dash_time_left)
	_dash_time_left = maxf(0.0,_dash_time_left-step)
	return direction*(dash_distance/dash_duration)*step/delta

func _physics_process(delta: float) -> void:
	if is_instance_valid(caster):
		global_position = caster.body_sprite.global_position
		global_rotation = direction.angle()
		_ignore_enemies()
	super(delta)

func _ignore_enemies() -> void:
	if not is_instance_valid(caster):
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is PhysicsBody2D or enemy == caster or enemy.is_queued_for_deletion():
			continue
		var id := enemy.get_instance_id()
		if _ignored_bodies.has(id) or _original_exceptions.any(func(ref): return ref.get_ref()==enemy):
			continue
		caster.add_collision_exception_with(enemy)
		_ignored_bodies[id] = enemy.get_rid()
		# Remove the RID before the enemy's physics body is destroyed.
		enemy.tree_exiting.connect(_remove_ignored_body.bind(id),CONNECT_ONE_SHOT)

func _remove_ignored_body(id: int) -> void:
	if _ignored_bodies.has(id):
		if is_instance_valid(caster):
			PhysicsServer2D.body_remove_collision_exception(caster.get_rid(),_ignored_bodies[id])
		_ignored_bodies.erase(id)

func _block_projectiles(_excluded: Array[RID]) -> void:
	# This skill passes through projectiles under invulnerability, without parrying.
	pass

func _check_kill(victim: Entity) -> void:
	if is_instance_valid(victim) and victim.health <= 0 and victim.current_state == victim.State.DEAD:
		killing_blow.emit(victim)

func _restore_collisions() -> void:
	for id in _ignored_bodies.keys():
		_remove_ignored_body(id)

func finish() -> void:
	_dash_time_left = 0.0
	_restore_collisions()
	super()

func _exit_tree() -> void:
	_restore_collisions()
	if not _finished:
		_finished = true
		finished.emit()
