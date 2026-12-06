extends Enemy

signal pattern_started(index: int)
signal projectile_fired(projectile: Bullet)
signal cross_slam(position: Vector2)
signal rift_created(rift: Node2D)

enum Phase {
	CHASE, SWING, SWING_RELEASE, FOLLOW_THROUGH, LEAP, PLUNGE, EMBEDDED, RIPOSTE,
	DASH_WINDUP, DASH, RECOVER, SPIN_WINDUP, SPIN_FIRE,
}

const Crimson = preload("res://Entity/Enemy/Boss/CrimsonEffect.gd")
const Projectile = preload("res://Entity/Enemy/Projectiles/EnemyProjectile.tscn")
const PATTERN_NAMES := ["쌍검 검기", "십자 내려찍기", "균열 삼연 돌진", "회전 검기", "핏빛 가시"]
const SLAM_SOUND := preload("res://Audio/Sources/Original/boss_slam.wav")
const PLUNGE_GROUND_SOUND := preload("res://Audio/Sources/kenney_impact-sounds/Audio/impactSoft_heavy_001.ogg")
const CHARGE_SOUND := preload("res://Audio/Sources/Original/dash.wav")
const CRIMSON_RELEASE_SOUND := preload("res://Audio/Sources/kenney_rpg-audio/Audio/knifeSlice2.ogg")
const CRIMSON_IMPACT_SOUND := preload("res://Audio/Sources/kenney_impact-sounds/Audio/impactMetal_light_002.ogg")
const SWORD_SLASH_SHEET := preload("res://asset/Effect/slash_v4_sheet-Sheet.png")
const SPIN_SHEET := preload("res://asset/Effect/greatsword_spin.png")
const SpikeWaves := preload("res://Entity/Enemy/Boss/DemonSpikeWaves.gd")
const BODY_REST_Y := -10.0
const FRONT_SWEEP := 4.25
const REAR_SWEEP := 3.8
const SWING_WINDUP := 0.64
const SWING_RELEASE_TIME := 0.09
const SWING_LUNGE_DISTANCE := 18.0
const SWING_STOP_DISTANCE := 16.0
const SWING_SHOT_SPEED := 250.0
const RIPOSTE_SHOT_SPEED := 295.0
const RIPOSTE_SHOT_SCALE := 2.5
const SHOT_LIFETIME := 2.4
const CRIMSON_HIT_SIZE := Vector2(17.0, 30.0)
const CROSS_REACH := 105.0
const CROSS_HIT_RADIUS := 16.0
const DASH_SPEED := 620.0
const DASH_HIT_RADIUS := 21.0
const SPIN_SHOTS := 8
const SPIN_STEP := 0.125
const SPIN_RADIUS := 36.0

@export var boss_display_name := "핏빛 쌍검의 악마"
@export var automatic_patterns := true

var active_pattern := -1
var _pattern_bag: Array[int] = []
var _last_pattern := -1
var _phase := Phase.CHASE
var _time_left := 0.0
var _cooldown := 0.85
var _afterimage_left := 0.0
var _strikes := 0
var _swing_side := 1.0
var _shot_direction := Vector2.RIGHT
var _spin_angle := 0.0
var _locked_point := Vector2.ZERO
var _dash_origin := Vector2.ZERO
var _dash_direction := Vector2.ZERO
var _dash_hit := false
var _movement_target: Entity
var _warnings: Array[Polygon2D] = []
var _pose: Tween
var _effects: Node2D

@onready var _front: Node2D = $AnimatedSprite2D/FrontSword
@onready var _rear: Node2D = $AnimatedSprite2D/RearSword
@onready var _boss_health: CanvasLayer = $BossHealth

func _ready() -> void:
	equipped_weapon = null
	$wood_bow.queue_free()
	$BTPlayer.active = false
	super()
	animation_tree.active = false
	body_sprite.play(&"Idle")
	_health_bar()
	_effects = Node2D.new()
	_effects.name = "CrimsonAttacks"
	_effects.top_level = true
	add_child(_effects)
	_effects.global_transform = Transform2D.IDENTITY
	_rest_pose()
	set_meta(&"is_boss", true)

func _health_bar() -> void:
	$BossHealth/HealthBar.max_value = max_health
	$BossHealth/HealthBar.value = maxi(0, health)
	$BossHealth/Name.text = boss_display_name if active_pattern < 0 else "%s · %s" % [boss_display_name, PATTERN_NAMES[active_pattern]]

