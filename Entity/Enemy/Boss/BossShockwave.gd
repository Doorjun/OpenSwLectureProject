extends Node2D
## Five separate instances form disjoint, growing annuli, never a filled outer disk.
var source: WeakRef
var inner_radius := 0.0
var outer_radius := 56.0
var windup := 0.22
var damage := 22
var elapsed := 0.0
var _activated := false

func _ready() -> void:
	add_to_group("boss_shockwaves")
	add_to_group("boss_attack_zones")

func _physics_process(delta: float) -> void:
	var boss := source.get_ref() as Entity if source != null else null
	if not is_instance_valid(boss) or boss.current_state != boss.State.ATTACKING:
		queue_free()
		return
	elapsed += delta
	if not _activated and elapsed >= windup:
		_activated = true
		_apply_damage(boss)
	queue_redraw()
	if elapsed >= windup+0.28:
		queue_free()

func contains_point(point: Vector2) -> bool:
	var distance := global_position.distance_to(point)
	return distance <= outer_radius and (inner_radius <= 0.0 or distance > inner_radius)

func _apply_damage(boss: Entity) -> void:
	# Feet positions define the ground warning and keep the previous disk safe.
	for node in get_tree().get_nodes_in_group("player"):
		var victim := node as Entity
		if victim == null or victim.current_state == victim.State.DEAD or not contains_point(victim.get_shadow_anchor()):
			continue
		var ray := PhysicsRayQueryParameters2D.create(global_position,victim.global_position,1,[boss.get_rid(),victim.get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		victim.take_damage(damage,null,global_position.direction_to(victim.global_position),Entity.DamageType.PHYSICAL,0,boss)

func _draw() -> void:
	var color := Color(1,0.12,0.08,0.18+0.12*absf(sin(elapsed*25.0)))
	if _activated:
		color = Color(1,0.55,0.2,maxf(0.0,0.7*(1.0-(elapsed-windup)/0.28)))
	for i in range(96):
		var first := Vector2.from_angle(TAU*i/96.0)
		var second := Vector2.from_angle(TAU*(i+1)/96.0)
		if inner_radius <= 0.0:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO,first*outer_radius,second*outer_radius]),color)
		else:
			draw_colored_polygon(PackedVector2Array([first*inner_radius,first*outer_radius,second*outer_radius,second*inner_radius]),color)
	draw_arc(Vector2.ZERO,outer_radius,0,TAU,128,Color(1,0.3,0.2,0.8),1.0)
	if inner_radius > 0.0:
		draw_arc(Vector2.ZERO,inner_radius,0,TAU,128,Color(1,0.3,0.2,0.7),1.0)
