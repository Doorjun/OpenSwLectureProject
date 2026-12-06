class_name Weapon
extends Node2D

signal melee_hit
signal melee_attack_started
signal projectile_volley_started

const ENEMY_HITBOX_MASK := 1 << 4
const PLAYER_HITBOX_MASK := 1 << 5

@export var damage_type: Entity.DamageType = Entity.DamageType.PHYSICAL
## Status effects applied when an attack damages a surviving target.
@export var on_hit_statuses: Array[Entity.StatusEffectData] = []

@export var attack_effect1 : AttackEffect 
@export var attack_effect2 : AttackEffect 
@export var attack_effect3 : AttackEffect 

@export var sort_reverse : bool = false
@export var max_combo : int = 0
## Fraction of normal movement speed retained while attacking.
@export_range(0.0, 1.0, 0.05) var attack_move_multiplier: float = 0.0

@export var bullet_prefab : PackedScene

@export var bullet_spawn_point : Node2D
@export var object_pool : Node2D

@export_category("Sound")
@export var attack_sound1: AudioStream
@export var attack_sound2: AudioStream
@export var attack_sound3: AudioStream

@onready var animation_tree : AnimationTree = $AnimationTree
@onready var animation_playback : AnimationNodeStateMachinePlayback =  $AnimationTree["parameters/playback"]
@onready var hand1_pivot : Node2D = $AttackPivot/Hand1Pivot
@onready var hand2_pivot : Node2D = $AttackPivot/Hand2Pivot
@onready var hand1: AnimatedSprite2D = $"AttackPivot/Hand1Pivot/Hand 1"
@onready var hand2: AnimatedSprite2D = $"AttackPivot/Hand2Pivot/Hand 2"


var bullets: Array[Bullet] = []
var attack_direction : Vector2
var combo : int = 0

enum rebound_direction{	
	attack_direction,
	reverse_attack_direction,
	move_direction,
	reverse_move_direction,
}

var facing_direction: float = 1.0
var attack_source: Entity
var _attack_bonuses := Vector2(1.0, 0.0)
var _critical_hit := false
var target_hitbox_mask := ENEMY_HITBOX_MASK
var next_volley_penetration_bonus := 0
var _shadow_material: ShaderMaterial
var _shadow_anchor := Vector2.INF

func _ready() -> void:
	set_process(false)

func _process(_delta: float) -> void:
	if is_instance_valid(attack_source):
		var feet := attack_source.get_shadow_anchor()
		if feet != _shadow_anchor:
			_shadow_anchor = feet
			_shadow_material.set_shader_parameter(&"feet_offset", feet)

func get_bullet() -> Bullet:
	for bullet in bullets:
		if not bullet.is_active and bullet.scene_file_path == bullet_prefab.resource_path:
			return bullet

	var bullet: Bullet = bullet_prefab.instantiate()
	bullet.top_level = true
	object_pool.add_child(bullet)
	bullet.hitbox.collision_mask = target_hitbox_mask
	bullets.append(bullet)
	return bullet

func equip_weapon(source: Entity, hitbox_mask: int = ENEMY_HITBOX_MASK) -> void:
	attack_source = source
	if _shadow_material == null:
		_configure_shadow(source.HIT_FLASH_SHADER)
	_process(0.0)
	set_process(true)
	target_hitbox_mask = hitbox_mask
	for effect in [attack_effect1, attack_effect2, attack_effect3]:
		if effect != null:
			effect.collision_mask = hitbox_mask
			if not effect.damage_dealt.is_connected(melee_hit.emit):
				effect.damage_dealt.connect(melee_hit.emit)
	for bullet in bullets:
		bullet.hitbox.collision_mask = hitbox_mask
	animation_tree.set_active(true)

func _configure_shadow(shader: Shader) -> void:
	_shadow_material = ShaderMaterial.new()
	_shadow_material.shader = shader
	_shadow_material.set_shader_parameter(&"shadow_from_feet", true)
	_shadow_material.set_shader_parameter(&"feet_in_world_space", true)
	for hand_sprite in [hand1, hand2]:
		hand_sprite.material = _shadow_material
		for sprite in hand_sprite.find_children("*", "CanvasItem", true, false):
			if sprite is Sprite2D or sprite is AnimatedSprite2D:
				sprite.material = _shadow_material

