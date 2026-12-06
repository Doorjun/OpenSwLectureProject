extends AnimatedSprite2D

var damage: int = 0
var damage_type: Entity.DamageType = Entity.DamageType.PHYSICAL
var attack_source: Entity
var target_mask: int = 16
var hit_direction := Vector2.ZERO
var defense_penetration: int = 0

func _ready() -> void:
	get_tree().create_timer(2.0 / 24.0).timeout.connect(_explode)

func _explode() -> void:
	var shape := CircleShape2D.new()
	shape.radius = 19.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position + Vector2(0, 16))
	query.collision_mask = target_mask
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var targets: Dictionary[Entity, bool] = {}
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var area := hit["collider"] as Area2D
		var target := area.owner as Entity if area != null else null
		if target != null and target != attack_source:
			targets[target] = true
	for target in targets:
		target.take_damage(damage, null, hit_direction, damage_type, defense_penetration, attack_source)
