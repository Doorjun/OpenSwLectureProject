extends PlayerAugment

const BONUS_PERCENT := 25

func _init() -> void:
	super(
		"넓은 궤적",
		"근접 공격 범위가 %d%% 증가합니다." % BONUS_PERCENT,
		"◈", Color("#c9b2ff"), Rarity.UNIQUE
	)

func apply_to(player: Player) -> void:
	player.attack_range_multiplier *= 1.0 + BONUS_PERCENT / 100.0
