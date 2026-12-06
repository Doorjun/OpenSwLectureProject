extends PlayerAugment

const RANGE_PERCENT := 60
const SPEED_PENALTY_PERCENT := 15

func _init() -> void:
	super(
		"거인의 휘두름",
		"근접 공격 범위가 %d%% 증가하지만 공격 속도가 %d%% 감소합니다." % [RANGE_PERCENT, SPEED_PENALTY_PERCENT],
		"✷", Color("#ffd080"), Rarity.LEGENDARY
	)

func apply_to(player: Player) -> void:
	player.attack_range_multiplier *= 1.0 + RANGE_PERCENT / 100.0
	player.attack_speed *= 1.0 - SPEED_PENALTY_PERCENT / 100.0