func set_facing_direction(direction: float) -> void:
	if direction < 0.0:
		facing_direction = -1.0
	else:
		facing_direction = 1.0
	scale.x = absf(scale.x) * facing_direction

func set_attack_speed(attack_speed:float):
	animation_tree.set(
		"parameters/Attack/attack_speed/scale",
		attack_speed
	)
	animation_tree.set(
		"parameters/Attack1/attack_speed/scale",
		attack_speed
	)
	animation_tree.set(
		"parameters/Attack2/attack_speed/scale",
		attack_speed
	)
	if attack_effect1 != null:	
		attack_effect1.animation_tree.set(
			"parameters/play/attack_speed/scale",
			attack_speed
		)
	if attack_effect2 != null:	
		attack_effect2.animation_tree.set(
			"parameters/play/attack_speed/scale",
			attack_speed
		)
	if attack_effect3 != null:
		attack_effect3.animation_tree.set(
			"parameters/play/attack_speed/scale",
			attack_speed
		)

## Called every player physics frame, including release frames.
func handle_attack_input(pressed: bool, _delta: float) -> void:
	if pressed:
		attack_source.attack()

func get_attack_move_multiplier() -> float:
	return attack_move_multiplier

func allows_attack_aim() -> bool:
	return false

func get_attack_damage_multiplier() -> float:
	return 1.0

func get_attack_range_multiplier() -> float:
	return 1.0

func attack(attack_direction_value: Vector2) -> void:
	attack_direction = attack_direction_value
	_attack_bonuses = attack_source.prepare_attack()
	set_attack_speed(attack_source.attack_speed)
	var combo_attack: StringName

	if combo == 0:
		combo_attack = &"Attack"
	else:
		combo_attack = StringName("Attack" + str(combo))
	animation_playback.start(combo_attack)

func update_pivot(aim_position: Vector2) -> void:
	hand1_pivot.global_rotation = (
		aim_position - hand1_pivot.global_position
	).angle()
	hand2_pivot.global_rotation = (
		aim_position - hand2_pivot.global_position
	).angle()

func key_start_attack() -> void:
	if combo < max_combo:
		combo += 1
	else:
		combo = 0

func key_end_attack() -> void:
	if attack_source.current_state == Entity.State.ATTACKING:
		attack_source.end_attack()

func interrupt_attack() -> void:
	animation_playback.start("Idle", true)
	animation_tree.advance(0.0)
	combo = 0
	for effect in [attack_effect1, attack_effect2, attack_effect3]:
		if is_instance_valid(effect):
			effect.animation_playback.start("deactive", true)
			effect.animation_tree.advance(0.0)

func key_end_combo() -> void:
	combo = 0

func get_damage_taken_multiplier() -> float:
	return 1.0

