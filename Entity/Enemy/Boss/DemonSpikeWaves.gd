extends Node2D

const Crimson = preload("res://Entity/Enemy/Boss/CrimsonEffect.gd")
const SPIKE_SHEET := preload("res://asset/AI_Generated_Effect/CrimsonBloodspikeStraight.png")
const ERUPTION_SOUND := preload("res://Audio/Sources/kenney_impact-sounds/Audio/impactMining_003.ogg")
const COUNTS := [38, 30, 24, 28, 24]
const INNER_RADII := [12.0, 58.0, 108.0, 158.0, 208.0]
const OUTER_RADII := [160.0, 220.0, 238.0, 298.0, 366.0]
const SPIKE_RADIUS := 11.0
const WARNING_TIME := 0.52
const ERUPTION_TIME := 0.14

var source: Entity
var victim: Entity
var _wave := 0
var _spikes := PackedVector3Array()
var _warning := true
var _elapsed := 0.0
var _speed := 1.0

func _ready() -> void:
	_speed = maxf(source.attack_speed, 0.01)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	_prepare_wave()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(source) or source.current_state == Entity.State.DEAD \
			or not is_instance_valid(victim) or victim.current_state == Entity.State.DEAD:
		queue_free()
		return
	_elapsed += delta * _speed
	if _warning:
		queue_redraw()
		if _elapsed < WARNING_TIME:
			return
		_elapsed -= WARNING_TIME
		_warning = false
		_show_spikes()
	elif _elapsed >= ERUPTION_TIME:
		_hit_victim()
		_wave += 1
		if _wave < COUNTS.size():
			_elapsed -= ERUPTION_TIME
			_warning = true
			_prepare_wave()
		else:
			set_physics_process(false)
			var cleanup := create_tween()
			cleanup.tween_interval(0.45 / _speed)
			cleanup.tween_callback(queue_free)

func _prepare_wave() -> void:
	_spikes.clear()
	var count: int = COUNTS[_wave]
	var inner: float = INNER_RADII[_wave]
	var outer: float = OUTER_RADII[_wave]
	var spacing := TAU / count
	var offset := randf_range(0.0, TAU)
	for index in range(count):
		var direction := Vector2.from_angle(offset + (index + randf_range(-0.3, 0.3)) * spacing)
		var ray := _wall_ray(global_position, global_position + direction * (outer + SPIKE_RADIUS))
		var limit := outer if ray.is_empty() else global_position.distance_to(ray.position) - SPIKE_RADIUS
		if limit < inner:
			continue
		var point := direction * randf_range(inner, minf(outer, limit))
		_spikes.append(Vector3(point.x, point.y, deg_to_rad(randf_range(-13.0, 13.0))))
	queue_redraw()

func _draw() -> void:
	if not _warning:
		return
	var color := Color(1.0, 0.10, 0.16, lerpf(0.18, 0.55, clampf(_elapsed / WARNING_TIME, 0.0, 1.0)))
	for spike in _spikes:
		draw_circle(Vector2(spike.x, spike.y), SPIKE_RADIUS, color, true, -1.0, true)

func _show_spikes() -> void:
	if not _spikes.is_empty():
		AudioManager.play_sfx(ERUPTION_SOUND, -9.0, 0.12)
	for spike in _spikes:
		var visual := Crimson.sprite(SPIKE_SHEET, 12, 28.0 * _speed, false, 3)
		add_child(visual)
		visual.position = Vector2(spike.x, spike.y)
		visual.offset.y = -25.0
		visual.rotation = spike.z
		visual.animation_finished.connect(visual.queue_free)

func _hit_victim() -> void:
	for spike in _spikes:
		var point := to_global(Vector2(spike.x, spike.y))
		if point.distance_squared_to(victim.global_position) > SPIKE_RADIUS ** 2:
			continue
		if not _wall_ray(point, victim.global_position).is_empty():
			continue
		var damage := roundi((source.strength + source.flat_attack) * 0.85)
		victim.take_damage(damage, null, point.direction_to(victim.global_position), Entity.DamageType.PHYSICAL, source.physical_penetration, source)
		return

func _wall_ray(from: Vector2, to: Vector2) -> Dictionary:
	var ray := PhysicsRayQueryParameters2D.create(from, to, 1, [source.get_rid(), victim.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray)
