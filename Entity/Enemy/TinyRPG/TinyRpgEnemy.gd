extends Enemy

signal melee_strike_started(animation_name: StringName)

@export var attack_animations: Array[StringName] = [&"Attack01", &"Attack02"]
@export var ranged_attack_animation: StringName = &""
@export var ranged_projectile_scene: PackedScene

var _attack_connected := false
var _strike_time_left := 0.0
var _strike_distance := 0.0
var _strike_duration := 0.0
## Full width of the melee hit area, in world pixels.
@export_range(4.0, 120.0, 1.0) var melee_attack_width: float = 28.0

var _warning: NinePatchRect
var _warning_root: Node2D
var _attack_origin := Vector2.ZERO
var _attack_facing := Vector2.RIGHT
var _melee_sweep_rect := Rect2()
var _previous_strike_position := Vector2.ZERO
var _warning_elapsed := 0.0
var _warning_duration := 0.6
var _attack_index := 0
var _attack_animation: StringName = &"Attack01"

func _physics_process(delta: float) -> void:
	super(delta)
	if current_state != State.ATTACKING:
		_strike_time_left = 0.0
		_hide_warning()
		return
	if is_instance_valid(_warning) and _warning.visible:
		_warning_elapsed += delta
		var progress := clampf(_warning_elapsed / _warning_duration, 0.0, 1.0)
		var phase := TAU * (2.0 * _warning_elapsed + 3.0 * _warning_elapsed * progress)
		_warning.modulate.a = 0.18 + 0.25 * (0.5 + 0.5 * sin(phase))
	if _strike_time_left > 0.0:
		_try_melee_hit()
		_strike_time_left = maxf(0.0, _strike_time_left - delta)

func _hide_warning() -> void:
	if is_instance_valid(_warning):
		_warning.hide()

