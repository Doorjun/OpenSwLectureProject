class_name Bullet
extends Node2D

enum Flight { STRAIGHT, RETURNING }
enum DamageAffinity { WEAPON, PHYSICAL, MAGIC }

@export var damage: int = 10
@export var direction: Vector2 = Vector2.RIGHT
@export var speed: float = 300.0
@export var lifetime: float = 3.0
@export var penetration: int = 0

@export_group("Projectile")
@export var damage_affinity: DamageAffinity = DamageAffinity.WEAPON
@export var speed_multiplier := 1.0
@export var lifetime_multiplier := 1.0
@export var extra_penetration := 0
@export var minimum_volley_size := 1
@export var default_spread := 0.0
@export var contact_statuses: Array[Entity.StatusEffectData] = []
@export var sprite_spin := 0.0
@export var flight: Flight = Flight.STRAIGHT
@export var splash_radius := 0.0
@export var splash_effect: PackedScene
## Environment bodies that stop the projectile. Set to zero to pass through walls.
@export_flags_2d_physics var wall_collision_mask: int = 1

@export_group("Hit Effects")
## Played when the bullet hits a target and continues through it.
@export var penetration_hit_effect_scene: PackedScene = preload("res://Entity/Effects/PierceHit.tscn")
## Played when a hit uses up the bullet. Expiration does not trigger this effect.
@export var final_hit_effect_scene: PackedScene = preload("res://Entity/Effects/ArrowHit.tscn")

@onready var hitbox: Area2D = $HitBox
@onready var projectile_sprite := get_node_or_null("Sprite2D") as Sprite2D

signal deactivated(bullet: Bullet)

var remaining_lifetime: float
var is_active: bool = false
var damage_type: Entity.DamageType = Entity.DamageType.PHYSICAL
var defense_penetration: int = 0
var attack_source: Entity
var _bonus_life_steal := 0.0
var _on_hit_statuses: Array[Entity.StatusEffectData] = []
var _direct_attack := Vector2i(-1, 0)
var _chain_hits := 0
var _chain_enabled := false
var _returning := false
var _leg_targets: Dictionary[int, bool] = {}


func _ready() -> void:
	hide()
	set_physics_process(false)
	hitbox.set_deferred("monitoring", false)
	hitbox.set_deferred("monitorable", false)


func resolve_damage_type(weapon_type: Entity.DamageType) -> Entity.DamageType:
	match damage_affinity:
		DamageAffinity.PHYSICAL:
			return Entity.DamageType.PHYSICAL
		DamageAffinity.MAGIC:
			return Entity.DamageType.MAGIC
	return weapon_type


func set_bullet(
	damage_value: int = 10,
	direction_value: Vector2 = Vector2.RIGHT,
	speed_value: float = 300.0,
	lifetime_value: float = 3.0,
	penetration_value: int = 0,
	type: Entity.DamageType = Entity.DamageType.PHYSICAL,
	defense_penetration_value: int = 0,
	source: Entity = null,
	bonus_life_steal: float = 0.0,
	statuses: Array[Entity.StatusEffectData] = [],
	direct_attack: Vector2i = Vector2i(-1, 0)
) -> void:
	damage = damage_value
	direction = direction_value.normalized()
	speed = speed_value * speed_multiplier
	lifetime = lifetime_value * lifetime_multiplier
	penetration = penetration_value + extra_penetration
	damage_type = resolve_damage_type(type)
	defense_penetration = defense_penetration_value
	attack_source = source
	_bonus_life_steal = bonus_life_steal
	_on_hit_statuses = statuses.duplicate()
	for effect in contact_statuses:
		if effect != null and not _on_hit_statuses.has(effect):
			_on_hit_statuses.append(effect)
	_direct_attack = direct_attack
	_chain_hits = 0
	_chain_enabled = is_instance_valid(source) and source.chain_shot_enabled
	_returning = false
	_leg_targets.clear()
	if projectile_sprite != null:
		projectile_sprite.rotation = 0.0
	
	global_rotation = direction.angle()
	
	activate()


func activate() -> void:
	if is_active:
		return

	is_active = true
	remaining_lifetime = lifetime

	show()
	set_physics_process(true)

	hitbox.set_deferred("monitoring", true)
	hitbox.set_deferred("monitorable", true)

func deactivate() -> void:
	if not is_active:
		return

	is_active = false

	hide()
	set_physics_process(false)

	hitbox.set_deferred("monitoring", false)
	hitbox.set_deferred("monitorable", false)

	deactivated.emit(self)


