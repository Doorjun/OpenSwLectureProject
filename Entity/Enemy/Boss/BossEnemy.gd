extends Enemy

@export var boss_display_name := "해골 보스"

signal ground_impact(position: Vector2, strength: float)
signal projectile_fired(origin: Vector2, direction: Vector2, speed: float)
signal pattern_started(index: int)
signal pattern_event(index: int, event: int)

const Laser = preload("res://Entity/Enemy/Boss/BossLaser.gd")
const Shockwave = preload("res://Entity/Enemy/Boss/BossShockwave.gd")
const Zone = preload("res://Entity/Enemy/Boss/BossAttackZone.gd")
const CircleShot = preload("res://Entity/Enemy/Projectiles/EnemyCircle.tscn")
const DiamondShot = preload("res://Entity/Enemy/Projectiles/EnemyDiamond.tscn")
const GROWL_SOUND = preload("res://Audio/Sources/Original/boss_growl.wav")
const BARRAGE_SOUND = preload("res://Audio/Sources/Original/boss_barrage.wav")
const SLAM_SOUND = preload("res://Audio/Sources/Original/boss_slam.wav")
const OPEN_MOUTH_FRAME := 3
const PATTERN_NAMES := ["오른손 삼연격 탄막", "추적 레이저", "추적 부채꼴 사격", "왼손 추적 삼연격", "차징 오연 충격파", "왼손 삼연 바닥 긁기"]
const LEFT_REST := Vector2(-60, -8)
const RIGHT_REST := Vector2(60, -8)
@export var automatic_patterns := true
@export_range(0.0,10.0,0.1) var left_hand_cooldown := 3.0
@export_range(0.0,10.0,0.1) var right_hand_cooldown := 3.0
@export_range(0.1,1.0,0.05) var barrage_speed_multiplier := 0.65
@export_range(20.0,300.0,5.0) var left_tracking_speed := 120.0
@export_range(20.0,200.0,5.0) var shock_tracking_speed := 80.0
var _shock_tracking_locked := false
const SHOCK_HOVER_HEIGHT := 85.0
var active_pattern := -1
var _hand_bags: Dictionary = {0: [], 1: []}
var _last_hand_pattern: Dictionary = {0: -1, 1: -1}
var _hand_patterns: Dictionary = {}
var _hand_cooldowns: Dictionary = {0: 0.0, 1: 0.0}
var _hand_elapsed: Dictionary = {}
var _hand_timeouts: Dictionary = {}
var _attack_owners: Dictionary = {}
var _event_pattern := -1
var _pattern_rng := RandomNumberGenerator.new()
var _pattern_elapsed := 0.0
var _pattern_timeout := 0.0
var _recovery := 0.8
var _locked_target := Vector2.ZERO
var _right_slam_position := Vector2.ZERO
var _follow_part: StringName = &""
const LEFT_HOVER_HEIGHT := 70.0
var _charge: Sprite2D
var _shock_center := Vector2.ZERO
var _attacks: Array[Node2D] = []
var _part_tweens: Dictionary = {}
var _materials: Array[ShaderMaterial] = []
var _mouth_open := false
@onready var left_hand: Node2D = $LeftHand
@onready var right_hand: Node2D = $RightHand

func _ready() -> void:
	_pattern_rng.randomize()
	equipped_weapon = null
	$wood_bow.queue_free()
	super()
	for area in [$Hitbox, $LeftHand/Hitbox, $RightHand/Hitbox]:
		area.owner = self
	_materials.append(hit_flash_material)
	for sprite in [$LeftHand/Sprite2D, $RightHand/Sprite2D]:
		var material := ShaderMaterial.new()
		material.shader = HIT_FLASH_SHADER
		sprite.material = material
		_materials.append(material)
	set_meta(&"is_boss", true)
	body_sprite.frame_changed.connect(_on_body_frame_changed)

func _on_body_frame_changed() -> void:
	var mouth_open := body_sprite.frame >= OPEN_MOUTH_FRAME
	if mouth_open and not _mouth_open and current_state == State.ATTACKING:
		AudioManager.play_sfx(GROWL_SOUND, -16.0, 0.06)
	_mouth_open = mouth_open

