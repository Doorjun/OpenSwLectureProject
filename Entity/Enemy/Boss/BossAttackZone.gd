extends Node2D
## The red nine-patch uses exactly the same rectangle as the damage query.
signal striking(zone: Node2D)
signal activated(zone: Node2D)
signal tracking_locked(zone: Node2D)
var source: WeakRef
var size := Vector2(64, 48)
var windup := 0.8
var damage := 18
var elapsed := 0.0
var tracking_target: WeakRef
var tracking_lock_time := 0.18
var tracking_offset := Vector2.ZERO
var strike_lead_time := 0.12
var _tracking_locked := false
var sweep_duration := 0.0
var _hit: Dictionary = {}
var _previous_sweep := 0.0
var _warned := false
var _activated := false
var _warning: NinePatchRect
const Impact = preload("res://Entity/Effects/EnemySpawnEffect.tscn")

func _ready() -> void:
	add_to_group("boss_attack_zones")
	_warning = NinePatchRect.new()
	_warning.texture = preload("res://asset/Red_Box.png")
	_warning.patch_margin_left = 1
	_warning.patch_margin_right = 1
	_warning.patch_margin_top = 1
	_warning.patch_margin_bottom = 1
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_warning.position = -size * 0.5
	_warning.size = size
	add_child(_warning)

func _physics_process(delta: float) -> void:
	var boss := source.get_ref() as Entity if source != null else null
	if not is_instance_valid(boss) or boss.current_state == boss.State.DEAD:
		queue_free()
		return
	elapsed += delta
	var followed := tracking_target.get_ref() as Node2D if tracking_target != null else null
	if is_instance_valid(followed) and not _tracking_locked:
		global_position = followed.global_position + tracking_offset
		if elapsed >= windup-tracking_lock_time:
			_tracking_locked = true
			tracking_locked.emit(self)
	var progress := clampf(elapsed / maxf(windup, 0.01), 0.0, 1.0)
	_warning.modulate.a = 0.22 + 0.22 * (0.5 + 0.5 * sin(TAU * elapsed * (2.0 + 3.0 * progress)))
	if not _warned and elapsed >= windup - (0.0 if sweep_duration > 0.0 else strike_lead_time):
		_warned = true
		striking.emit(self)
	if not _activated and elapsed >= windup:
		_activated = true
		_warning.hide()
		activated.emit(self)
		if sweep_duration <= 0.0:
			_apply_damage(boss)
		var effect := Impact.instantiate() as Node2D
		add_child(effect)
		effect.scale = size / Vector2(22, 22)
	if sweep_duration > 0.0 and elapsed >= windup and elapsed < windup+sweep_duration+get_physics_process_delta_time():
		_apply_damage(boss)
	if elapsed >= windup + sweep_duration + 0.55:
		queue_free()

func _apply_damage(boss: Entity) -> void:
	var shape := RectangleShape2D.new()
	var hit_transform := global_transform
	shape.size = size
	if sweep_duration > 0.0:
		var front := size.x * clampf((elapsed-windup)/sweep_duration,0.0,1.0)
		var back := maxf(0.0,minf(_previous_sweep,front-size.y))
		_previous_sweep = front
		var width := maxf(0.01,front-back)
		shape.size = Vector2(width,size.y)
		hit_transform *= Transform2D(0,Vector2(-size.x*0.5+back+width*0.5,0))
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = hit_transform
	query.collision_mask = 32
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var area := result.collider as Area2D
		var victim := area.owner as Entity if area != null else null
		if victim == null or victim == boss or _hit.has(victim.get_instance_id()):
			continue
		_hit[victim.get_instance_id()] = true
		var ray := PhysicsRayQueryParameters2D.create(global_position, victim.global_position, 1, [boss.get_rid(), victim.get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		victim.take_damage(damage, null, global_position.direction_to(victim.global_position), Entity.DamageType.PHYSICAL, 0, boss)
