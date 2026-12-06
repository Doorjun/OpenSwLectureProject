@tool
extends "res://Dungeon/Modules/DungeonModule.gd"

signal enemy_spawned(enemy: Node2D)

@export var room_type: StringName = &"normal"
## Chance to spawn one weapon chest after clearing an enemy encounter.
@export_range(0.0, 1.0, 0.01) var clear_chest_chance := 0.3
const SpawnLayer = preload("res://Dungeon/Spawning/MonsterSpawnLayer.gd")

# Read old saved rooms while new rooms use scene-collection spawn layers.
@export_storage var enemy_scene: PackedScene
var grid_cell: Vector2i
var _enemies_spawned := false
var encounters_enabled := true
var enemy_stat_multiplier := 1.0
var encounter_active := false
var encounter_cleared := false
var _enemies: Array[Node2D] = []
var _gate_states: Dictionary = {}
const SpawnEffect = preload("res://Entity/Effects/EnemySpawnEffect.tscn")
const SPAWN_DURATION := 0.45

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	enemy_spawned.connect(_on_enemy_spawned)
	# Trigger only after the player's entire movement shape is inside the room.
	var interior := Rect2(Vector2(bounds.position * 16), Vector2(bounds.size * 16)).grow(-32.0)
	if not interior.has_area():
		return
	var shape := RectangleShape2D.new()
	shape.size = interior.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = interior.get_center()
	var trigger := Area2D.new()
	trigger.name = "EncounterTrigger"
	trigger.collision_layer = 0
	trigger.collision_mask = 1
	trigger.add_child(collision)
	trigger.body_entered.connect(_on_body_entered)
	add_child(trigger)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_start_encounter.call_deferred(body)

func _start_encounter(player: Node2D) -> void:
	if not encounters_enabled or encounter_active or encounter_cleared or not is_instance_valid(player) or player.health <= 0:
		return
	spawn_enemies()
	if _enemies.is_empty():
		encounter_cleared = true
		return
	encounter_active = true
	for point in $Connections.get_children():
		if not point is PointScript:
			continue
		var gate := gate_for(point.name)
		_gate_states[point.name] = not gate.enabled
		set_gate_open(point.name, false)
		gate.update_internals()

func _on_enemy_spawned(enemy: Node2D) -> void:
	if not enemy.has_signal("died"):
		return
	_enemies.append(enemy)
	enemy.died.connect(_on_enemy_died)
	enemy.tree_exiting.connect(_on_enemy_died.bind(enemy), CONNECT_ONE_SHOT)

func _on_enemy_died(enemy: Node2D) -> void:
	_enemies.erase(enemy)
	if encounter_active and _enemies.is_empty():
		_finish_encounter.call_deferred()

func _finish_encounter() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not encounter_active or not _enemies.is_empty():
		return
	encounter_active = false
	encounter_cleared = true
	for port_id in _gate_states:
		set_gate_open(port_id, _gate_states[port_id])
		gate_for(port_id).update_internals()
	if randf() < clear_chest_chance:
		_spawn_clear_chest()

func _spawn_clear_chest() -> void:
	var space := get_world_2d().direct_space_state
	# Prefer clear floor near the room center, away from walls and other pickups.
	var center := to_global(Vector2(bounds.position * 16) + Vector2(bounds.size * 16) * 0.5)
	var candidates: Array[Vector2] = []
	var interior := Rect2(Vector2(bounds.position * 16), Vector2(bounds.size * 16)).grow(-24.0)
	for layer in tile_layers():
		if not is_floor(layer):
			continue
		for cell in layer.get_used_cells():
			var spot := layer.to_global(layer.map_to_local(cell))
			if interior.has_point(to_local(spot)):
				candidates.append(spot)
	candidates.sort_custom(func(a: Vector2, b: Vector2): return a.distance_squared_to(center) < b.distance_squared_to(center))
	var shape := RectangleShape2D.new()
	shape.size = Vector2(28, 20)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	for spot in candidates:
		query.transform = Transform2D(0.0, spot)
		if not space.intersect_shape(query, 1).is_empty():
			continue
		var occupied := false
		for pickup in get_tree().get_nodes_in_group("weapon_pickups"):
			if pickup.global_position.distance_squared_to(spot) < 32.0 * 32.0:
				occupied = true
				break
		if occupied:
			continue
		var chest := load("res://Entity/Items/WeaponChest.tscn").instantiate() as Node2D
		add_child(chest)
		chest.global_position = spot
		return

