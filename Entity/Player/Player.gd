extends Entity
class_name Player

signal gold_changed
signal experience_changed
signal levels_gained(count: int)
signal died

const STARTING_LEVEL_XP := 100
const LEVEL_XP_INCREMENT := 25
const ExperiencePickup = preload("res://Entity/Items/ExperiencePickup.gd")
const GOLD_ABSORB_EFFECT = preload("res://Entity/Items/Effects/GoldAbsorb.tscn")
const EXPERIENCE_ABSORB_EFFECT = preload("res://Entity/Items/Effects/ExperienceAbsorb.tscn")

const HIT_SHAKE_DURATION := 0.20
const HIT_SHAKE_MIN_OFFSET := 1.0
const HIT_SHAKE_MAX_OFFSET := 10.0

const DASH_SOUND = preload("res://Audio/Sources/Original/dash.wav")
const FOOTSTEP_SPACING := 32.0
const FOOTSTEPS = [
	preload("res://Audio/Sources/kenney_impact-sounds/Audio/footstep_concrete_000.ogg"),
	preload("res://Audio/Sources/kenney_impact-sounds/Audio/footstep_concrete_002.ogg"),
	preload("res://Audio/Sources/kenney_impact-sounds/Audio/footstep_concrete_004.ogg"),
]

@export var class_data: PlayerClassData
@export_range(1.0, 30.0, 0.5) var experience_pickups_per_second := 8.0

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")
const WeaponItems = preload("res://Entity/Items/WeaponItemCatalog.gd")
const WeaponPickup = preload("res://Entity/Items/WeaponPickup.gd")
var status_augments := StatusAugments.new()
var level := 1
var gold := 0
var experience := 0
var _experience_queue: Array[ExperiencePickup] = []
var _active_experience_pickup: ExperiencePickup
var _experience_pickup_cooldown := 0.0
var _nearby_pickup: WeaponPickup
var _equipped_weapon_item: WeaponItems.ItemData

var _attack_input_blocked_until_release := false

var acquired_once: Dictionary[Script, bool] = {}
var desperate_recovery_enabled := false
var pursuit_enabled := false
var fracture_enabled := false
var blood_price_enabled := false
var _pursuit_time_left := 0.0
var _fracture_target: Entity
var _fracture_stacks := 0

@onready var camera: Camera2D = $Camera2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var animation_tree: AnimationTree = $AnimationTree
@onready var animation_playback: AnimationNodeStateMachinePlayback = $AnimationTree["parameters/playback"]

var dash_hit_time_left := 0.0
var focus_time_left := 0.0
var class_skill_time_left := 0.0
var _active_class_skill: Node2D
var _class_skill_invulnerable := false
var footstep_distance := 0.0
var footstep_index := 0
var facing_back: bool = false
var hit_shake_random := RandomNumberGenerator.new()
var hit_shake_base_offset := Vector2.ZERO
var hit_shake_strength := 0.0
var hit_shake_duration := HIT_SHAKE_DURATION
var hit_shake_time_left := 0.0

func _ready() -> void:
	if class_data != null:
		_apply_class()
	super()
	animation_tree.active = true
	animation_tree.advance(0.0)
	_connect_class_weapon()
	add_to_group("player")

func _connect_class_weapon() -> void:
	if class_data != null and class_data.dash_hit_refund > 0.0 and is_instance_valid(equipped_weapon):
		equipped_weapon.melee_hit.connect(_refund_dash_stamina)

func _apply_class() -> void:
	if class_data.body_frames != null:
		body_sprite.sprite_frames = class_data.body_frames
		body_sprite.animation = &"Idle"
	max_health = class_data.max_health
	health = max_health
	max_stamina = class_data.max_stamina
	cur_stamina = max_stamina
	if class_data.starting_weapon == null:
		return
	var starting_weapon := class_data.starting_weapon.instantiate()
	if not starting_weapon is Weapon:
		starting_weapon.free()
		push_warning("The player's starting weapon must have a Weapon root.")
		return
	if is_instance_valid(equipped_weapon):
		equipped_weapon.get_parent().remove_child(equipped_weapon)
		equipped_weapon.queue_free()
	equipped_weapon = starting_weapon
	add_child(equipped_weapon)