## Shakes the active player camera by the given maximum offset in world pixels.
func key_play_camera_shake(strength: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var camera_owner := camera.get_parent()
	if camera_owner.has_method(&"shake_camera"):
		camera_owner.shake_camera(strength)

func key_play_rebound(direction: rebound_direction, power:float) -> void:
	if direction == rebound_direction.attack_direction:
		attack_source.knockback(attack_direction, power)
	if direction == rebound_direction.reverse_attack_direction:
		attack_source.knockback(-attack_direction, power)
	if direction == rebound_direction.move_direction:
		attack_source.knockback(attack_source.get_rebound_move_direction(), power)
	if direction == rebound_direction.reverse_move_direction:
		attack_source.knockback(-attack_source.get_rebound_move_direction(), power)

func key_play_attack_sound1() -> void:
	AudioManager.play_sfx(attack_sound1, -8.0, 0.06)
	
func key_play_attack_sound2() -> void:
	AudioManager.play_sfx(attack_sound2, -7.0, 0.06)
	
func key_play_attack_sound3() -> void:
	AudioManager.play_sfx(attack_sound3, -9.0, 0.04)

func _calculate_damage(motion_multiplier: int, type: Entity.DamageType) -> int:
	var attack_power := attack_source.magic_power if type == Entity.DamageType.MAGIC else attack_source.strength
	var scaled_damage := float(attack_power) * float(motion_multiplier) / 100.0
	var chance := attack_source.critical_chance
	_critical_hit = chance >= 100.0 or (chance > 0.0 and randf() * 100.0 < chance)
	if _critical_hit:
		scaled_damage *= maxf(attack_source.critical_damage, 100.0) / 100.0
	var damage := int(scaled_damage) + attack_source.flat_attack
	return int(damage * _attack_bonuses.x * get_attack_damage_multiplier())

func _get_defense_penetration(type: Entity.DamageType) -> int:
	if type == Entity.DamageType.MAGIC:
		return attack_source.magic_penetration
	return attack_source.physical_penetration

func key_play_attack_effect1(motion_multiplier: int = 100) -> void:
	if (attack_effect1 == null):
		print("공격이펙트1 미설정")
		return
	key_play_attack_sound1()
	_play_melee_effect(attack_effect1, motion_multiplier)

func key_play_attack_effect2(motion_multiplier: int = 100) -> void:
	if (attack_effect2 == null):
		print("공격이펙트2 미설정")
		return
	key_play_attack_sound2()
	_play_melee_effect(attack_effect2, motion_multiplier)

func key_play_attack_effect3(motion_multiplier: int = 100):
	if (attack_effect3 == null):
		print("공격이펙트3 미설정")
		return
	key_play_attack_sound3()
	_play_melee_effect(attack_effect3, motion_multiplier)

func _play_melee_effect(effect: AttackEffect, motion_multiplier: int) -> void:
	if attack_source.current_state in [Entity.State.HURT, Entity.State.DEAD]:
		return
	melee_attack_started.emit()
	var damage := _calculate_damage(motion_multiplier, damage_type)
	effect.play_animation(
		damage, damage_type,
		_get_defense_penetration(damage_type), attack_source.attack_range_multiplier * get_attack_range_multiplier(), attack_source,
		_attack_bonuses.y, on_hit_statuses, Vector2i(attack_source.attack_sequence, int(_critical_hit))
	)

func key_shoot_bullet(motion_multiplier: int = 100, bullet_speed: float = 500, bullet_live_time : float = 3.0, bullet_penetration : int = 0) -> void:
	key_shoot_spread(1, 0.0, motion_multiplier, bullet_speed, bullet_live_time, bullet_penetration)

func key_shoot_spread(
	bullet_count: int = 3,
	spread_degrees: float = 30.0,
	motion_multiplier: int = 100,
	bullet_speed: float = 500.0,
	bullet_live_time: float = 3.0,
	bullet_penetration: int = 0
) -> void:
	if bullet_count < 1 or bullet_prefab == null:
		return
	if attack_source.current_state in [Entity.State.HURT, Entity.State.DEAD]:
		return
	projectile_volley_started.emit()

	key_play_attack_sound1()
	var penetration := bullet_penetration + next_volley_penetration_bonus + maxi(attack_source.projectile_penetration, 0)
	next_volley_penetration_bonus = 0
	var first_bullet := get_bullet()
	bullet_count = maxi(bullet_count, first_bullet.minimum_volley_size)
	if is_zero_approx(spread_degrees):
		spread_degrees = first_bullet.default_spread
	var shot_type := first_bullet.resolve_damage_type(damage_type)
	var defense_penetration := _get_defense_penetration(shot_type)
	var spawn_position := bullet_spawn_point.global_position
	var angle_step := deg_to_rad(spread_degrees) / maxi(bullet_count - 1, 1)
	var center_index := (bullet_count - 1) * 0.5
	for index in range(bullet_count):
		var bullet := first_bullet if index == 0 else get_bullet()
		bullet.global_position = spawn_position
		var direction := attack_direction.rotated((index - center_index) * angle_step)
		var damage := _calculate_damage(motion_multiplier, shot_type)
		bullet.set_bullet(
			damage, direction, bullet_speed, bullet_live_time,
			penetration, shot_type, defense_penetration, attack_source,
			_attack_bonuses.y, on_hit_statuses, Vector2i(attack_source.attack_sequence, int(_critical_hit))
		)