func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		return
	_update_status_effects(delta)
	if current_state == State.DEAD:
		return
	_health_bar()
	_refresh_target()
	if not is_target_alive():
		for node in get_tree().get_nodes_in_group(&"player"):
			var candidate := node as Entity
			if candidate != null and candidate.current_state != State.DEAD and global_position.distance_to(candidate.global_position) <= detection_range:
				target = candidate
				break
	if not is_target_alive():
		if active_pattern >= 0:
			_finish_pattern()
		return
	_exclude_target_from_movement()

	_afterimage_left -= delta
	_time_left -= delta
	match _phase:
		Phase.CHASE:
			_chase(delta)
		Phase.DASH:
			_step_dash(delta)
		Phase.SWING_RELEASE:
			_step_swing_lunge(delta)
			if _time_left <= 0.0:
				_advance_phase()
		_:
			if _time_left <= 0.0:
				_advance_phase()

func _chase(delta: float) -> void:
	_cooldown -= delta
	aim_at(target.global_position)
	_rest_pose()
	var distance := global_position.distance_to(target.global_position)
	if automatic_patterns and _cooldown <= 0.0 and distance <= 230.0 and request_attack_turn():
		if _start_random_pattern():
			return
	if distance > 82.0:
		move_to_combat_position(target.global_position)
		var before := global_position
		move_and_collide(move_direction * move_speed * delta)
		_leave_afterimage(before)

func _start_random_pattern() -> bool:
	if _pattern_bag.is_empty():
		_pattern_bag.assign(range(PATTERN_NAMES.size()))
		_pattern_bag.shuffle()
		if _pattern_bag.back() == _last_pattern:
			var swap_index := randi_range(0, _pattern_bag.size() - 2)
			_pattern_bag[-1] = _pattern_bag[swap_index]
			_pattern_bag[swap_index] = _last_pattern
	var index: int = _pattern_bag.back()
	if not start_pattern(index):
		return false
	_pattern_bag.pop_back()
	_last_pattern = index
	return true

func start_pattern(index: int) -> bool:
	if index < 0 or index >= PATTERN_NAMES.size() or active_pattern >= 0 or not is_target_alive() or current_state == State.DEAD:
		return false
	_exclude_target_from_movement()
	active_pattern = index
	current_state = State.ATTACKING
	_strikes = 0
	match index:
		0:
			_wind_up_swing()
		1, 4:
			_locked_point = target.global_position
			if index == 4:
				_add_circle_warning(_locked_point, 26.0)
			else:
				for axis in [Vector2.RIGHT, Vector2.DOWN]:
					var segment := _cross_segment(axis)
					_add_lane_warning(segment[0], segment[1], CROSS_HIT_RADIUS)
			_animate_swords(-1.55, -1.95, 0.43, BODY_REST_Y - 44.0)
			_set_phase(Phase.LEAP, 0.54)
		2:
			_wind_up_dash()
		3:
			aim_at(target.global_position)
			_spin_angle = attack_direction.angle()
			_add_circle_warning(global_position, SPIN_RADIUS)
			_animate_swords(_spin_angle - 2.0, _spin_angle + 1.7, 0.46)
			_set_phase(Phase.SPIN_WINDUP, 0.72)
	pattern_started.emit(index)
	return true

func _exclude_target_from_movement() -> void:
	if target == _movement_target:
		return
	if is_instance_valid(_movement_target):
		remove_collision_exception_with(_movement_target)
	_movement_target = target
	add_collision_exception_with(target)