func _refund_dash_stamina() -> void:
	if current_state == State.DEAD or dash_hit_time_left <= 0.0:
		return
	dash_hit_time_left = 0.0
	cur_stamina = minf(cur_stamina + class_data.dash_hit_refund, max_stamina)

func use_class_skill() -> bool:
	if class_data == null or current_state in [State.DEAD,State.DASHING,State.HURT] or is_instance_valid(_active_class_skill):
		return false
	var skill := class_data.class_skill
	if skill == null:
		var before := focus_time_left
		focus_shot()
		return focus_time_left > before
	if class_skill_time_left > 0.0 or skill.effect_scene == null:
		return false
	var effect := skill.effect_scene.instantiate() as Node2D
	if effect == null or not effect.has_method("configure") or not effect.has_signal("finished"):
		if effect != null: effect.free()
		return false
	var facing := attack_direction.normalized()
	if facing.is_zero_approx():
		facing = Vector2.LEFT if body_sprite.flip_h else Vector2.RIGHT
	if is_instance_valid(equipped_weapon):
		equipped_weapon.interrupt_attack()
	effect.configure(self,skill,facing)
	_active_class_skill = effect
	_class_skill_invulnerable = skill.invulnerable_during_cast
	effect.finished.connect(_finish_class_skill,CONNECT_ONE_SHOT)
	if skill.reset_cooldown_on_kill and effect.has_signal("killing_blow"):
		effect.killing_blow.connect(_reset_class_skill_on_kill)
	if class_data.dash_hit_refund > 0.0 and effect.has_signal("damage_dealt"):
		effect.damage_dealt.connect(_refund_dash_stamina.unbind(1))
	get_parent().add_child(effect)
	effect.global_position = body_sprite.global_position
	effect.global_rotation = facing.angle()
	class_skill_time_left = skill.cooldown
	move_direction = Vector2.ZERO
	current_state = State.ATTACKING
	return true

func _reset_class_skill_on_kill(_victim: Entity) -> void:
	if is_instance_valid(_active_class_skill):
		class_skill_time_left = 0.0

func _finish_class_skill() -> void:
	_class_skill_invulnerable = false
	_active_class_skill = null
	if current_state == State.ATTACKING:
		end_attack()
		update_animation()

func focus_shot() -> void:
	if current_state == State.DEAD or class_data == null or class_data.focus_penetration <= 0:
		return
	if not is_instance_valid(equipped_weapon) or equipped_weapon.bullet_prefab == null:
		return
	if focus_time_left > 0.0 or equipped_weapon.next_volley_penetration_bonus > 0:
		return
	equipped_weapon.next_volley_penetration_bonus = class_data.focus_penetration
	focus_time_left = class_data.focus_cooldown

func _process(delta: float) -> void:
	class_skill_time_left = maxf(0.0,class_skill_time_left-delta)
	regen_stamina(delta)
	_update_hit_shake(delta)
	_update_pickup_prompt()

func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	gold_changed.emit()

func spend_gold(amount: int) -> bool:
	if amount < 0 or amount > gold:
		return false
	if amount > 0:
		gold -= amount
		gold_changed.emit()
	return true

func experience_for_next_level() -> int:
	return STARTING_LEVEL_XP + (level - 1) * LEVEL_XP_INCREMENT

func add_experience(amount: int) -> void:
	if amount <= 0:
		return
	var previous_level := level
	experience += amount
	while experience >= experience_for_next_level():
		experience -= experience_for_next_level()
		level += 1
	experience_changed.emit()
	if level > previous_level:
		levels_gained.emit(level - previous_level)

func queue_experience_pickup(pickup: ExperiencePickup) -> void:
	_experience_queue.append(pickup)

func complete_experience_pickup(pickup: ExperiencePickup, amount: int) -> void:
	if pickup != _active_experience_pickup:
		return
	_active_experience_pickup = null
	_experience_pickup_cooldown = 1.0 / maxf(experience_pickups_per_second, 1.0)
	if pickup.is_gold:
		add_gold(amount)
	else:
		add_experience(amount)
	var effect := GOLD_ABSORB_EFFECT if pickup.is_gold else EXPERIENCE_ABSORB_EFFECT
	ParticleManager.play(effect, body_sprite.global_position, 0.0, get_parent())

