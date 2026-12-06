extends Area2D

signal collected

enum State { IDLE, SCATTERING, WAITING, PULLING, QUEUED, ABSORBING }

const SCATTER_TIME := 0.24
const SCATTER_DRAG := 520.0
const MIN_PULL_SPEED := 85.0
const MAX_PULL_SPEED := 380.0
const PULL_ACCELERATION := 820.0
const COLLECT_DISTANCE := 4.0
const QUEUE_ENTRY_DISTANCE := 18.0
const GATHER_RADIUS := 8.0
const FOLLOW_RESPONSE := 12.0
const ABSORB_SPEED := 540.0

## Gold uses the same scattering, attraction and absorption queue as experience.
@export var is_gold := false

var state := State.IDLE
var amount := 0
var _scatter_velocity := Vector2.ZERO
var _scatter_left := 0.0
var _target: Player
var _pull_speed := MIN_PULL_SPEED
var _gather_offset := Vector2.ZERO

func _ready() -> void:
	set_physics_process(false)

func activate(value: int, world_position: Vector2, velocity: Vector2) -> void:
	amount = value
	global_position = world_position
	_scatter_velocity = velocity
	_scatter_left = SCATTER_TIME
	_pull_speed = MIN_PULL_SPEED
	_target = null
	state = State.SCATTERING
	monitoring = true
	show()
	set_physics_process(true)

func deactivate() -> void:
	state = State.IDLE
	amount = 0
	_target = null
	monitoring = false
	hide()
	set_physics_process(false)

func begin_absorption(player: Player) -> bool:
	if state != State.QUEUED or _target != player:
		return false
	state = State.ABSORBING
	return true

func _physics_process(delta: float) -> void:
	if state == State.SCATTERING:
		_scatter_left = maxf(_scatter_left - delta, 0.0)
		_scatter(delta)
		if _scatter_left == 0.0:
			state = State.PULLING if is_instance_valid(_target) else State.WAITING
		return

	if not is_instance_valid(_target) or _target.current_state == Entity.State.DEAD:
		_target = null
		_pull_speed = MIN_PULL_SPEED
		state = State.WAITING
		monitoring = true
		set_physics_process(false)
		return

	var center := _target.global_position + Vector2(0, -8)
	match state:
		State.PULLING:
			_pull_toward(center, delta)
		State.QUEUED:
			# Preserve the approach side and let the particle lag behind a moving player.
			var follow_weight := 1.0 - exp(-FOLLOW_RESPONSE * delta)
			global_position = global_position.lerp(center + _gather_offset, follow_weight)
		State.ABSORBING:
			global_position = global_position.move_toward(center, ABSORB_SPEED * delta)
			if global_position.distance_squared_to(center) <= COLLECT_DISTANCE * COLLECT_DISTANCE:
				_target.complete_experience_pickup(self, amount)
				collected.emit()

func _pull_toward(center: Vector2, delta: float) -> void:
	_pull_speed = move_toward(_pull_speed, MAX_PULL_SPEED, PULL_ACCELERATION * delta)
	global_position = global_position.move_toward(center, _pull_speed * delta)
	var offset := global_position - center
	if offset.length_squared() <= QUEUE_ENTRY_DISTANCE * QUEUE_ENTRY_DISTANCE:
		state = State.QUEUED
		_gather_offset = offset.limit_length(GATHER_RADIUS) * randf_range(0.55, 1.0)
		_target.queue_experience_pickup(self)

func _scatter(delta: float) -> void:
	if _scatter_velocity.is_zero_approx():
		return
	var destination := global_position + _scatter_velocity * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, destination, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = destination
		_scatter_velocity = _scatter_velocity.move_toward(Vector2.ZERO, SCATTER_DRAG * delta)
	else:
		_scatter_velocity = Vector2.ZERO

func _on_area_entered(area: Area2D) -> void:
	if state not in [State.WAITING, State.SCATTERING] or is_instance_valid(_target):
		return
	var player := area.owner as Player
	if player == null or player.current_state == Entity.State.DEAD:
		return
	_target = player
	if state == State.WAITING:
		state = State.PULLING
	set_deferred("monitoring", false)
	set_physics_process(true)