func _advance_phase() -> void:
	match _phase:
		Phase.SWING:
			_sweep_swords()
			_set_phase(Phase.SWING_RELEASE, SWING_RELEASE_TIME)
		Phase.SWING_RELEASE:
			_clear_warnings()
			_fire_crimson(SWING_SHOT_SPEED)
			_strikes += 1
			if _strikes < 2:
				_aim_crimson(SWING_SHOT_SPEED)
				_set_phase(Phase.FOLLOW_THROUGH, 0.13)
			else:
				_set_phase(Phase.RECOVER, 0.18)
		Phase.FOLLOW_THROUGH:
			_sweep_swords()
			_set_phase(Phase.SWING_RELEASE, SWING_RELEASE_TIME)
		Phase.LEAP:
			spawn_dash_afterimage()
			var landing_transform := global_transform
			landing_transform.origin = _locked_point
			if not test_move(landing_transform, Vector2.ZERO):
				global_position = _locked_point
				reset_physics_interpolation()
			_animate_swords(PI * 0.5, PI * 0.64, 0.26)
			_set_phase(Phase.PLUNGE, 0.33)
		Phase.PLUNGE:
			_clear_warnings()
			AudioManager.play_sfx(SLAM_SOUND, -3.0, 0.05)
			AudioManager.play_sfx(PLUNGE_GROUND_SOUND, -10.0, 0.08)
			if active_pattern == 4:
				_strike_spike_center()
				_start_spike_waves()
				_finish_pattern(0.0)
			else:
				_strike_cross()
				_set_phase(Phase.EMBEDDED, 0.60)
		Phase.EMBEDDED:
			aim_at(target.global_position)
			_aim_crimson(RIPOSTE_SHOT_SPEED, RIPOSTE_SHOT_SCALE)
			_set_phase(Phase.RIPOSTE, 0.48)
		Phase.RIPOSTE:
			_clear_warnings()
			_animate_swords(_shot_direction.angle() - 1.2, _shot_direction.angle() + 0.6, 0.18)
			_fire_crimson(RIPOSTE_SHOT_SPEED, RIPOSTE_SHOT_SCALE)
			_set_phase(Phase.RECOVER, 0.39)
		Phase.DASH_WINDUP:
			_clear_warnings()
			_dash_origin = global_position
			_dash_hit = false
			AudioManager.play_sfx(CHARGE_SOUND, -6.0, 0.09)
			_set_phase(Phase.DASH, 0.30)
		Phase.SPIN_WINDUP:
			_clear_warnings()
			_begin_spin()
			_fire_spin_shot()
		Phase.SPIN_FIRE:
			_fire_spin_shot()
		Phase.RECOVER:
			_finish_pattern()

func _begin_spin() -> void:
	_pose.kill()
	var duration := SPIN_SHOTS * SPIN_STEP / maxf(attack_speed, 0.01)
	_pose = create_tween().set_parallel()
	_pose.tween_property(_front, "rotation", _front.rotation + TAU, duration)
	_pose.tween_property(_rear, "rotation", _rear.rotation + TAU, duration)
	var slash := Crimson.sprite(SPIN_SHEET, 3, 15.0 * maxf(attack_speed, 0.01), true, 0, 96)
	_effects.add_child(slash)
	slash.global_position = global_position + Vector2(0, -7)
	slash.global_rotation = _spin_angle
	slash.modulate = Color(1.0, 0.44, 0.52)
	_pose.tween_property(slash, "rotation", slash.rotation + TAU, duration)
	var fade := slash.create_tween()
	fade.tween_interval(duration - 0.12 / maxf(attack_speed, 0.01))
	fade.tween_property(slash, "modulate:a", 0.0, 0.12 / maxf(attack_speed, 0.01))
	fade.tween_callback(slash.queue_free)
	if _touches_segment(target, global_position, global_position, SPIN_RADIUS):
		_deal_physical(target, 1.0, global_position.direction_to(target.global_position))

func _fire_spin_shot() -> void:
	_shot_direction = Vector2.from_angle(_spin_angle + _strikes * TAU / SPIN_SHOTS)
	_fire_crimson(SWING_SHOT_SPEED)
	_strikes += 1
	if _strikes < SPIN_SHOTS:
		_set_phase(Phase.SPIN_FIRE, SPIN_STEP)
	else:
		_set_phase(Phase.RECOVER, 0.42)

func _strike_spike_center() -> void:
	if _touches_segment(target, _locked_point, _locked_point, 26.0):
		_deal_physical(target, 1.3, _locked_point.direction_to(target.global_position))

func _start_spike_waves() -> void:
	var waves := SpikeWaves.new()
	waves.source = self
	waves.victim = target
	waves.position = _effects.to_local(_locked_point)
	_effects.add_child(waves)