func _physics_process(delta: float) -> void:
	super(delta)
	if current_state == State.DEAD:
		return
	for hand in [0,1]:
		_hand_cooldowns[hand] = maxf(0.0,float(_hand_cooldowns[hand])-delta)
	for hand in _hand_patterns.keys():
		_hand_elapsed[hand] = float(_hand_elapsed[hand])+delta
		if float(_hand_elapsed[hand]) >= float(_hand_timeouts[hand]):
			_finish_hand(hand)
	if not _follow_part.is_empty() and is_target_alive():
		left_hand.global_position = left_hand.global_position.move_toward(target.global_position-Vector2(0,LEFT_HOVER_HEIGHT),left_tracking_speed*delta*attack_speed)
	if is_pattern_active(4) and not _shock_tracking_locked:
		var charge_time := float(_hand_elapsed.get(1,0.0))*attack_speed
		if charge_time >= 0.5 and is_target_alive():
			left_hand.global_position = left_hand.global_position.move_toward(target.global_position-Vector2(0,SHOCK_HOVER_HEIGHT),shock_tracking_speed*delta*attack_speed)
		_shock_center = left_hand.global_position+Vector2(0,SHOCK_HOVER_HEIGHT)
		if charge_time >= 2.42:
			_shock_tracking_locked = true
	if is_instance_valid(_charge):
		var progress := clampf(float(_hand_elapsed.get(1,0.0))*attack_speed/2.6,0.0,1.0)
		_charge.scale = Vector2.ONE*(1.0+progress*3.0)
		_charge.modulate.a = 0.55+0.35*absf(sin(float(_hand_elapsed.get(1,0.0))*32.0))
	_recovery = maxf(0.0,_recovery-delta)

func can_schedule_hand(hand: int) -> bool:
	return automatic_patterns and _recovery <= 0.0 and is_target_alive() and current_state in [State.IDLE, State.RUNNING, State.ATTACKING] and not _hand_patterns.has(hand) and float(_hand_cooldowns.get(hand, INF)) <= 0.0

func is_pattern_active(index: int) -> bool:
	return index >= 0 and index < PATTERN_NAMES.size() and current_state != State.DEAD and int(_hand_patterns.get(0 if index<3 else 1,-1)) == index

func _process(_delta: float) -> void:
	$BossHealth/HealthBar.max_value = max_health
	$BossHealth/HealthBar.value = maxi(health, 0)
	var names: Array[String] = []
	for index in _hand_patterns.values():
		names.append(PATTERN_NAMES[index])
	$BossHealth/Name.text = boss_display_name if names.is_empty() else boss_display_name + " · " + " / ".join(names)

func _refresh_target() -> void:
	super()
	if is_target_alive() or current_state == State.DEAD:
		return
	var nearest := detection_range * detection_range
	for node in get_tree().get_nodes_in_group("player"):
		var candidate := node as Entity
		if candidate == null or candidate.current_state == State.DEAD or candidate.is_queued_for_deletion():
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance <= nearest:
			nearest = distance
			target = candidate

func _on_detection_area_area_entered(area: Area2D) -> void:
	var candidate := area.owner as Player
	if candidate != null and candidate.current_state != State.DEAD:
		target = candidate

func attack() -> bool:
	var available: Array[int] = []
	for hand in [0,1]:
		if not _hand_patterns.has(hand) and _hand_cooldowns[hand]<=0.0:
			available.append(hand)
	if available.is_empty():
		return false
	var hand: int = available[_pattern_rng.randi_range(0,available.size()-1)]
	return start_random_hand_pattern(hand)

## Pattern execution API shared by the behavior tree and manual debug attacks.
func start_random_hand_pattern(hand: int) -> bool:
	if hand not in [0,1]:
		return false
	var bag: Array = _hand_bags[hand]
	if bag.is_empty():
		for i in range(hand*3,hand*3+3):
			bag.append(i)
		for i in range(bag.size()-1,0,-1):
			var other := _pattern_rng.randi_range(0,i)
			var value: int = bag[i]
			bag[i] = bag[other]
			bag[other] = value
		if bag.back() == _last_hand_pattern[hand]:
			var value: int = bag.back()
			bag[-1] = bag[0]
			bag[0] = value
	var index: int = bag.back()
	if not start_pattern(index):
		return false
	bag.pop_back()
	_last_hand_pattern[hand] = index
	return true

