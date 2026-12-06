extends Node2D
## Stationary beam. Warning, render and damage share the same contact-clipped length.
var source: WeakRef
var tracking_target: WeakRef
var origin_marker: WeakRef
var turn_speed := 0.0
var _contact_direction := Vector2.ZERO
var beam_direction := Vector2.RIGHT
var max_length := 4096.0
var beam_width := 18.0
var windup := 0.9
var active_duration := 1.4
var damage := 12
var tick_interval := 0.3
var elapsed := 0.0
var beam_length := 0.0
var active := false
var _next_hit: Dictionary = {}
var _warning: NinePatchRect
var _beam: Sprite2D
var _glow: Line2D
var _start_cap: Sprite2D
var _end_cap: Sprite2D
var _damage_length := 0.0
var _contact_player: WeakRef
var _contact_position := Vector2.ZERO
var _contact_length := 0.0
const CircleTexture = preload("res://asset/Bullet_Circle.png")
const LaserTexture = preload("res://asset/Bullet_Laser.png")

func _ready() -> void:
	add_to_group("boss_lasers")
	beam_direction = Vector2.RIGHT if beam_direction.is_zero_approx() else beam_direction.normalized()
	rotation = beam_direction.angle()
	_warning = NinePatchRect.new()
	_warning.texture = preload("res://asset/Red_Box.png")
	_warning.patch_margin_left = 1
	_warning.patch_margin_right = 1
	_warning.patch_margin_top = 1
	_warning.patch_margin_bottom = 1
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning.position = Vector2(0, -beam_width * 0.5)
	add_child(_warning)
	# Crop transparent side gutters so the visible beam width matches its hit area.
	var image := LaserTexture.get_image()
	var cropped := image.get_region(image.get_used_rect())
	_beam = Sprite2D.new()
	_beam.texture = ImageTexture.create_from_image(cropped)
	_beam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_beam.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_beam.region_enabled = true
	_beam.rotation = -PI * 0.5
	_beam.scale.x = beam_width / cropped.get_width()
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_beam.material = material
	add_child(_beam)
	_glow = Line2D.new()
	_glow.width = beam_width + 10.0
	_glow.default_color = Color(1, 0.08, 0.06, 0.3)
	_glow.material = material
	add_child(_glow)
	move_child(_glow, 0)
	var circle_size := CircleTexture.get_image().get_used_rect().size
	for i in range(2):
		var cap := Sprite2D.new()
		cap.texture = CircleTexture
		cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cap.material = material
		cap.scale = Vector2.ONE * beam_width / maxf(circle_size.x, circle_size.y)
		cap.z_index = 1
		add_child(cap)
		cap.hide()
		if i == 0:
			_start_cap = cap
		else:
			_end_cap = cap
	_beam.hide()
	_glow.hide()

func _physics_process(delta: float) -> void:
	var boss := source.get_ref() as Entity if source != null else null
	if not is_instance_valid(boss) or boss.current_state != boss.State.ATTACKING:
		queue_free()
		return
	elapsed += delta
	var marker := origin_marker.get_ref() as Node2D if origin_marker != null else null
	if is_instance_valid(marker):
		global_position = marker.global_position
	var followed := tracking_target.get_ref() as Entity if tracking_target != null else null
	if is_instance_valid(followed) and followed.current_state != followed.State.DEAD and turn_speed > 0.0:
		var desired := global_position.direction_to(followed.body_sprite.global_position).angle()
		global_rotation = rotate_toward(global_rotation,desired,turn_speed*delta)
		beam_direction = Vector2.from_angle(global_rotation)
	_update_length(boss)
	_warning.size = Vector2(beam_length, beam_width)
	_beam.region_rect = Rect2(0, 0, _beam.texture.get_width(), beam_length)
	_beam.position = Vector2(beam_length * 0.5, 0)
	_glow.points = PackedVector2Array([Vector2.ZERO, Vector2(beam_length, 0)])
	_end_cap.position = Vector2(beam_length, 0)
	if elapsed < windup:
		_warning.modulate.a = 0.2 + 0.22 * (0.5 + 0.5 * sin(TAU * elapsed * (2.0 + 3.0 * elapsed / windup)))
		return
	_warning.hide()
	active = elapsed < windup + active_duration
	_beam.show()
	_glow.show()
	_start_cap.show()
	_end_cap.show()
	if active:
		_apply_damage(boss)
	else:
		modulate.a = maxf(0.0, 1.0 - (elapsed - windup - active_duration) / 0.15)
		if elapsed >= windup + active_duration + 0.15:
			queue_free()

func _update_length(boss: Entity) -> void:
	var excluded: Array[RID] = [boss.get_rid()]
	for group in ["player", "enemies"]:
		for actor in get_tree().get_nodes_in_group(group):
			if actor is CollisionObject2D and actor != boss:
				excluded.append(actor.get_rid())
	# Sweep the full beam width so glancing contacts stop it as well.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(0.02, beam_width)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = global_transform
	query.collision_mask = 1 | 32
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = excluded
	var space := get_world_2d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		beam_length = 0.0
		_damage_length = 0.1
		return
	# Refine the sweep bracket: a single long cast has coarse safe fractions.
	var near := 0.0
	var far := max_length
	for iteration in range(5):
		query.transform = global_transform * Transform2D(0, Vector2(near, 0))
		query.motion = beam_direction * (far - near)
		var fractions := space.cast_motion(query)
		var span := far - near
		far = near + span * fractions[1]
		near += span * fractions[0]
		if far - near < 0.01:
			break
	beam_length = near
	# Include the contact surface in damage checks without extending the visual.
	_damage_length = minf(max_length, far + 0.1)
	# Hit stop temporarily unregisters the victim's areas. Keep the endpoint steady.
	var contact := _contact_player.get_ref() as Entity if _contact_player != null else null
	if is_instance_valid(contact) and contact.current_state != contact.State.DEAD and not contact.can_process() and contact.global_position.is_equal_approx(_contact_position) and _contact_direction.dot(beam_direction) > 0.99999:
		beam_length = minf(beam_length, _contact_length)
		_damage_length = minf(_damage_length, beam_length + 0.1)

func _apply_damage(boss: Entity) -> void:
	if _damage_length <= 0.0:
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2(_damage_length, beam_width)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = global_transform * Transform2D(0, Vector2(_damage_length * 0.5, 0))
	query.collision_mask = 32
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var area := result.collider as Area2D
		var victim := area.owner as Entity if area != null else null
		if victim == null or victim == boss or elapsed < float(_next_hit.get(victim.get_instance_id(), 0.0)):
			continue
		_contact_player = weakref(victim)
		_contact_position = victim.global_position
		_contact_length = beam_length
		_contact_direction = beam_direction
		_next_hit[victim.get_instance_id()] = elapsed + tick_interval
		victim.take_damage(damage, null, beam_direction, Entity.DamageType.MAGIC, boss.magic_penetration, boss)
