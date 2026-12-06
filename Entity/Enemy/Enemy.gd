extends Entity
class_name Enemy

signal died(enemy)

const AttackCoordinator = preload("res://Entity/Enemy/AI/AttackCoordinator.gd")
const ExperiencePool = preload("res://Entity/Items/ExperiencePool.gd")

@export_category("Rewards")
## Experience dropped when this enemy dies. Set to 0 for no drop.
@export_range(0, 1000, 1, "or_greater") var experience_reward: int = 25

## Gold dropped on death. Set to 0 to disable.
@export_range(0, 1000, 1, "or_greater") var gold_reward: int = 5

@export_category("AI")
@export_range(1.0, 1000.0, 1.0) var detection_range: float = 200.0
@export_range(16.0, 500.0, 1.0) var attack_range: float = 40.0
## Waiting melee enemies spread around this radius. Ranged AI keeps its approach distance.
@export_range(40.0, 300.0, 1.0) var waiting_distance: float = 96.0
@export_range(0.0, 1.0, 0.05) var waiting_move_multiplier: float = 0.55
@export var projectile_scenes: Array[PackedScene] = []

@export_category("Melee Lunge")
@export_range(0.0, 32.0, 1.0) var melee_lunge_distance: float = 12.0
@export_range(0.02, 0.4, 0.01) var melee_lunge_duration: float = 0.12

@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D
@onready var detection_area: Area2D = $DetectionArea
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var animation_tree: AnimationTree = $AnimationTree
@onready var animation_playback: AnimationNodeStateMachinePlayback = $AnimationTree["parameters/playback"]

var _attack_coordinator: Node
var _waiting_time := 0.0
var target: Entity
var _lunge_direction := Vector2.ZERO
var _lunge_speed := 0.0
var _lunge_time_left := 0.0
var _projectile_index := 0
var _body_attack_animation: StringName = &"Idle"

func get_attack_coordinator() -> Node:
	if not is_instance_valid(_attack_coordinator):
		var tree_root := get_tree().root
		_attack_coordinator = tree_root.get_node_or_null("EnemyAttackCoordinator")
		if _attack_coordinator == null:
			_attack_coordinator = AttackCoordinator.new()
			_attack_coordinator.name = "EnemyAttackCoordinator"
			tree_root.add_child(_attack_coordinator)
	return _attack_coordinator

func can_reserve_attack_turn(victim: Node) -> bool:
	return is_target_alive() and target == victim and current_state not in [State.HURT, State.DEAD]

func is_attack_in_progress() -> bool:
	return current_state == State.ATTACKING

func request_attack_turn() -> bool:
	return is_target_alive() and get_attack_coordinator().request(self, target)

func release_attack_turn() -> void:
	if is_instance_valid(_attack_coordinator):
		_attack_coordinator.release(self)

func _exit_tree() -> void:
	release_attack_turn()

func move_to_combat_position(destination: Vector2, speed: float = 1.0) -> void:
	var next := destination
	var map := nav_agent.get_navigation_map()
	if not NavigationServer2D.map_get_regions(map).is_empty():
		if NavigationServer2D.map_get_iteration_id(map) == 0:
			move_direction = Vector2.ZERO
			return
		if nav_agent.target_position.distance_to(destination) >= 8.0:
			nav_agent.target_position = destination
		if nav_agent.is_navigation_finished():
			move_direction = Vector2.ZERO
			return
		next = nav_agent.get_next_path_position()
	move_direction = global_position.direction_to(next) * speed

func wait_and_surround(delta: float, radius: float) -> void:
	if not is_target_alive() or current_state in [State.HURT, State.DEAD, State.ATTACKING]:
		move_direction = Vector2.ZERO
		return
	_waiting_time += delta
	var peers: Array[Node] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Enemy and node.is_target_alive() and node.target == target and node.current_state != State.DEAD:
			peers.append(node)
	peers.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	var index := maxi(peers.find(self), 0)
	var angle := TAU * float(index) / maxi(peers.size(), 1)
	var destination := target.global_position + Vector2.from_angle(angle) * radius
	aim_at(target.global_position)
	# Alternate settling in a slot and a short rest instead of continuous circling.
	if global_position.distance_to(destination) <= 10.0 or fmod(_waiting_time + index * 0.19, 1.8) > 1.3:
		move_direction = Vector2.ZERO
	else:
		var offset := global_position - target.global_position
		var current_angle := offset.angle() if offset.length() > 1.0 else angle
		var turn := clampf(wrapf(angle - current_angle, -PI, PI), -0.45, 0.45)
		var waypoint := target.global_position + Vector2.from_angle(current_angle + turn) * radius
		move_to_combat_position(waypoint, waiting_move_multiplier)


func _ready() -> void:
	super()
	animation_tree.active = true
	_play_body_animation(&"Idle", true)
	if is_instance_valid(equipped_weapon):
		equipped_weapon.melee_attack_started.connect(start_melee_lunge)
		equipped_weapon.projectile_volley_started.connect(_select_weapon_projectile)
	add_to_group("enemies")
	var detection_shape := detection_area.get_node("CollisionShape2D") as CollisionShape2D
	var detection_circle := detection_shape.shape.duplicate() as CircleShape2D
	detection_shape.scale = Vector2.ONE
	detection_circle.radius = detection_range
	detection_shape.shape = detection_circle