func start_pattern(index: int, ignore_cooldown: bool = false) -> bool:
	if index < 0 or index >= PATTERN_NAMES.size() or current_state not in [State.IDLE, State.RUNNING, State.ATTACKING] or not is_target_alive():
		return false
	var hand := 0 if index<3 else 1
	if _hand_patterns.has(hand) or (not ignore_cooldown and _hand_cooldowns[hand]>0.0):
		return false
	_hand_patterns[hand] = index
	active_pattern = index
	_event_pattern = index
	_pattern_elapsed = 0.0
	var clip_name := StringName("Attack%02d" % (index + 1))
	_pattern_timeout = animation_player.get_animation(clip_name).length / maxf(attack_speed, 0.01) + 0.35
	_hand_elapsed[hand] = 0.0
	_hand_timeouts[hand] = _pattern_timeout
	animation_tree.active = true
	_locked_target = target.global_position
	if index == 0:
		_right_slam_position = target.global_position
	move_direction = Vector2.ZERO
	current_state = State.ATTACKING
	aim_at(_locked_target)
	match index:
		0, 3, 5:
			boss_pattern_event_for(index,0)
		1:
			_spawn_tracking_laser()
		2:
			_move_part(&"RightHand", RIGHT_REST + Vector2(0,-25), 0.3 / maxf(attack_speed,0.01))
		4:
			_shock_tracking_locked = false
			_shock_center = to_global(LEFT_REST)
			_move_part(&"LeftHand", LEFT_REST + Vector2(0,-85), 0.5 / maxf(attack_speed,0.01))
			_charge = Sprite2D.new()
			_charge.texture = preload("res://asset/Bullet_Circle.png")
			_charge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_charge.modulate = Color(1,0.25,0.12,0.8)
			left_hand.add_child(_charge)
	if hand == 0:
		play_attack_animation(clip_name)
	else:
		$LeftAnimationPlayer.speed_scale = maxf(attack_speed,0.01)
		$LeftAnimationPlayer.play(clip_name)
	pattern_started.emit(index)
	return true

func _make_zone(position_value: Vector2, size_value: Vector2, delay: float, part: StringName = &"") -> Node2D:
	var zone := Zone.new()
	zone.source = weakref(self)
	zone.size = size_value
	zone.windup = delay / maxf(attack_speed, 0.01)
	zone.damage = strength
	zone.position = position_value
	get_parent().add_child(zone)
	zone.global_position = position_value
	_register_attack(zone,_event_pattern)
	zone.activated.connect(_on_slam_impact)
	if not part.is_empty():
		_move_part_global(part, position_value + Vector2(0, -55), 0.3 / maxf(attack_speed, 0.01))
		zone.striking.connect(_on_zone_striking.bind(part))
	return zone

func _on_sweep_striking(zone: Node2D) -> void:
	if current_state == State.ATTACKING:
		_move_part_global(&"LeftHand", zone.to_global(Vector2(zone.size.x * 0.5, 0)), 0.3 / maxf(attack_speed, 0.01))

func _on_tracking_slam_locked(_zone: Node2D) -> void:
	# Freeze the hand and its projected warning together before descending.
	_follow_part = &""

func _on_zone_striking(zone: Node2D, part: StringName) -> void:
	if current_state == State.ATTACKING:
		if _follow_part == part:
			_follow_part = &""
		_move_part_global(part, zone.global_position, 0.12 / maxf(attack_speed, 0.01))

func _spawn_tracking_laser() -> void:
	var laser := Laser.new()
	laser.source = weakref(self)
	laser.tracking_target = weakref(target)
	laser.origin_marker = weakref($RightHand/Muzzle)
	var origin: Vector2 = $RightHand/Muzzle.global_position
	laser.beam_direction = origin.direction_to(target.body_sprite.global_position)
	laser.turn_speed = deg_to_rad(12.0) * maxf(attack_speed,0.01)
	laser.windup = 0.9 / maxf(attack_speed,0.01)
	laser.active_duration = 2.0 / maxf(attack_speed,0.01)
	laser.damage = magic_power
	get_parent().add_child(laser)
	laser.global_position = origin
	_register_attack(laser,1)