func _advance_experience_pickups(delta: float) -> void:
	_experience_pickup_cooldown = maxf(_experience_pickup_cooldown - delta, 0.0)
	if _experience_pickup_cooldown > 0.0 or is_instance_valid(_active_experience_pickup):
		return
	while not _experience_queue.is_empty():
		var pickup: ExperiencePickup = _experience_queue.pop_front()
		if is_instance_valid(pickup) and pickup.begin_absorption(self):
			_active_experience_pickup = pickup
			return

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pickup_item") or current_state == State.DEAD:
		return
	var pickup := _find_nearest_pickup()
	if pickup != null and pickup.interact(self):
		get_viewport().set_input_as_handled()

func suppress_attack_until_release() -> void:
	_attack_input_blocked_until_release = true
	if is_instance_valid(equipped_weapon) and equipped_weapon.allows_attack_aim():
		equipped_weapon.interrupt_attack()
		end_attack()

func fast_travel_to(destination: Vector2) -> void:
	HitStop.cancel_for(self)
	if is_instance_valid(_active_class_skill):
		_active_class_skill.queue_free()
		_finish_class_skill()
	if is_instance_valid(equipped_weapon):
		equipped_weapon.interrupt_attack()
	current_state = State.IDLE
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	dash_time_left = 0.0
	footstep_distance = 0.0
	global_position = destination
	camera.reset_smoothing()
	camera.force_update_scroll()
	_update_pickup_prompt()
	update_mouse_facing(get_global_mouse_position())

func prepare_for_stage_transition() -> void:
	HitStop.cancel_for(self)
	if is_instance_valid(_active_class_skill):
		_active_class_skill.queue_free()
		_finish_class_skill()
	if is_instance_valid(equipped_weapon):
		equipped_weapon.interrupt_attack()
	if is_instance_valid(_nearby_pickup):
		_nearby_pickup.show_prompt(false)
	_nearby_pickup = null
	_experience_queue.clear()
	_active_experience_pickup = null
	_fracture_target = null
	_fracture_stacks = 0
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	dash_time_left = 0.0
	if hit_shake_time_left > 0.0:
		camera.offset = hit_shake_base_offset
		hit_shake_time_left = 0.0
	current_state = State.IDLE
	animation_playback.start(&"Locomotion")
	update_animation()

func _find_nearest_pickup() -> WeaponPickup:
	var nearest: WeaponPickup
	var nearest_distance := WeaponPickup.PICKUP_RANGE * WeaponPickup.PICKUP_RANGE
	for pickup: WeaponPickup in get_tree().get_nodes_in_group("weapon_pickups"):
		if pickup.is_queued_for_deletion():
			continue
		var distance := global_position.distance_squared_to(pickup.global_position)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest = pickup
	return nearest

func _update_pickup_prompt() -> void:
	var next := _find_nearest_pickup() if current_state != State.DEAD else null
	if next == _nearby_pickup:
		return
	if is_instance_valid(_nearby_pickup):
		_nearby_pickup.show_prompt(false)
	_nearby_pickup = next
	if _nearby_pickup != null:
		_nearby_pickup.show_prompt(true)

func _equip_pickup(pickup: WeaponPickup) -> bool:
	var item := pickup.item
	if item == null or item.weapon_scene == null:
		return false
	var previous := equipped_weapon
	var previous_item: WeaponItems.ItemData
	if is_instance_valid(previous):
		previous_item = _equipped_weapon_item
		if previous_item == null:
			previous_item = WeaponItems.get_item_for_scene(previous.scene_file_path)
		if previous_item == null:
			push_warning("The equipped weapon has no item data for dropping.")
			return false
	var instance := item.weapon_scene.instantiate()
	var next_weapon := instance as Weapon
	if next_weapon == null:
		instance.free()
		push_warning("A weapon item must have a Weapon scene root.")
		return false

	if is_instance_valid(previous):
		WeaponItems.spawn(previous_item, pickup.global_position, get_parent() as Node2D)
		previous.get_parent().remove_child(previous)
		previous.queue_free()
	equipped_weapon = next_weapon
	_equipped_weapon_item = item
	add_child(equipped_weapon)
	equipped_weapon.equip_weapon(self, weapon_hitbox_mask)
	_connect_class_weapon()
	if current_state == State.ATTACKING:
		end_attack()
	update_mouse_facing(get_global_mouse_position())
	pickup.show_prompt(false)
	pickup.queue_free()
	_update_pickup_prompt()
	return true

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
	if _class_skill_invulnerable and is_instance_valid(_active_class_skill):
		return
	var previous_health := health
	super(
		damage, hit_effect_scene, hit_direction, damage_type, defense_penetration,
		attacker, bonus_life_steal, on_hit_statuses, direct_attack, damage_number_color, interrupt_action
	)
	var health_lost := previous_health - maxi(health, 0)
	if health_lost <= 0 or not interrupt_action:
		return
	var damage_ratio := clampf(float(health_lost) / max_health, 0.0, 1.0)
	shake_camera(lerpf(HIT_SHAKE_MIN_OFFSET, HIT_SHAKE_MAX_OFFSET, damage_ratio))

