extends Weapon

signal charge_started
signal charge_changed(progress: float)
signal charge_released(progress: float)
signal charge_cancelled

const ChargeData = preload("res://Entity/Player/Weapon/Charging/ChargeAttackData.gd")
const ChargeMeter = preload("res://Entity/Player/Weapon/Charging/ChargeMeter.gd")

@export var charge_data: ChargeData = ChargeData.new()

var is_charging := false
var charge_seconds := 0.0
var released_charge := 0.0
var _damage_multiplier := 1.0
var _range_multiplier := 1.0
var _lunge_multiplier := 1.0
var _charge_meter: Node2D
var _starting_hand_rotation := 0.0

func _ready() -> void:
	super()
	_charge_meter = ChargeMeter.new()
	_charge_meter.top_level = true
	_charge_meter.z_index = 20
	var meter_material := CanvasItemMaterial.new()
	meter_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_charge_meter.material = meter_material
	_charge_meter.hide()
	add_child(_charge_meter)

func _process(delta: float) -> void:
	super(delta)
	if not is_charging:
		return
	if not is_instance_valid(attack_source) or attack_source.current_state != Entity.State.ATTACKING:
		cancel_charge()
		return
	_charge_meter.global_position = attack_source.body_sprite.global_position + Vector2(0, -26)
	hand1.rotation = lerpf(_starting_hand_rotation, charge_data.charged_hand_rotation, get_charge_progress())

func get_charge_progress() -> float:
	return clampf(charge_seconds / maxf(charge_data.max_charge_seconds, 0.1), 0.0, 1.0)

func handle_attack_input(pressed: bool, delta: float) -> void:
	if is_charging:
		if attack_source.current_state != Entity.State.ATTACKING:
			cancel_charge()
			return
		if not pressed:
			_release_charge(attack_source.attack_direction)
			return
		charge_seconds = minf(charge_seconds + delta, charge_data.max_charge_seconds)
		_charge_meter.progress = get_charge_progress()
		charge_changed.emit(get_charge_progress())
	elif pressed:
		attack_source.attack()

## Entity.attack() enters ATTACKING; no damage, buffs or animation fire until release.
func attack(direction: Vector2) -> void:
	attack_direction = direction
	charge_seconds = 0.0
	released_charge = 0.0
	_damage_multiplier = 1.0
	_range_multiplier = 1.0
	_lunge_multiplier = 1.0
	combo = 0
	animation_playback.start("Idle", true)
	animation_tree.advance(0.0)
	_starting_hand_rotation = hand1.rotation
	animation_tree.active = false
	is_charging = true
	_charge_meter.progress = 0.0
	_charge_meter.show()
	charge_started.emit()

func _release_charge(direction: Vector2) -> void:
	released_charge = get_charge_progress()
	_damage_multiplier = lerpf(1.0, charge_data.max_damage_multiplier, released_charge)
	_range_multiplier = lerpf(1.0, charge_data.max_range_multiplier, released_charge)
	_lunge_multiplier = lerpf(1.0, charge_data.max_lunge_multiplier, released_charge)
	is_charging = false
	_charge_meter.hide()
	animation_tree.active = true
	# Normal Weapon.attack prepares buffs and plays the weapon's inherited motion.
	super.attack(direction)
	charge_released.emit(released_charge)

func cancel_charge() -> void:
	var was_charging := is_charging
	is_charging = false
	charge_seconds = 0.0
	released_charge = 0.0
	_damage_multiplier = 1.0
	_range_multiplier = 1.0
	_lunge_multiplier = 1.0
	if is_instance_valid(_charge_meter):
		_charge_meter.hide()
	animation_tree.active = true
	if was_charging:
		animation_playback.start("Idle", true)
		animation_tree.advance(0.0)
		charge_cancelled.emit()

func interrupt_attack() -> void:
	cancel_charge()
	super()

func key_end_attack() -> void:
	super()
	_damage_multiplier = 1.0
	_range_multiplier = 1.0
	_lunge_multiplier = 1.0

func get_attack_move_multiplier() -> float:
	return charge_data.charge_move_multiplier if is_charging else super()

func allows_attack_aim() -> bool:
	return is_charging

func get_attack_damage_multiplier() -> float:
	return _damage_multiplier

func get_attack_range_multiplier() -> float:
	return _range_multiplier

func key_play_rebound(direction: rebound_direction, power: float) -> void:
	var multiplier := charge_data.base_lunge_multiplier * _lunge_multiplier if direction == rebound_direction.attack_direction else 1.0
	super(direction, power * multiplier)