## All follow-ups and firing events are authored in the inherited AnimationPlayer.
func boss_pattern_event_for(index: int, event: int) -> void:
	if not is_pattern_active(index) or not is_target_alive():
		return
	_event_pattern = index
	match index:
		0:
			var zone := _make_zone(_right_slam_position, Vector2(64,56), 0.8, &"RightHand")
			zone.activated.connect(_on_right_slam.bind(event))
		2:
			var origin: Vector2 = $RightHand/Muzzle.global_position
			var angle := origin.direction_to(target.body_sprite.global_position).angle()
			AudioManager.play_sfx(BARRAGE_SOUND, -8.0, 0.09)
			for i in range(7):
				_fire(DiamondShot, origin, Vector2.from_angle(angle + (i-3)*0.14), 155.0,2)
		3:
			var zone := _make_zone(left_hand.global_position+Vector2(0,LEFT_HOVER_HEIGHT), Vector2(60,52), 1.6)
			zone.tracking_target = weakref(left_hand)
			zone.tracking_offset = Vector2(0,LEFT_HOVER_HEIGHT)
			zone.strike_lead_time = 0.12 / maxf(attack_speed,0.01)
			zone.tracking_locked.connect(_on_tracking_slam_locked)
			zone.tracking_lock_time = 0.18 / maxf(attack_speed,0.01)
			zone.striking.connect(_on_zone_striking.bind(&"LeftHand"))
			if _part_tweens.has(&"LeftHand") and _part_tweens[&"LeftHand"].is_valid():
				_part_tweens[&"LeftHand"].kill()
			_follow_part = &"LeftHand"
		4:
			if event == 0:
				if is_instance_valid(_charge):
					_charge.queue_free()
				_move_part_global(&"LeftHand", _shock_center, 0.18 / maxf(attack_speed,0.01))
				_part_tweens[&"LeftHand"].finished.connect(_on_shock_slam_impact.bind(_shock_center))
			var wave := Shockwave.new()
			wave.source = weakref(self)
			wave.inner_radius = event * 56.0
			wave.outer_radius = (event+1)*56.0
			wave.windup = 0.44 / maxf(attack_speed,0.01)
			wave.damage = strength
			get_parent().add_child(wave)
			wave.global_position = _shock_center
			_register_attack(wave,4)
		5:
			var origin := left_hand.global_position
			var direction := origin.direction_to(target.global_position)
			if direction.is_zero_approx():
				direction = Vector2.RIGHT
			var length := clampf(origin.distance_to(target.global_position)+65.0, 120.0, 300.0)
			var zone := _make_zone(origin+direction*length*0.5, Vector2(length,34), 1.3)
			zone.global_rotation = direction.angle()
			zone.sweep_duration = 0.35 / maxf(attack_speed,0.01)
			zone.striking.connect(_on_scrape_striking)
			_move_part_global(&"LeftHand", origin+Vector2(0,-24), 0.2 / maxf(attack_speed,0.01))
	pattern_event.emit(index,event)

func _shake_impact(position_value: Vector2, strength: float, duration: float = 0.28) -> void:
	ground_impact.emit(position_value,strength)
	for node in get_tree().get_nodes_in_group("player"):
		var player := node as Player
		if player == null or player.current_state == State.DEAD:
			continue
		var distance := position_value.distance_to(player.global_position)
		if distance <= 600.0:
			player.shake_camera(strength*lerpf(1.0,0.3,distance/600.0),duration)

func _on_slam_impact(zone: Node2D) -> void:
	var index := int(_attack_owners.get(zone.get_instance_id(),-1))
	if is_pattern_active(index):
		if index != 5:
			AudioManager.play_sfx(SLAM_SOUND, -2.0, 0.07)
		_shake_impact(zone.global_position,2.5 if index==5 else 5.0,0.22 if index==5 else 0.28)

func _on_shock_slam_impact(position_value: Vector2) -> void:
	if is_pattern_active(4):
		AudioManager.play_sfx(SLAM_SOUND, -0.5, 0.02)
		_shake_impact(position_value,10.0,0.65)

func _on_right_slam(zone: Node2D, event: int) -> void:
	if not is_pattern_active(0):
		return
	AudioManager.play_sfx(BARRAGE_SOUND, -11.0, 0.09)
	# Half a bullet spacing between waves, with faster follow-ups crossing the older ring.
	for i in range(16):
		_fire(CircleShot, zone.global_position, Vector2.from_angle(TAU*i/16.0 + event*PI/16.0), 110.0+event*35.0,0)

func _on_scrape_striking(zone: Node2D) -> void:
	if is_pattern_active(5):
		left_hand.global_position = zone.to_global(Vector2(-zone.size.x*0.5,0))
		_move_part_global(&"LeftHand", zone.to_global(Vector2(zone.size.x*0.5,0)), zone.sweep_duration)