func _physics_process(delta: float) -> void:
	_refresh_target()
	if not is_target_alive() or current_state in [State.HURT, State.DEAD]:
		release_attack_turn()
	super(delta)

func _refresh_target() -> void:
	# Hit stop briefly removes the player's areas from overlap notifications.
	if target != null and (not is_target_alive() or global_position.distance_to(target.global_position) > detection_range + 32.0):
		target = null

func _play_body_animation(animation_name: StringName, restart: bool = false) -> void:
	if restart or animation_playback.get_current_node() != animation_name:
		animation_playback.start(animation_name, true)
		animation_tree.advance(0.0)

func play_attack_animation(animation_name: StringName) -> void:
	_body_attack_animation = animation_name
	animation_tree.set("parameters/%s/attack_speed/scale" % animation_name, maxf(attack_speed, 0.01))
	_play_body_animation(animation_name, true)

func update_animation() -> void:
	match current_state:
		State.IDLE:
			_play_body_animation(&"Idle")
		State.RUNNING, State.DASHING:
			_play_body_animation(&"Run")
		State.ATTACKING:
			_play_body_animation(_body_attack_animation)
		State.HURT:
			_play_body_animation(&"Hurt")

## AnimationPlayer method tracks provide attack timing.
func on_animation_attack_hit(_animation_name: StringName) -> void:
	pass

func finish_body_action(animation_name: StringName) -> void:
	if animation_playback.get_current_node() != animation_name:
		return
	if current_state == State.HURT:
		current_state = State.IDLE
	elif current_state == State.ATTACKING:
		end_attack()
	update_animation()

func play_hit_effect() -> void:
	if current_state == State.DEAD:
		return
	super()
	release_attack_turn()
	current_state = State.HURT
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO
	dash_time_left = 0.0
	_lunge_time_left = 0.0
	if is_instance_valid(equipped_weapon):
		equipped_weapon.interrupt_attack.call_deferred()
	_play_body_animation(&"Hurt", true)

func play_death_animation() -> void:
	_play_body_animation(&"Death", true)

func next_projectile_scene(fallback: PackedScene) -> PackedScene:
	if projectile_scenes.is_empty():
		return fallback
	var scene := projectile_scenes[_projectile_index % projectile_scenes.size()]
	_projectile_index += 1
	return scene if scene != null else fallback

func _select_weapon_projectile() -> void:
	equipped_weapon.bullet_prefab = next_projectile_scene(equipped_weapon.bullet_prefab)

func start_melee_lunge(distance_override: float = -1.0, duration_override: float = -1.0) -> void:
	if current_state != State.ATTACKING:
		return
	_lunge_direction = attack_direction.normalized()
	if _lunge_direction.is_zero_approx():
		_lunge_direction = Vector2.LEFT if body_sprite.flip_h else Vector2.RIGHT
	var distance := melee_lunge_distance if distance_override < 0.0 else distance_override
	var duration := melee_lunge_duration if duration_override < 0.0 else duration_override
	_lunge_time_left = maxf(duration, 0.02) / maxf(attack_speed, 0.01)
	_lunge_speed = maxf(distance, 0.0) / _lunge_time_left

func attack_with_animation(_animation_name: StringName, _distance: float = -1.0, _duration: float = -1.0) -> bool:
	return attack()

func get_movement_velocity(direction: Vector2) -> Vector2:
	var movement := super(direction)
	if current_state != State.ATTACKING:
		_lunge_time_left = 0.0
		return movement
	var delta := get_physics_process_delta_time()
	var step := minf(delta, _lunge_time_left)
	_lunge_time_left -= step
	return movement + _lunge_direction * _lunge_speed * step / maxf(delta, 0.00001)

func end_attack() -> void:
	release_attack_turn()
	_lunge_time_left = 0.0
	super()

func is_target_alive() -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	return target.current_state != State.DEAD

func die() -> void:
	if current_state == State.DEAD:
		return
	_lunge_time_left = 0.0
	release_attack_turn()
	var drop_position := global_position
	super()
	died.emit(self)
	if experience_reward > 0 or gold_reward > 0:
		_drop_rewards.call_deferred(drop_position)

func _drop_rewards(drop_position: Vector2) -> void:
	if not is_inside_tree():
		return
	var parent := get_parent() as Node2D
	if parent == null:
		return
	if experience_reward > 0:
		ExperiencePool.find_or_create(parent).scatter(experience_reward, drop_position)
	if gold_reward > 0:
		ExperiencePool.find_or_create(parent, true).scatter(gold_reward, drop_position)

func is_target_in_attack_range() -> bool:
	return is_target_alive() and global_position.distance_to(target.global_position) <= attack_range

func _on_detection_area_area_entered(area: Area2D) -> void:
	target = area.owner as Player

func _on_detection_area_area_exited(area: Area2D) -> void:
	if is_instance_valid(target) and area.owner == target:
		_refresh_target()