func _wind_up_swing() -> void:
	aim_at(target.global_position)
	_aim_crimson(SWING_SHOT_SPEED)
	_swing_side = -1.0 if body_sprite.flip_h else 1.0
	var angle := attack_direction.angle()
	var pullback_duration := 0.46
	_animate_swords(angle - _swing_side * 2.05, angle + _swing_side * 0.70, pullback_duration)
	var draw_back := -attack_direction * 5.0
	var duration := pullback_duration / maxf(attack_speed, 0.01)
	_pose.tween_property(_front, "position", _front.position + draw_back, duration)
	_pose.tween_property(_rear, "position", _rear.position + draw_back, duration)
	_set_phase(Phase.SWING, SWING_WINDUP)

func _sweep_swords() -> void:
	_pose.kill()
	var speed := maxf(attack_speed, 0.01)
	_pose = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var reach := _shot_direction * 5.0
	var facing := -1.0 if body_sprite.flip_h else 1.0
	if _strikes == 0:
		_pose.tween_property(_front, "rotation", _front.rotation + _swing_side * FRONT_SWEEP, 0.16 / speed)
		_pose.tween_property(_front, "position", Vector2(10 * facing, 6) + reach, 0.16 / speed)
		var rear_windup := attack_direction.angle() + _swing_side * 2.0
		_pose.tween_property(_rear, "rotation", _rear.rotation + angle_difference(_rear.rotation, rear_windup), 0.19 / speed)
		_pose.tween_property(_rear, "position", Vector2(-10 * facing, 1) - reach * 1.6, 0.19 / speed)
		_show_sword_slash(_front, _swing_side, 0.9, Color(1.0, 0.40, 0.44))
	else:
		var rear_finish := _shot_direction.angle() - _swing_side * (REAR_SWEEP - 2.0)
		var sweep := fposmod((_rear.rotation - rear_finish) * _swing_side, TAU)
		_pose.tween_property(_rear, "rotation", _rear.rotation - _swing_side * sweep, 0.17 / speed)
		_pose.tween_property(_rear, "position", Vector2(-10 * facing, 1) + reach, 0.17 / speed)
		_show_sword_slash(_rear, -_swing_side, 0.9, Color(1.0, 0.29, 0.40))

func _step_swing_lunge(delta: float) -> void:
	var step_time := minf(delta, maxf(0.0, _time_left + delta))
	var speed := SWING_LUNGE_DISTANCE * maxf(attack_speed, 0.01) / SWING_RELEASE_TIME
	var distance_to_target := (target.global_position - global_position).dot(_shot_direction)
	var distance := minf(speed * step_time, maxf(0.0, distance_to_target - SWING_STOP_DISTANCE))
	if distance > 0.0:
		var before := global_position
		move_and_collide(_shot_direction * distance)
		_leave_afterimage(before)

func _show_sword_slash(sword: Node2D, side: float, size: float, tint: Color) -> void:
	var visual := Crimson.sprite(SWORD_SLASH_SHEET, 7, 34.0 * maxf(attack_speed, 0.01), false, 0, 100)
	body_sprite.add_child(visual)
	visual.global_position = sword.global_position
	visual.global_rotation = _shot_direction.angle()
	visual.flip_v = side < 0.0
	visual.scale = Vector2.ONE * size
	visual.modulate = tint
	visual.animation_finished.connect(visual.queue_free)

func _wind_up_dash() -> void:
	aim_at(target.global_position)
	_dash_direction = attack_direction if not attack_direction.is_zero_approx() else Vector2.RIGHT
	var distance := _dash_clearance(_dash_direction)
	if distance < 26.0:
		var direct := _dash_direction
		# Near a wall or pillar, angle the next charge past the obstruction.
		for degrees in [35.0, -35.0, 65.0, -65.0, 90.0, -90.0, 115.0, -115.0]:
			var heading := direct.rotated(deg_to_rad(degrees))
			var clearance := _dash_clearance(heading)
			if clearance > distance:
				_dash_direction = heading
				distance = clearance
			if distance >= 65.0:
				break
	_add_lane_warning(global_position, global_position + _dash_direction * distance, DASH_HIT_RADIUS)
	_animate_swords(_dash_direction.angle() + PI * 0.85, _dash_direction.angle() - PI * 0.85, 0.18)
	_set_phase(Phase.DASH_WINDUP, 0.53)

func _dash_clearance(direction: Vector2) -> float:
	var distance := DASH_SPEED * 0.30
	var collision := KinematicCollision2D.new()
	if test_move(global_transform, direction * distance, collision):
		return maxf(0.0, collision.get_travel().dot(direction))
	return distance

