class_name Entity
extends CharacterBody2D

const DASH_AFTERIMAGE = preload("res://Entity/Player/Effects/DashAfterimage.gd")
const HIT_FLASH_SHADER = preload("res://Entity/Effects/HitFlash.gdshader")
const DAMAGE_MULTIPLIER_PER_DEFENSE := 0.99
const StatusEffectData = preload("res://Entity/StatusEffects/StatusEffect.gd")
const ActiveStatusEffect = preload("res://Entity/StatusEffects/ActiveStatusEffect.gd")
const STATUS_INDICATORS = preload("res://Entity/StatusEffects/UI/StatusIndicators.tscn")
const CRITICAL_HIT_EFFECT = preload("res://Entity/Effects/CriticalHitBurst.tscn")
const CRITICAL_DAMAGE_COLOR := Color("#ffe34d")

enum State {
	IDLE,
	RUNNING,
	ATTACKING,
	DEAD,
	DASHING,
	HURT
}

enum DamageType { PHYSICAL, MAGIC }

@export_category("Stats")
@export var move_speed: float = 100
@export_range(1, 10000, 1) var max_health: int = 100
@export var health: int = 100
## Attack power for physical damage.
@export var strength: int = 10
## Defense against physical damage.
@export_range(0, 100, 1, "or_greater") var defense: int = 0
@export var magic_power: int = 10
@export_range(0, 100, 1, "or_greater") var magic_defense: int = 0
## Added to weapon damage after the motion multiplier, for either damage type.
@export var flat_attack: int = 0
## Subtracted from incoming damage after physical or magic defense.
@export_range(0, 100, 1, "or_greater") var flat_defense: int = 0
## Percentage of actual damage dealt restored as health.
@export_range(0.0, 100.0, 0.1, "suffix:%") var life_steal: float = 0.0
## Additional stacks allowed when this entity inflicts a status effect.
@export_range(0, 20, 1, "or_greater") var status_stack_bonus: int = 0
@export_range(0.0, 100.0, 0.1, "suffix:%") var critical_chance: float = 0.0
## Total damage percentage on a critical hit, before flat attack is added.
@export_range(100.0, 500.0, 0.1, "or_greater", "suffix:%") var critical_damage: float = 150.0
@export_range(0, 100, 1, "or_greater") var physical_penetration: int = 0
@export_range(0, 100, 1, "or_greater") var magic_penetration: int = 0
## Number of additional targets each projectile can pass through.
@export_range(0, 10, 1, "or_greater") var projectile_penetration: int = 0
@export var attack_speed: float = 1.0
## Scale multiplier for melee hitboxes and their attack effects.
@export_range(0.1, 3.0, 0.01, "or_greater") var attack_range_multiplier: float = 1.0
@export var knockback_friction: float = 1200.0
@export var stamina_regen: float = 0.3
@export var max_stamina: float = 3
@export var cur_stamina: float = 3

@export_category("Dash")
@export_range(1.0, 1000.0, 1.0) var dash_speed: float = 400.0
@export_range(0.01, 1.0, 0.01) var dash_duration: float = 0.16

@export_category("Dash Afterimage")
@export_range(0.01, 0.2, 0.005) var dash_afterimage_interval: float = 0.035
@export_range(0.05, 1.0, 0.01) var dash_afterimage_lifetime: float = 0.2
@export var dash_dust_effect_scene: PackedScene = preload("res://Entity/Effects/DashDustEffect.tscn")
@export var dash_afterimage_color: Color = Color(0.45, 0.8, 1.0, 0.5)

@export_category("Sound")
@export var hit_sound: AudioStream
@export var death_sound: AudioStream

@export_category("Hit Effect")
@export_range(0.01, 1.0, 0.01) var hit_flash_duration: float = 0.15
@export var hit_flash_color: Color = Color.WHITE
@export_range(0.0, 0.15, 0.005) var hit_stop_duration: float = 0.045
@export_range(0.0, 300.0, 1.0) var hit_knockback_power: float = 80.0

@onready var body_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var movement_shape: CollisionShape2D = $CollisionShape2D

@export var equipped_weapon: Weapon
@export_flags_2d_physics var weapon_hitbox_mask: int = Weapon.ENEMY_HITBOX_MASK
@export var face_movement: bool = false