func _physics_process(delta: float) -> void:
	remaining_lifetime -= delta
	if remaining_lifetime <= 0.0:
		deactivate()
		return
	if flight == Flight.RETURNING and remaining_lifetime <= lifetime * 0.6:
		if not is_instance_valid(attack_source) or attack_source.current_state == Entity.State.DEAD:
			deactivate()
			return
		if not _returning:
			_returning = true
			_leg_targets.clear()
			for area in hitbox.get_overlapping_areas():
				_on_hit_box_area_entered(area)
			if not is_active:
				return
		var destination := attack_source.body_sprite.global_position
		direction = global_position.direction_to(destination)
		global_rotation = direction.angle()
		if global_position.distance_squared_to(destination) <= (speed * delta + 4.0) ** 2:
			deactivate()
			return
	var motion := direction * speed * delta
	if _hit_wall(motion):
		return
	global_position += motion
	if projectile_sprite != null and sprite_spin != 0.0:
		projectile_sprite.rotation += sprite_spin * delta

func _hit_wall(motion: Vector2) -> bool:
	if wall_collision_mask == 0 or motion.is_zero_approx():
		return false
	var query := PhysicsRayQueryParameters2D.create(
		global_position, global_position + motion, wall_collision_mask
	)
	query.hit_from_inside = true
	# Entity bodies share the environment layer. Their damage is handled by HitBox.
	var space := get_world_2d().direct_space_state
	var hit := space.intersect_ray(query)
	while not hit.is_empty() and hit["collider"] is Entity:
		var excluded := query.exclude
		excluded.append(hit["rid"])
		query.exclude = excluded
		hit = space.intersect_ray(query)
	if hit.is_empty():
		return false

	global_position = hit["position"]
	if final_hit_effect_scene != null:
		var effect := final_hit_effect_scene.instantiate() as Node2D
		if effect != null:
			get_parent().add_child(effect)
			effect.global_position = global_position
			if effect.has_method(&"face_hit_direction"):
				effect.face_hit_direction(direction)
	if splash_radius > 0.0:
		_apply_splash.call_deferred(
			global_position, 0, damage, damage_type,
			defense_penetration, attack_source, hitbox.collision_mask
		)
	deactivate()
	return true

func _on_hit_box_area_entered(area: Area2D) -> void:
	if not is_active:
		return

	var target := area.owner as Entity
	if target == null or target == attack_source or target.current_state == Entity.State.DEAD:
		return

	var target_id := target.get_instance_id()
	if _leg_targets.has(target_id):
		return
	_leg_targets[target_id] = true
	var hit_damage := floori(damage * (100 + _chain_hits * 20) / 100.0)
	if flight == Flight.RETURNING:
		_apply_hit(target, hit_damage, penetration_hit_effect_scene)
		return
	if splash_radius > 0.0:
		# Splash is an impact effect; remaining penetration still controls flight.
		_apply_splash.call_deferred(
			global_position, target.get_instance_id(), hit_damage, damage_type,
			defense_penetration, attack_source, hitbox.collision_mask
		)
	if penetration > 0:
		_apply_hit(target, hit_damage, penetration_hit_effect_scene)
		penetration -= 1
		if _chain_enabled:
			_chain_hits = mini(_chain_hits + 1, 3)
	else:
		_apply_hit(target, hit_damage, final_hit_effect_scene)
		deactivate()

func _apply_hit(target: Entity, hit_damage: int, effect: PackedScene) -> void:
	var source := attack_source if is_instance_valid(attack_source) else null
	target.take_damage(
		hit_damage, effect, direction, damage_type, defense_penetration,
		source, _bonus_life_steal, _on_hit_statuses, _direct_attack
	)

func _apply_splash(
	origin: Vector2, primary_id: int, hit_damage: int, type: Entity.DamageType,
	armor_pierce: int, source: Entity, mask: int
) -> void:
	if not is_inside_tree():
		return
	ParticleManager.play(splash_effect, origin)
	var circle := CircleShape2D.new()
	circle.radius = splash_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, origin)
	query.collision_mask = mask
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var hit_targets := {primary_id: true}
	for result in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var area := result["collider"] as Area2D
		var target := area.owner as Entity if area != null else null
		if target == null or target == source or hit_targets.has(target.get_instance_id()):
			continue
		hit_targets[target.get_instance_id()] = true
		target.take_damage(hit_damage, null, Vector2.ZERO, type, armor_pierce, source)