func _step_dash(delta: float) -> void:
	var before := global_position
	var duration := minf(delta, maxf(0.0, _time_left + delta))
	var hit := move_and_collide(_dash_direction * DASH_SPEED * maxf(attack_speed, 0.01) * duration)
	_leave_afterimage(before)
	if not _dash_hit and _touches_segment(target, before, global_position, DASH_HIT_RADIUS):
		_dash_hit = true
		_deal_physical(target, 1.05, _dash_direction)
	if _time_left > 0.0 and hit == null:
		return
	if _dash_origin.distance_squared_to(global_position) >= 4.0:
		var rift := Crimson.new()
		rift.start = _dash_origin
		rift.finish = global_position
		rift.source = self
		_effects.add_child(rift)
		rift_created.emit(rift)
	_strikes += 1
	if _strikes < 3:
		_wind_up_dash()
	else:
		_set_phase(Phase.RECOVER, 0.65)

func _aim_crimson(speed: float, shot_scale: float = 1.0) -> void:
	var origin := global_position + Vector2(0, -5)
	_shot_direction = origin.direction_to(target.global_position)
	if _shot_direction.is_zero_approx():
		_shot_direction = Vector2.LEFT if body_sprite.flip_h else Vector2.RIGHT
	_add_lane_warning(origin, origin + _shot_direction * speed * SHOT_LIFETIME, CRIMSON_HIT_SIZE.y * shot_scale * 0.5)

func _fire_crimson(speed: float, shot_scale: float = 1.0) -> void:
	var origin := global_position + Vector2(0, -5)
	var shot := Projectile.instantiate() as Bullet
	shot.wall_collision_mask = 0
	shot.get_node("Visual").hide()
	var shape := RectangleShape2D.new()
	shape.size = CRIMSON_HIT_SIZE * shot_scale
	shot.get_node("HitBox/CollisionShape2D").shape = shape
	shot.final_hit_effect_scene = null
	var visual := Crimson.sprite(Crimson.TRAVEL_SHEET, 12, 24.0, true)
	visual.scale = Vector2.ONE * shot_scale
	shot.add_child(visual)
	_effects.add_child(shot)
	shot.global_position = origin
	shot.deactivated.connect(_on_crimson_expired.bind(shot_scale), CONNECT_ONE_SHOT)
	shot.set_bullet(strength + flat_attack, _shot_direction, speed, SHOT_LIFETIME, 0, DamageType.PHYSICAL, physical_penetration, self)
	Crimson.burst(_effects, Crimson.SPAWN_SHEET, 6, origin, _shot_direction.angle(), Vector2.ONE * shot_scale)
	AudioManager.play_sfx(CRIMSON_RELEASE_SOUND, -10.0, 0.08)
	projectile_fired.emit(shot)

func _on_crimson_expired(shot: Bullet, shot_scale: float) -> void:
	if current_state != State.DEAD and shot.remaining_lifetime > 0.0:
		Crimson.burst.call_deferred(_effects, Crimson.IMPACT_SHEET, 9, shot.global_position, shot.global_rotation, Vector2.ONE * shot_scale)
		AudioManager.play_sfx(CRIMSON_IMPACT_SOUND, -8.0, 0.06)
	shot.queue_free()

func _strike_cross() -> void:
	var hit_player := false
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		var segment := _cross_segment(axis)
		var segment_length := segment[0].distance_to(segment[1])
		if segment_length < 1.0:
			continue
		Crimson.burst(_effects, Crimson.LINE_SHEET, 11, (segment[0] + segment[1]) * 0.5, axis.angle(), Vector2(segment_length / 60.0, 1.25))
		hit_player = hit_player or _touches_segment(target, segment[0], segment[1], CROSS_HIT_RADIUS)
	if hit_player:
		_deal_physical(target, 1.4, _locked_point.direction_to(target.global_position))
	cross_slam.emit(_locked_point)

func _cross_segment(axis: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		_locked_point - axis * _distance_to_wall(_locked_point, -axis, CROSS_REACH),
		_locked_point + axis * _distance_to_wall(_locked_point, axis, CROSS_REACH),
	])