func regen_stamina(delta: float) -> void:
	if desperate_recovery_enabled and health <= max_health * 0.35:
		delta *= 1.3
	super(delta)

func prepare_attack() -> Vector2:
	var bonuses := super()
	if _pursuit_time_left > 0.0:
		bonuses.y += 10.0
		_pursuit_time_left = 0.0
	if blood_price_enabled:
		# Round the cost down to whole health and leave at least one HP.
		health = maxi(health - floori(health * 0.03), 1)
		bonuses.x = 1.25
		bonuses.y += 12.5
	return bonuses

func get_hit_penetration_bonus(target: Entity) -> int:
	return _fracture_stacks * 4 if fracture_enabled and _fracture_target == target else 0

func record_damage_dealt(target: Entity) -> void:
	if not fracture_enabled or current_state == State.DEAD:
		return
	if _fracture_target != target:
		_fracture_target = target
		_fracture_stacks = 0
	_fracture_stacks = mini(_fracture_stacks + 1, 5)

func get_status_stack_bonus(effect: StatusEffectData) -> int:
	return super(effect) + status_augments.get_stack_bonus(effect)

func on_direct_status_hit(target: Entity, attack: Vector2i) -> void:
	if current_state != State.DEAD:
		status_augments.on_hit(self, target, attack)

func on_status_target_died(target: Entity, status: ActiveStatusEffect) -> void:
	if current_state != State.DEAD:
		status_augments.spread_poison(self, target, status)

func on_status_damage(effect: StatusEffectData, health_lost: int) -> void:
	if status_augments.restores_health(effect):
		_recover_from_damage(health_lost, 15.0)

func shake_camera(strength: float, duration: float = HIT_SHAKE_DURATION) -> void:
	if strength <= 0.0 or duration <= 0.0:
		return
	if hit_shake_time_left <= 0.0:
		hit_shake_base_offset = camera.offset
	var current_strength := hit_shake_strength * hit_shake_time_left / maxf(hit_shake_duration,0.001)
	if strength >= current_strength:
		hit_shake_strength = strength
		hit_shake_duration = maxf(duration,hit_shake_time_left)
		hit_shake_time_left = hit_shake_duration
	elif duration > hit_shake_time_left:
		# A longer, weaker shake may extend the decay without amplifying it.
		hit_shake_strength = current_strength
		hit_shake_duration = duration
		hit_shake_time_left = duration

func _update_hit_shake(delta: float) -> void:
	if hit_shake_time_left <= 0.0:
		return
	var strength := hit_shake_strength * hit_shake_time_left / maxf(hit_shake_duration,0.001)
	var direction := Vector2.from_angle(hit_shake_random.randf_range(0.0, TAU))
	camera.offset = hit_shake_base_offset + direction * strength
	hit_shake_time_left = maxf(hit_shake_time_left - delta, 0.0)
	if hit_shake_time_left <= 0.0:
		camera.offset = hit_shake_base_offset

