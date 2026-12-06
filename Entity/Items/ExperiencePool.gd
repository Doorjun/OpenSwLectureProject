extends Node2D

const Pickup = preload("res://Entity/Items/ExperiencePickup.gd")
const PICKUP_SCENE = preload("res://Entity/Items/ExperiencePickup.tscn")
const GOLD_PICKUP_SCENE = preload("res://Entity/Items/GoldPickup.tscn")

var pickup_scene: PackedScene = PICKUP_SCENE

const XP_PER_PARTICLE := 4.0
const MAX_XP_PARTICLES := 12
const MAX_IDLE := 96

var _idle: Array[Pickup] = []

static func find_or_create(parent: Node2D, gold: bool = false) -> Node2D:
	var pool_name := "GoldPool" if gold else "ExperiencePool"
	var ancestor: Node = parent
	while ancestor != null:
		var pool := ancestor.get_node_or_null(pool_name)
		if pool != null:
			return pool
		ancestor = ancestor.get_parent()
	return attach_to(parent, gold)

static func attach_to(parent: Node2D, gold: bool = false) -> Node2D:
	var pool := new()
	pool.name = "GoldPool" if gold else "ExperiencePool"
	pool.pickup_scene = GOLD_PICKUP_SCENE if gold else PICKUP_SCENE
	parent.add_child(pool)
	return pool

func scatter(amount: int, world_position: Vector2) -> void:
	if amount <= 0:
		return
	var count := mini(MAX_XP_PARTICLES, ceili(amount / XP_PER_PARTICLE))
	var amount_per_particle := floori(amount / float(count))
	var remainder := amount % count
	var initial_angle := randf() * TAU
	for index in range(count):
		var particle := _acquire()
		var angle := initial_angle + TAU * index / float(count) + randf_range(-0.16, 0.16)
		var velocity := Vector2.from_angle(angle) * randf_range(95.0, 230.0)
		particle.activate(amount_per_particle + int(index < remainder), world_position, velocity)

func _acquire() -> Pickup:
	if not _idle.is_empty():
		return _idle.pop_back()
	var particle := pickup_scene.instantiate() as Pickup
	add_child(particle)
	particle.collected.connect(_recycle.bind(particle))
	return particle

func _recycle(particle: Pickup) -> void:
	particle.deactivate()
	if _idle.size() < MAX_IDLE:
		_idle.append(particle)
	else:
		particle.queue_free()
