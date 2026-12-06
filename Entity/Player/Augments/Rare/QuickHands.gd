extends PlayerAugment

const BONUS_PERCENT := 15

func _init() -> void:
	super(
		"속공",
		"공격 속도가 %d%% 증가합니다." % BONUS_PERCENT,
		"»", Color("#a4e9dd"), Rarity.RARE
	)

func apply_to(player: Player) -> void:
	player.attack_speed *= 1.0 + BONUS_PERCENT / 100.0