func _physics_process(delta: float) -> void:
	if current_state == State.DEAD:
		return
	_advance_experience_pickups(delta)
	dash_hit_time_left = maxf(dash_hit_time_left - delta, 0.0)
	_pursuit_time_left = maxf(_pursuit_time_left - delta, 0.0)
	focus_time_left = maxf(focus_time_left - delta, 0.0)
	if current_state != State.ATTACKING or (is_instance_valid(equipped_weapon) and equipped_weapon.allows_attack_aim()):
		update_mouse_facing(get_global_mouse_position())
	update_input()
	var previous_position := global_position
	var was_dashing := current_state == State.DASHING
	super(delta)
	if was_dashing or current_state != State.RUNNING:
		footstep_distance = 0.0
		return
	var displacement := global_position - previous_position
	footstep_distance += maxf(0.0, displacement.dot(move_direction.normalized()))
	if footstep_distance >= FOOTSTEP_SPACING:
		footstep_distance = fmod(footstep_distance, FOOTSTEP_SPACING)
		AudioManager.play_sfx(FOOTSTEPS[footstep_index], -17.0, 0.07)
		footstep_index = (footstep_index + 1) % FOOTSTEPS.size()


func dash(direction: Vector2 = Vector2.ZERO) -> void:
	if _class_skill_invulnerable and is_instance_valid(_active_class_skill):
		return
	var previous_state := current_state
	super(direction)
	if previous_state != State.DASHING and current_state == State.DASHING:
		AudioManager.play_sfx(DASH_SOUND, -7.0, 0.05)
		status_augments.after_dash(attack_sequence + 1)
		if pursuit_enabled:
			_pursuit_time_left = 1.5
		if class_data != null:
			dash_hit_time_left = class_data.dash_hit_window

func update_input() -> void:
	if Input.is_action_just_pressed("class_skill"):
		use_class_skill()
	if Input.is_action_just_pressed("dash"):
		var direction := get_rebound_move_direction()
		if direction.is_zero_approx():
			direction = global_position.direction_to(get_global_mouse_position())
		dash(direction)
	if is_instance_valid(equipped_weapon) and not is_instance_valid(_active_class_skill):
		var attack_pressed := Input.is_action_pressed("attack")
		if not attack_pressed:
			_attack_input_blocked_until_release = false
		var map_overlay := get_tree().get_first_node_in_group("dungeon_maps")
		var over_map: bool = map_overlay != null and map_overlay.blocks_attack_input()
		if over_map and attack_pressed:
			suppress_attack_until_release()
		if not over_map and not _attack_input_blocked_until_release:
			equipped_weapon.handle_attack_input(attack_pressed, get_physics_process_delta_time())
	update_move_input()

func get_movement_velocity(direction: Vector2) -> Vector2:
	if is_instance_valid(_active_class_skill) and _active_class_skill.has_method("get_cast_velocity"):
		return _active_class_skill.get_cast_velocity(get_physics_process_delta_time())
	return super(direction)

func update_move_input():
	if is_instance_valid(_active_class_skill):
		move_direction = Vector2.ZERO
		return
	if current_state == State.DASHING:
		return
	if current_state == State.ATTACKING:
		move_direction = get_rebound_move_direction() * equipped_weapon.get_attack_move_multiplier()
		return

	move_direction = get_rebound_move_direction()

func get_rebound_move_direction() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

func update_mouse_facing(mouse_position: Vector2) -> void:
	aim_at(mouse_position)
	var mouse_offset := mouse_position - global_position
	if not is_zero_approx(mouse_offset.y):
		facing_back = mouse_offset.y < 0.0
	# Support Hand as either a player child or a body-sprite child.
	if is_instance_valid(equipped_weapon):
		if equipped_weapon.get_parent() == self:
			var draw_last := facing_back == equipped_weapon.sort_reverse
			move_child(equipped_weapon, get_child_count() - 1 if draw_last else 0)
		else:
			equipped_weapon.show_behind_parent = facing_back
	update_animation()

func update_animation() -> void:
	if current_state == State.DEAD:
		return
	var moving := current_state == State.RUNNING or current_state == State.DASHING
	if current_state == State.ATTACKING and is_instance_valid(equipped_weapon) and equipped_weapon.allows_attack_aim():
		moving = not move_direction.is_zero_approx()
	animation_tree.set("parameters/Locomotion/blend_position", Vector2(int(moving), int(facing_back)))

func play_death_animation() -> void:
	animation_playback.start("Death")
	animation_tree.advance(0.0)

func die() -> void:
	if current_state == State.DEAD:
		return
	super()
	died.emit()