@export_category("Footstep Effect")
@export var footstep_effect_scene: PackedScene = preload("res://Entity/Effects/FootstepEffect.tscn")
@export_range(8.0, 96.0, 1.0) var footstep_effect_spacing: float = 32.0

var _footstep_effect_distance := 0.0
var _footstep_effect_side := 1.0
var unlimited_stamina := false
var outgoing_damage_multiplier := 1

var current_state: State = State.IDLE
var move_direction: Vector2 = Vector2.ZERO
var attack_direction: Vector2 = Vector2.ZERO
var hit_flash_material: ShaderMaterial
var hit_flash_tween: Tween
var knockback_velocity: Vector2 = Vector2.ZERO
var _life_steal_remainder := 0.0
var life_steal_shield_ratio := 0.0
var shield_health := 0
var chain_shot_enabled := false
var echo_strike_enabled := false
var _status_effects: Dictionary[Script, ActiveStatusEffect] = {}
var attack_sequence := 0
var _status_indicators: Node2D

var dash_direction: Vector2 = Vector2.ZERO
var dash_time_left: float = 0.0
var dash_afterimage_time_left: float = 0.0

func _ready() -> void:
	_status_indicators = STATUS_INDICATORS.instantiate()
	add_child(_status_indicators)
	health = clampi(health, 0, max_health)
	cur_stamina = clampf(cur_stamina, 0.0, max_stamina)
	if equipped_weapon != null:
		equipped_weapon.equip_weapon(self, weapon_hitbox_mask)
	# Each entity needs its own material so only the damaged body flashes.
	hit_flash_material = ShaderMaterial.new()
	hit_flash_material.shader = HIT_FLASH_SHADER
	hit_flash_material.set_shader_parameter(&"feet_offset", body_sprite.to_local(get_shadow_anchor()))
	hit_flash_material.set_shader_parameter(&"shadow_from_feet", true)
	body_sprite.material = hit_flash_material

func get_shadow_anchor() -> Vector2:
	return movement_shape.global_position

func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		return
	_update_status_effects(delta)
	if current_state == State.DEAD:
		return
	if current_state == State.HURT:
		update_movement(Vector2.ZERO)
		update_knockback(delta)
		return
	if current_state == State.DASHING:
		update_dash(delta)
		update_knockback(delta)
		return
	update_state()
	update_movement(move_direction)
	update_knockback(delta)
	

func take_damage(
	damage: int,
	hit_effect_scene: PackedScene = null,
	hit_direction: Vector2 = Vector2.ZERO,
	damage_type: DamageType = DamageType.PHYSICAL,
	defense_penetration: int = 0,
	attacker: Entity = null,
	bonus_life_steal: float = 0.0,
	on_hit_statuses: Array[StatusEffectData] = [],
	direct_attack: Vector2i = Vector2i(-1, 0),
	damage_number_color: Color = Color.WHITE,
	interrupt_action: bool = true
) -> void:
	if current_state == State.DEAD or damage <= 0:
		return
	var applicable_defense := magic_defense if damage_type == DamageType.MAGIC else defense
	var has_attacker := is_instance_valid(attacker) and attacker != self
	if has_attacker:
		damage *= attacker.outgoing_damage_multiplier
	var bonus_penetration := attacker.get_hit_penetration_bonus(self) if has_attacker else 0
	var effective_defense := maxi(applicable_defense - maxi(defense_penetration, 0) - bonus_penetration, 0)
	var damage_multiplier := pow(DAMAGE_MULTIPLIER_PER_DEFENSE, effective_defense)
	# Percentage defense leaves at least one damage before flat reduction.
	var reduced_damage := maxi(1, roundi(damage * damage_multiplier))
	var damage_taken := reduced_damage - maxi(flat_defense, 0)
	if is_instance_valid(equipped_weapon):
		damage_taken = roundi(damage_taken * equipped_weapon.get_damage_taken_multiplier())
	damage_taken = maxi(damage_taken, 1)
	var blocked := mini(shield_health, damage_taken)
	shield_health -= blocked
	damage_taken -= blocked
	if damage_taken <= 0:
		return
	AudioManager.play_sfx(hit_sound)
	var health_lost := mini(health, damage_taken)
	health -= damage_taken
	if interrupt_action and (direct_attack.x >= 0 or hit_effect_scene != null or not hit_direction.is_zero_approx()):
		HitStop.play(self, hit_stop_duration)
		var impact_direction := hit_direction
		if impact_direction.is_zero_approx() and has_attacker:
			impact_direction = global_position - attacker.global_position
		knockback(impact_direction, hit_knockback_power)
	if has_attacker:
		attacker._recover_life_steal(health_lost, bonus_life_steal)
		attacker.record_damage_dealt(self)
	var is_critical := direct_attack.x >= 0 and direct_attack.y != 0
	if is_critical:
		ParticleManager.play(CRITICAL_HIT_EFFECT, body_sprite.global_position, 0.0, get_parent())
	show_damage_number(damage_taken, CRITICAL_DAMAGE_COLOR if is_critical else damage_number_color)
	if hit_effect_scene != null:
		var hit_effect := hit_effect_scene.instantiate()
		if hit_effect is Node2D:
			hit_effect.position = body_sprite.position
			add_child(hit_effect)
			if hit_effect is HitEffect:
				hit_effect.face_hit_direction(hit_direction)
		else:
			hit_effect.free()
			push_warning("Hit effect scene must have a Node2D root.")
	if health <= 0:
		die()
		return
	if has_attacker and direct_attack.x >= 0:
		attacker.on_direct_status_hit(self, direct_attack)
	if current_state == State.DEAD:
		return
	for status in on_hit_statuses:
		var stacks := attacker.get_status_stack_bonus(status) if has_attacker and status != null else 0
		apply_status_effect(status, -1, stacks, attacker)
	if interrupt_action:
		play_hit_effect()

