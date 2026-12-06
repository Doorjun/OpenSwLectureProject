class_name AttackEffect
extends Area2D

signal damage_dealt

## Scene spawned on a damaged target. Use a Node2D root and free it after playback.
@export var hit_effect_scene: PackedScene = preload("res://Entity/Effects/SlashHit.tscn")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var animation_playback : AnimationNodeStateMachinePlayback =  $AnimationTree["parameters/playback"]
@onready var animation_tree : AnimationTree = $AnimationTree

var damage: int = 10
var damage_type: Entity.DamageType = Entity.DamageType.PHYSICAL
var defense_penetration: int = 0
var attack_source: Entity
var _base_scale: Vector2
var _bonus_life_steal := 0.0
var _on_hit_statuses: Array[Entity.StatusEffectData] = []
var _direct_attack := Vector2i(-1, 0)
var _echo_targets: Dictionary[Entity, bool] = {}
var _hit_targets: Dictionary[int, bool] = {}

func _ready() -> void:
	_base_scale = scale
	$AnimationTree.set_active(true)

func set_damage(value: int):
	damage = value

func play_animation(
	damage_value: int = 10,
	type: Entity.DamageType = Entity.DamageType.PHYSICAL,
	penetration_value: int = 0,
	range_multiplier: float = 1.0,
	source: Entity = null,
	bonus_life_steal: float = 0.0,
	statuses: Array[Entity.StatusEffectData] = [],
	direct_attack: Vector2i = Vector2i(-1, 0)
) -> void:
	set_damage(damage_value)
	damage_type = type
	defense_penetration = penetration_value
	attack_source = source
	_bonus_life_steal = bonus_life_steal
	_on_hit_statuses = statuses
	_direct_attack = direct_attack
	_echo_targets.clear()
	_hit_targets.clear()
	scale = _base_scale * maxf(range_multiplier, 0.1)
	animation_playback.travel("play")

func _on_area_entered(area: Area2D) -> void:
	var target := area.owner as Entity
	if target == null or target == attack_source or target.current_state == Entity.State.DEAD:
		return
	var target_id := target.get_instance_id()
	if _hit_targets.has(target_id):
		return
	# Register before damage, which may disable and restore the victim's areas.
	_hit_targets[target_id] = true
	var previous_health := target.health
	target.take_damage(
		damage, hit_effect_scene, Vector2.ZERO, damage_type,
		defense_penetration, attack_source, _bonus_life_steal, _on_hit_statuses, _direct_attack
	)
	if target.health < previous_health:
		_track_echo_hit(target)
		damage_dealt.emit()

func _track_echo_hit(target: Entity) -> void:
	if not is_instance_valid(attack_source) or not attack_source.echo_strike_enabled:
		return
	if _echo_targets.has(target):
		return
	_echo_targets[target] = true
	if _echo_targets.size() != 2:
		return

	var queries: Array[PhysicsShapeQueryParameters2D] = []
	for child in get_children():
		var hitbox := child as CollisionShape2D
		if hitbox == null or hitbox.disabled or hitbox.shape == null:
			continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = hitbox.shape
		query.transform = hitbox.global_transform
		query.collision_mask = collision_mask
		query.collide_with_bodies = false
		query.collide_with_areas = true
		queries.append(query)
	if queries.is_empty():
		return
	var echo_damage := roundi(damage * 0.5)
	var source := attack_source
	var type := damage_type
	var penetration := defense_penetration
	var delay := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	delay.tween_interval(0.25)
	delay.tween_callback(_apply_echo.bind(queries, echo_damage, type, penetration, source))

func _apply_echo(
	queries: Array[PhysicsShapeQueryParameters2D], echo_damage: int,
	type: Entity.DamageType, penetration: int, source: Entity
) -> void:
	if not is_instance_valid(source) or not source.is_inside_tree():
		return
	var targets: Dictionary[Entity, bool] = {}
	var space := get_world_2d().direct_space_state
	for query in queries:
		_show_echo_wave(query, source.get_parent())
		for result in space.intersect_shape(query, 64):
			var area := result["collider"] as Area2D
			var target := area.owner as Entity if area != null else null
			if target != null and target != source:
				targets[target] = true
	for target in targets:
		target.take_damage(echo_damage, hit_effect_scene, Vector2.ZERO, type, penetration, source)

func _show_echo_wave(query: PhysicsShapeQueryParameters2D, wave_parent: Node) -> void:
	var wave := Line2D.new()
	wave.closed = true
	wave.width = 3.0
	wave.default_color = Color("#ffc879")
	wave.z_index = 2
	var shape := query.shape as Shape2D
	var radius: Vector2 = shape.get_rect().size * query.transform.get_scale().abs() * 0.5
	for index in range(28):
		wave.add_point(Vector2.from_angle(TAU * index / 28.0) * radius)
	wave_parent.add_child(wave)
	wave.global_position = query.transform.origin
	wave.global_rotation = query.transform.get_rotation()
	wave.scale = Vector2.ONE * 0.35
	var fade := wave.create_tween().set_parallel()
	fade.tween_property(wave, "scale", Vector2.ONE, 0.24)
	fade.tween_property(wave, "modulate:a", 0.0, 0.24)
	fade.chain().tween_callback(wave.queue_free)