func _show_warning(windup_override: float = -1.0) -> void:
	if not is_instance_valid(_warning):
		_warning_root = Node2D.new()
		add_child(_warning_root)
		_warning_root.top_level = true
		_warning_root.show_behind_parent = true
		_warning = NinePatchRect.new()
		_warning.texture = preload("res://asset/Red_Box.png")
		_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_warning.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_warning.patch_margin_left = 1
		_warning.patch_margin_top = 1
		_warning.patch_margin_right = 1
		_warning.patch_margin_bottom = 1
		_warning_root.add_child(_warning)
	_attack_origin = global_position
	_attack_facing = attack_direction
	# Predict the same body movement used by the lunge, including solid walls.
	var motion := KinematicCollision2D.new()
	var travel := maxf(_strike_distance, 0.0)
	if test_move(global_transform, _attack_facing * travel, motion):
		travel = maxf(0.0, motion.get_travel().dot(_attack_facing))
	var reach := attack_range + travel
	var excluded: Array[RID] = [get_rid()]
	if is_target_alive():
		excluded.append(target.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(_attack_origin, _attack_origin + _attack_facing * reach, 1, excluded)
	var wall := get_world_2d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		reach = minf(reach, _attack_origin.distance_to(wall.position))
	# Both the preview and hit checks consume this fixed, attack-local rectangle.
	_melee_sweep_rect = Rect2(0.0, -melee_attack_width * 0.5, reach, melee_attack_width)
	_warning_root.global_position = _attack_origin
	_warning_root.global_rotation = _attack_facing.angle()
	_warning.position = _melee_sweep_rect.position
	_warning.size = _melee_sweep_rect.size
	_warning.modulate.a = 0.3
	_warning_elapsed = 0.0
	# Read the authored hit key so timeline edits also update the warning.
	_warning_duration = 0.6
	var clip := animation_player.get_animation(_attack_animation)
	for track in range(clip.get_track_count()):
		if clip.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		for key in range(clip.track_get_key_count(track)):
			if clip.method_track_get_name(track, key) == &"on_animation_attack_hit":
				_warning_duration = clip.track_get_key_time(track, key)
				break
	if windup_override >= 0.0:
		_warning_duration = windup_override
	_warning_duration /= maxf(attack_speed, 0.01)
	_warning.show()

func play_hit_effect() -> void:
	_hide_warning()
	_strike_time_left = 0.0
	super()

func end_attack() -> void:
	_hide_warning()
	_strike_time_left = 0.0
	super()


func _ready() -> void:
	# These sprites include their weapons and use an animation-timed melee hit.
	equipped_weapon = null
	$wood_bow.queue_free()
	super()

func attack() -> bool:
	var next_animation: StringName = &"Attack01" if attack_animations.is_empty() else attack_animations[_attack_index % attack_animations.size()]
	if next_animation == &"Attack" or not animation_player.has_animation(next_animation):
		next_animation = &"Attack01"
	var started := attack_with_animation(next_animation)
	if started:
		_attack_index += 1
	return started

func attack_with_animation(animation_name: StringName, distance: float = -1.0, duration: float = -1.0) -> bool:
	if current_state not in [State.IDLE, State.RUNNING] or not animation_player.has_animation(animation_name):
		return false
	_attack_animation = animation_name
	if _attack_animation == ranged_attack_animation and is_target_alive():
		attack_direction = body_sprite.global_position.direction_to(target.body_sprite.global_position)
	move_direction = Vector2.ZERO
	current_state = State.ATTACKING
	_attack_connected = false
	play_attack_animation(_attack_animation)
	_strike_time_left = 0.0
	if _attack_animation != ranged_attack_animation:
		attack_direction = attack_direction.normalized()
		if attack_direction.is_zero_approx():
			attack_direction = Vector2.LEFT if body_sprite.flip_h else Vector2.RIGHT
		_strike_distance = melee_lunge_distance if distance < 0.0 else distance
		_strike_duration = melee_lunge_duration if duration < 0.0 else duration
		_show_warning()
	return true

## Re-arm a follow-up inside a single authored attack, retaining its token.
func prepare_melee_strike(animation_name: StringName, windup: float) -> void:
	if current_state != State.ATTACKING or animation_name != _attack_animation:
		return
	if not is_target_alive():
		end_attack()
		update_animation()
		return
	_attack_connected = false
	_strike_time_left = 0.0
	_lunge_time_left = 0.0
	aim_at(target.global_position)
	_show_warning(windup)

func on_animation_attack_hit(animation_name: StringName) -> void:
	if current_state != State.ATTACKING or animation_name != _attack_animation:
		return
	if _attack_animation == ranged_attack_animation:
		if not _attack_connected:
			_attack_connected = true
			_shoot_projectile()
		return
	_hide_warning()
	melee_strike_started.emit(animation_name)
	attack_direction = _attack_facing
	_previous_strike_position = global_position
	start_melee_lunge(_strike_distance, _strike_duration)
	_strike_time_left = maxf(_strike_duration, 0.12) / maxf(attack_speed, 0.01)
	_try_melee_hit()

func _try_melee_hit() -> void:
	var previous := (_previous_strike_position - _attack_origin).dot(_attack_facing)
	var current := (global_position - _attack_origin).dot(_attack_facing)
	_previous_strike_position = global_position
	if _attack_connected or not is_target_alive():
		return
	var offset := (target.global_position - _attack_origin).rotated(-_attack_facing.angle())
	var active_rect := Rect2(minf(previous, current), -melee_attack_width * 0.5, attack_range + absf(current - previous), melee_attack_width)
	active_rect = active_rect.intersection(_melee_sweep_rect)
	if not active_rect.has_point(offset):
		return
	var ray := PhysicsRayQueryParameters2D.create(global_position, target.global_position, 1, [get_rid(), target.get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return
	_attack_connected = true
	target.take_damage(strength, null, attack_direction, DamageType.PHYSICAL, physical_penetration, self)

func _shoot_projectile() -> void:
	if not is_target_alive():
		return
	var scene := next_projectile_scene(ranged_projectile_scene)
	if scene == null:
		return
	var projectile := scene.instantiate() as Bullet
	get_parent().add_child(projectile)
	projectile.global_position = body_sprite.global_position + attack_direction * 10.0
	projectile.hitbox.collision_mask = weapon_hitbox_mask
	projectile.deactivated.connect(func(_bullet): projectile.queue_free(), CONNECT_ONE_SHOT)
	projectile.set_bullet(strength, attack_direction, 220.0, 2.0, 0, DamageType.PHYSICAL, physical_penetration, self)

func die() -> void:
	if current_state == State.DEAD:
		return
	_hide_warning()
	_strike_time_left = 0.0
	super()
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO
	$BTPlayer.active = false
	$Hitbox.set_deferred("monitorable", false)
	$CollisionShape2D.set_deferred("disabled", true)
