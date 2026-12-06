extends PlayerAugment

const BONUS := 3

func _init() -> void:
	super(
		"충격 흡수",
		"고정 방어력이 %d 증가합니다." % BONUS,
		"■", Color("#a2dacb"), Rarity.RARE
	)

func apply_to(player: Player) -> void:
	player.flat_defense += BONUS