## A negative tick damage uses the effect resource's configured damage.
func apply_status_effect(
	effect: StatusEffectData, tick_damage: int = -1, bonus_stacks: int = 0, source: Entity = null
) -> void:
	if effect == null or effect.duration <= 0.0 or current_state == State.DEAD:
		return
	var kind: Script = effect.get_script()
	var damage := effect.get_tick_damage() if tick_damage < 0 else tick_damage
	var stack_limit := maxi(1, effect.max_stacks) + maxi(0, bonus_stacks)
	if _status_effects.has(kind):
		_status_effects[kind].refresh(effect, damage, stack_limit, source)
	else:
		_status_effects[kind] = ActiveStatusEffect.new(effect, damage, stack_limit, source)
		if is_node_ready():
			effect.play_particles(self)
	if is_instance_valid(_status_indicators):
		_status_indicators.show_status(kind, effect.get_display_name(), effect.get_display_color(), _status_effects[kind].stacks)

func get_status_effect(kind: Script) -> ActiveStatusEffect:
	return _status_effects.get(kind)

func remove_status_effect(kind: Script) -> void:
	_status_effects.erase(kind)
	if is_instance_valid(_status_indicators):
		_status_indicators.remove_status(kind)

func get_status_stack_bonus(_effect: StatusEffectData) -> int:
	return status_stack_bonus

func on_direct_status_hit(_target: Entity, _attack: Vector2i) -> void:
	pass

func on_status_damage(_effect: StatusEffectData, _health_lost: int) -> void:
	pass

func on_status_target_died(_target: Entity, _status: ActiveStatusEffect) -> void:
	pass

func _update_status_effects(delta: float) -> void:
	if _status_effects.is_empty():
		return
	for kind in _status_effects.keys():
		var active := _status_effects[kind]
		active.advance(self, delta)
		if current_state == State.DEAD:
			return
		if active.time_left <= 0.000001:
			remove_status_effect(kind)

## Returns the attack damage multiplier and bonus life steal percentage points.
func prepare_attack() -> Vector2:
	attack_sequence += 1
	return Vector2(1.0, 0.0)

func get_hit_penetration_bonus(_target: Entity) -> int:
	return 0

func record_damage_dealt(_target: Entity) -> void:
	pass

func _recover_life_steal(health_lost: int, bonus_life_steal: float = 0.0) -> void:
	var rate := clampf(life_steal + bonus_life_steal, 0.0, 100.0)
	_recover_from_damage(health_lost, rate)