func _materialize_enemy(enemy: Node2D, original_mode: int, original_color: Color) -> void:
	var effect := SpawnEffect.instantiate() as Node2D
	add_child(effect)
	effect.global_position = enemy.get_shadow_anchor() if enemy.has_method("get_shadow_anchor") else enemy.global_position
	var tween := create_tween()
	tween.tween_property(enemy, "modulate:a", original_color.a, SPAWN_DURATION)
	var reference: WeakRef = weakref(enemy)
	get_tree().create_timer(SPAWN_DURATION, false).timeout.connect(_activate_spawned_enemy.bind(reference, original_mode))

func _activate_spawned_enemy(reference: WeakRef, original_mode: int) -> void:
	var spawned := reference.get_ref() as Node2D
	if is_instance_valid(spawned) and not spawned.is_queued_for_deletion():
		spawned.process_mode = original_mode


func validate(width: int) -> String:
	var error := super.validate(width)
	if not error.is_empty():
		return error
	if not has_node("Ground") or not has_node("PlayerSpawn"):
		return "Room needs Ground and PlayerSpawn."
	for layer in tile_layers():
		if layer is SpawnLayer:
			if is_floor(layer) or layer.collision_enabled or layer.navigation_enabled:
				return "Monster spawn layers cannot provide floor, collision, or navigation."
			for entry in layer.spawn_entries():
				if entry.has("error"):
					return "%s: %s" % [get_path_to(layer), entry.error]
	return ""

func spawn_enemies() -> void:
	if Engine.is_editor_hint() or _enemies_spawned:
		return
	var entries: Array[Dictionary] = []
	var has_spawn_layer := false
	for layer in tile_layers():
		if not layer is SpawnLayer:
			continue
		has_spawn_layer = true
		for entry in layer.spawn_entries():
			if entry.has("error"):
				push_error(entry.error)
				return
			entries.append({"scene": entry.scene, "transform": relative_transform(layer) * entry.transform, "is_boss": entry.is_boss})
	if not has_spawn_layer and enemy_scene != null and has_node("EnemySpawns"):
		for marker in $EnemySpawns.get_children():
			entries.append({"scene": enemy_scene, "transform": relative_transform(marker)})
	var enemies: Array[Node2D] = []
	for entry in entries:
		var instance: Node = entry.scene.instantiate()
		if not instance is Node2D:
			instance.free()
			for enemy in enemies:
				enemy.free()
			push_error("Monster Enemy Scene must have a Node2D root.")
			return
		instance.transform = entry.transform * instance.transform
		instance.set_meta(&"is_boss", entry.get("is_boss", false))
		enemies.append(instance)
	_enemies_spawned = true
	for enemy in enemies:
		if enemy is Entity and enemy_stat_multiplier != 1.0:
			enemy.max_health = roundi(enemy.max_health * enemy_stat_multiplier)
			enemy.health = roundi(enemy.health * enemy_stat_multiplier)
			enemy.strength = roundi(enemy.strength * enemy_stat_multiplier)
			enemy.magic_power = roundi(enemy.magic_power * enemy_stat_multiplier)
			enemy.flat_attack = roundi(enemy.flat_attack * enemy_stat_multiplier)
		var original_mode := enemy.process_mode
		var original_color := enemy.modulate
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.modulate.a = 0.0
		add_child(enemy)
		enemy_spawned.emit(enemy)
		_materialize_enemy(enemy, original_mode, original_color)