func _distance_to_wall(from: Vector2, direction: Vector2, distance: float) -> float:
	var ray := PhysicsRayQueryParameters2D.create(from, from + direction * distance, 1, [get_rid(), target.get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	return distance if hit.is_empty() else from.distance_to(hit.position)

func _touches_segment(victim: Entity, from: Vector2, to: Vector2, radius: float) -> bool:
	if not is_instance_valid(victim):
		return false
	var closest := Geometry2D.get_closest_point_to_segment(victim.global_position, from, to)
	if victim.global_position.distance_squared_to(closest) > radius * radius:
		return false
	var ray := PhysicsRayQueryParameters2D.create(closest, victim.global_position, 1, [get_rid(), victim.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _deal_physical(victim: Entity, multiplier: float, direction: Vector2) -> void:
	victim.take_damage(roundi((strength + flat_attack) * multiplier), null, direction, DamageType.PHYSICAL, physical_penetration, self)

func _add_circle_warning(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index in range(24):
		points.append(Vector2.from_angle(TAU * index / 24.0) * radius)
	_add_warning_area(center, points)

func _add_lane_warning(from: Vector2, to: Vector2, half_width: float) -> void:
	var length := to - from
	if length.is_zero_approx():
		return
	var side := length.normalized().orthogonal() * half_width
	_add_warning_area(from, PackedVector2Array([side, length + side, length - side, -side]))

func _add_warning_area(origin: Vector2, points: PackedVector2Array) -> void:
	var warning := Polygon2D.new()
	warning.polygon = points
	warning.color = Color(1.0, 0.10, 0.16, 0.42)
	warning.z_index = 1
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	warning.material = material
	_effects.add_child(warning)
	warning.global_position = origin
	warning.modulate.a = 0.42
	warning.create_tween().tween_property(warning, "modulate:a", 1.0, 0.40 / maxf(attack_speed, 0.01))
	_warnings.append(warning)

func _clear_warnings() -> void:
	for warning in _warnings:
		warning.queue_free()
	_warnings.clear()

func _leave_afterimage(before: Vector2) -> void:
	if _afterimage_left <= 0.0 and before.distance_squared_to(global_position) > 1.0:
		spawn_dash_afterimage()
		_afterimage_left = dash_afterimage_interval

func _set_phase(phase: Phase, seconds: float) -> void:
	_phase = phase
	_time_left = seconds / maxf(attack_speed, 0.01)

func _rest_pose() -> void:
	var side := -1.0 if body_sprite.flip_h else 1.0
	_front.position = Vector2(10 * side, 6)
	_rear.position = Vector2(-10 * side, 1)
	_front.rotation = -0.4 if side > 0 else PI + 0.4
	_rear.rotation = -1.85 if side > 0 else PI + 1.85
	body_sprite.position.y = BODY_REST_Y

func _animate_swords(front: float, rear: float, seconds: float, body_y: float = BODY_REST_Y) -> void:
	if _pose != null:
		_pose.kill()
	var duration := seconds / maxf(attack_speed, 0.01)
	_pose = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pose.tween_property(_front, "rotation", _front.rotation + angle_difference(_front.rotation, front), duration)
	_pose.tween_property(_rear, "rotation", _rear.rotation + angle_difference(_rear.rotation, rear), duration)
	_pose.tween_property(body_sprite, "position:y", body_y, duration)

func _finish_pattern(cooldown: float = 0.88) -> void:
	_clear_warnings()
	if _pose != null:
		_pose.kill()
	_rest_pose()
	active_pattern = -1
	_phase = Phase.CHASE
	_cooldown = cooldown
	end_attack()

func play_hit_effect() -> void:
	if current_state == State.DEAD:
		return
	if hit_flash_tween != null:
		hit_flash_tween.kill()
	hit_flash_material.set_shader_parameter(&"flash_color", hit_flash_color)
	hit_flash_material.set_shader_parameter(&"flash_amount", 1.0)
	hit_flash_tween = create_tween()
	hit_flash_tween.tween_property(hit_flash_material, "shader_parameter/flash_amount", 0.0, hit_flash_duration)

func play_death_animation() -> void:
	if _pose != null:
		_pose.kill()
	_clear_warnings()
	for effect in _effects.get_children():
		effect.queue_free()
	_boss_health.hide()
	$Hitbox.set_deferred("monitorable", false)
	$CollisionShape2D.set_deferred("disabled", true)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.45)
	fade.tween_callback(queue_free)