func _recover_from_damage(health_lost: int, rate: float) -> void:
	if current_state == State.DEAD or health_lost <= 0 or rate <= 0.0:
		return
	# Keep fractional healing between hits in hundredths of one health point.
	var accumulated := _life_steal_remainder + health_lost * rate
	var healing := floori(accumulated / 100.0)
	var restored := mini(healing, maxi(max_health - health, 0))
	health += restored
	var shield_cap := floori(max_health * life_steal_shield_ratio)
	shield_health = mini(shield_health + healing - restored, shield_cap)
	_life_steal_remainder = accumulated - healing * 100.0 if health < max_health or shield_health < shield_cap else 0.0

func show_damage_number(damage: int, number_color: Color = Color.WHITE) -> void:
	var damage_label := Label.new()
	damage_label.text = str(damage)
	damage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_label.z_index = 10
	damage_label.scale = Vector2(0.5, 0.5)
	damage_label.add_theme_font_size_override("font_size", 20)
	damage_label.add_theme_color_override("font_color", number_color)
	damage_label.add_theme_color_override("font_outline_color", Color.BLACK)
	damage_label.add_theme_constant_override("outline_size", 4)
	get_parent().add_child(damage_label)
	var center_offset := damage_label.get_minimum_size() * damage_label.scale * 0.5
	damage_label.global_position = body_sprite.global_position - center_offset

	var tween := damage_label.create_tween()
	tween.tween_property(damage_label, "global_position", damage_label.global_position + Vector2(0, -24), 0.8)
	tween.parallel().tween_property(damage_label, "modulate:a", 0.0, 0.6).set_delay(0.2)
	tween.tween_callback(damage_label.queue_free)

func get_rebound_move_direction() -> Vector2:
	return move_direction

func knockback(direction: Vector2, power: float) -> void:
	if current_state == State.DEAD or power <= 0.0 or direction.is_zero_approx():
		return
	knockback_velocity += direction.normalized() * power

func update_knockback(delta: float):
	knockback_velocity = knockback_velocity.move_toward(
		Vector2.ZERO,
		knockback_friction * delta
	)
	
func update_movement(move_direction: Vector2) -> void:
	var previous_position := global_position
	if face_movement:
		_update_horizontal_facing(move_direction.x)
	velocity = get_movement_velocity(move_direction)
	move_and_slide()
	_update_footstep_effects(previous_position, move_direction)

func get_movement_velocity(direction: Vector2) -> Vector2:
	return direction * move_speed + knockback_velocity

func _update_footstep_effects(previous_position: Vector2, direction: Vector2) -> void:
	var displacement := global_position - previous_position
	if footstep_effect_scene == null or direction.is_zero_approx() or displacement.is_zero_approx():
		_footstep_effect_distance = 0.0
		return
	if displacement.dot(direction) <= 0.0:
		return
	var distance := displacement.length()
	var spacing := maxf(footstep_effect_spacing, 8.0)
	var next_step := spacing - _footstep_effect_distance
	var feet := get_shadow_anchor()
	var lateral := Vector2(-displacement.y, displacement.x).normalized() * 2.0
	while next_step <= distance:
		var effect := footstep_effect_scene.instantiate() as Node2D
		get_parent().add_child(effect)
		effect.global_position = feet - displacement + displacement * (next_step / distance) + lateral * _footstep_effect_side
		effect.global_rotation = (-displacement).angle()
		effect.z_index = z_index
		_footstep_effect_side *= -1.0
		next_step += spacing
	_footstep_effect_distance = fmod(_footstep_effect_distance + distance, spacing)

func _update_horizontal_facing(horizontal_direction: float) -> void:
	if is_zero_approx(horizontal_direction):
		return
	body_sprite.flip_h = horizontal_direction < 0.0
	if is_instance_valid(equipped_weapon):
		equipped_weapon.set_facing_direction(horizontal_direction)

func aim_at(aim_position: Vector2) -> void:
	var offset := aim_position - global_position
	_update_horizontal_facing(offset.x)
	if is_instance_valid(equipped_weapon):
		equipped_weapon.update_pivot(aim_position)
	attack_direction = offset.normalized()

func attack() -> bool:
	if current_state not in [State.IDLE, State.RUNNING] or not is_instance_valid(equipped_weapon):
		return false
	move_direction *= equipped_weapon.get_attack_move_multiplier()
	current_state = State.ATTACKING
	equipped_weapon.attack(attack_direction)
	update_animation()
	return true
	
