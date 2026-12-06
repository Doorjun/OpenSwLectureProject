extends Resource

## Charge behavior shared by melee and projectile weapons using ChargedWeapon.
@export_range(0.1, 20.0, 0.1) var max_charge_seconds := 5.0
@export_range(0.0, 1.0, 0.05) var charge_move_multiplier := 0.5
@export_range(1.0, 10.0, 0.1) var max_damage_multiplier := 3.0
@export_range(1.0, 4.0, 0.1) var max_range_multiplier := 2.0
## Base forward impulse multiplier, applied before the charge bonus.
@export_range(0.0, 5.0, 0.1) var base_lunge_multiplier := 1.0
## Multiplier for forward rebound impulses at full charge.
@export_range(1.0, 5.0, 0.1) var max_lunge_multiplier := 1.0
## Local hand angle when the weapon is fully drawn back.
@export var charged_hand_rotation := -1.5