func _fire(scene: PackedScene, origin: Vector2, direction: Vector2, speed: float, pattern: int) -> void:
	speed *= barrage_speed_multiplier
	var projectile := scene.instantiate() as Bullet
	get_parent().add_child(projectile)
	projectile.global_position = origin
	projectile.hitbox.collision_mask = weapon_hitbox_mask
	projectile.deactivated.connect(_on_projectile_deactivated, CONNECT_ONE_SHOT)
	projectile.set_bullet(magic_power, direction, speed, 4.0, 0, DamageType.MAGIC, magic_penetration, self)
	_register_attack(projectile,pattern)
	projectile_fired.emit(origin,direction,speed)

func _on_projectile_deactivated(projectile: Bullet) -> void:
	_attack_owners.erase(projectile.get_instance_id())
	_attacks.erase(projectile)
	projectile.queue_free()

func _move_part(part: StringName, destination: Vector2, duration: float) -> void:
	var node := get_node(NodePath(part)) as Node2D
	if _part_tweens.has(part) and _part_tweens[part].is_valid():
		_part_tweens[part].kill()
	var tween := create_tween()
	_part_tweens[part] = tween
	tween.tween_property(node, "position", destination, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _move_part_global(part: StringName, destination: Vector2, duration: float) -> void:
	_move_part(part, to_local(destination), duration)

func _register_attack(node: Node2D, index: int) -> void:
	_attacks.append(node)
	_attack_owners[node.get_instance_id()] = index

func finish_hand_action(clip: StringName) -> void:
	var index := int(str(clip).trim_prefix("Attack"))-1
	if is_pattern_active(index):
		_finish_hand(0 if index<3 else 1)

func _finish_hand(hand: int) -> void:
	if not _hand_patterns.has(hand):
		return
	var index: int = _hand_patterns[hand]
	for node in _attacks.duplicate():
		if is_instance_valid(node) and not node.is_queued_for_deletion() and int(_attack_owners.get(node.get_instance_id(),-1)) == index and not node is Bullet:
			node.queue_free()
	_hand_patterns.erase(hand)
	_hand_elapsed.erase(hand)
	_hand_timeouts.erase(hand)
	_hand_cooldowns[hand] = right_hand_cooldown if hand==0 else left_hand_cooldown
	if hand==0:
		_play_body_animation(&"Idle",true)
		_move_part(&"RightHand",RIGHT_REST,0.35)
	else:
		$LeftAnimationPlayer.stop()
		_follow_part = &""
		if is_instance_valid(_charge):
			_charge.queue_free()
		_move_part(&"LeftHand",LEFT_REST,0.35)
	active_pattern = -1 if _hand_patterns.is_empty() else int(_hand_patterns.values()[0])
	if _hand_patterns.is_empty():
		super.end_attack()
	else:
		current_state = State.ATTACKING
	_attacks = _attacks.filter(func(node): return is_instance_valid(node) and not node.is_queued_for_deletion())
	var retained: Dictionary = {}
	for node in _attacks:
		retained[node.get_instance_id()] = _attack_owners.get(node.get_instance_id(),-1)
	_attack_owners = retained

func end_attack() -> void:
	for hand in _hand_patterns.keys():
		_finish_hand(hand)
	super()


func play_hit_effect() -> void:
	# This boss keeps its pattern; all three parts flash against the shared HP.
	if current_state == State.DEAD:
		return
	if hit_flash_tween != null and hit_flash_tween.is_valid():
		hit_flash_tween.kill()
	for material in _materials:
		material.set_shader_parameter("flash_color", hit_flash_color)
		material.set_shader_parameter("flash_amount", 1.0)
	hit_flash_tween = create_tween().set_parallel(true)
	for material in _materials:
		hit_flash_tween.tween_property(material, "shader_parameter/flash_amount", 0.0, hit_flash_duration)

func die() -> void:
	if current_state == State.DEAD:
		return
	$BTPlayer.active = false
	$LeftAnimationPlayer.stop()
	_hand_patterns.clear()
	_follow_part = &""
	if is_instance_valid(_charge):
		_charge.queue_free()
	for tween in _part_tweens.values():
		if tween.is_valid():
			tween.kill()
	for node in _attacks.duplicate():
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			if node is Bullet:
				node.deactivate()
			else:
				node.queue_free()
	_attacks.clear()
	for area in [$Hitbox, $LeftHand/Hitbox, $RightHand/Hitbox]:
		area.set_deferred("monitorable", false)
	$CollisionShape2D.set_deferred("disabled", true)
	$BossHealth.hide()
	super()

func _exit_tree() -> void:
	for node in _attacks.duplicate():
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
	super()