func end_attack():
	current_state = State.IDLE

func play_hit_effect() -> void:
	if hit_flash_tween != null and hit_flash_tween.is_valid():
		hit_flash_tween.kill()
	hit_flash_material.set_shader_parameter("flash_color", hit_flash_color)
	hit_flash_material.set_shader_parameter("flash_amount", 1.0)
	hit_flash_tween = create_tween()
	hit_flash_tween.tween_property(hit_flash_material, "shader_parameter/flash_amount", 0.0, hit_flash_duration)


func die() -> void:
	current_state = State.DEAD
	for status: ActiveStatusEffect in _status_effects.values():
		var source := status.get_source()
		if is_instance_valid(source):
			source.on_status_target_died(self, status)
	_status_effects.clear()
	if is_instance_valid(_status_indicators):
		_status_indicators.clear_statuses()
	AudioManager.play_sfx(death_sound)
	if equipped_weapon != null:
		equipped_weapon.queue_free()
	play_death_animation()

func play_death_animation() -> void:
	queue_free()

func update_state() -> void:
	if move_direction != Vector2.ZERO and current_state == State.IDLE:
		current_state = State.RUNNING
		update_animation()
	elif move_direction == Vector2.ZERO and current_state == State.RUNNING:
		current_state = State.IDLE
		update_animation()
	
func update_animation() -> void:
	# Concrete entity types own their animation graphs.
	pass
			

func dash(direction: Vector2 = Vector2.ZERO) -> void:
	if current_state not in [State.IDLE, State.RUNNING, State.ATTACKING] or (not unlimited_stamina and cur_stamina < 1):
		return
	cur_stamina = max_stamina if unlimited_stamina else cur_stamina - 1
	_footstep_effect_distance = 0.0

	dash_direction = direction
	if dash_direction == Vector2.ZERO:
		dash_direction = get_rebound_move_direction()
	if dash_direction == Vector2.ZERO:
		dash_direction = Vector2.LEFT if body_sprite.flip_h else Vector2.RIGHT
	dash_direction = dash_direction.normalized()
	move_direction = dash_direction
	dash_time_left = dash_duration
	current_state = State.DASHING
	update_animation()
	spawn_dash_dust()
	dash_afterimage_time_left = dash_afterimage_interval
	spawn_dash_afterimage()

func update_dash(delta: float) -> void:
	var previous_position := global_position
	# Clamp the final step so dash distance does not depend on physics frame rate.
	velocity = dash_direction * dash_speed * minf(delta, dash_time_left) / delta
	move_and_slide()

	dash_afterimage_time_left -= minf(delta, dash_time_left)
	if dash_afterimage_time_left <= 0.0 and not global_position.is_equal_approx(previous_position):
		spawn_dash_afterimage()
		dash_afterimage_time_left = maxf(dash_afterimage_time_left + dash_afterimage_interval, 0.0)
	dash_time_left = maxf(dash_time_left - delta, 0.0)
	if dash_time_left <= 0.0 or get_slide_collision_count() > 0:
		dash_time_left = 0.0
		velocity = Vector2.ZERO
		move_direction = Vector2.ZERO
		current_state = State.IDLE
		update_animation()

func spawn_dash_dust() -> void:
	if dash_dust_effect_scene == null:
		return
	var effect := dash_dust_effect_scene.instantiate() as Node2D
	get_parent().add_child(effect)
	get_parent().move_child(effect, get_index())
	effect.global_position = get_shadow_anchor()
	effect.z_index = z_index

func spawn_dash_afterimage() -> void:
	var afterimage := DASH_AFTERIMAGE.new()
	get_parent().add_child(afterimage)
	get_parent().move_child(afterimage, get_index())
	afterimage.global_transform = global_transform
	afterimage.z_index = z_index
	afterimage.setup(body_sprite, dash_afterimage_lifetime, dash_afterimage_color)

func regen_stamina(delta: float) -> void:
	if current_state != State.DEAD:
		cur_stamina = max_stamina if unlimited_stamina else clampf(cur_stamina + stamina_regen * delta, 0.0, max_stamina)
