extends Node2D

signal finished
signal damage_dealt(target: Entity)
signal projectile_blocked(projectile: Bullet)

const HitEffect = preload("res://Entity/Effects/SlashHit.tscn")
var caster: Entity
var damage := 0
var direction := Vector2.RIGHT
var reach := 140.0
var arc_degrees := 130.0
var _life_steal_bonus := 0.0
var _sequence := Vector2i(-1,0)
var _active := false
var _finished := false
var _hit: Dictionary = {}
var _polygon := PackedVector2Array()
var _shape := ConvexPolygonShape2D.new()

func configure(source: Entity, data: Resource, facing: Vector2) -> void:
	caster = source
	direction = Vector2.RIGHT if facing.is_zero_approx() else facing.normalized()
	reach = float(data.get("reach"))
	arc_degrees = float(data.get("arc_degrees"))
	var bonuses := source.prepare_attack()
	damage = maxi(1,roundi(source.strength*float(data.get("damage_multiplier"))*bonuses.x))
	_life_steal_bonus = bonuses.y
	_sequence = Vector2i(source.attack_sequence,0)

func _ready() -> void:
	_polygon.append(Vector2.ZERO)
	for i in range(25):
		_polygon.append(Vector2.from_angle(deg_to_rad(-arc_degrees*0.5+arc_degrees*i/24.0))*reach)
	_shape.points = _polygon

func set_active(value: bool) -> void:
	_active = value
	if value and is_instance_valid(caster) and is_instance_valid(caster.equipped_weapon):
		AudioManager.play_sfx(caster.equipped_weapon.attack_sound1,-7.0)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(caster) or caster.is_queued_for_deletion() or caster.current_state in [caster.State.DEAD,caster.State.DASHING]:
		finish()
		return
	if not _active:
		return
	var excluded: Array[RID] = [caster.get_rid()]
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is CollisionObject2D:
			excluded.append(node.get_rid())
	_block_projectiles(excluded)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = global_transform
	query.collision_mask = 16
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for result in get_world_2d().direct_space_state.intersect_shape(query,128):
		var area := result.collider as Area2D
		var victim := area.owner as Entity if area != null else null
		if victim == null or victim == caster or victim.current_state == caster.State.DEAD or _hit.has(victim.get_instance_id()):
			continue
		var collision := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
		var contact := collision.global_position if collision != null else area.global_position
		if _wall_between(contact,excluded):
			continue
		_hit[victim.get_instance_id()] = true
		var before := victim.health
		victim.take_damage(damage,HitEffect,direction,Entity.DamageType.PHYSICAL,caster.physical_penetration,caster,_life_steal_bonus,[],_sequence)
		if victim.health < before:
			damage_dealt.emit(victim)
			if caster.has_method("shake_camera"):
				caster.call("shake_camera",3.5,0.18)

func _block_projectiles(excluded: Array[RID]) -> void:
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		var projectile := node as Bullet
		if projectile == null or not projectile.is_active or projectile.attack_source == caster:
			continue
		if projectile.hitbox.collision_mask & 32 == 0:
			continue
		if not Geometry2D.is_point_in_polygon(to_local(projectile.global_position),_polygon) or _wall_between(projectile.global_position,excluded):
			continue
		projectile_blocked.emit(projectile)
		# Deactivation preserves weapon pools; standalone enemy bullets free themselves.
		projectile.deactivate()

func _wall_between(point: Vector2, excluded: Array[RID]) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position,point,1,excluded)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func finish() -> void:
	if _finished:
		return
	_finished = true
	_active = false
	finished.emit()
	queue_free()
