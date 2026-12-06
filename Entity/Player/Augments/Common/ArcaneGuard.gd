extends PlayerAugment

const BONUS := 12

func _init() -> void:
	super(
		"마력 장막",
		"마법 방어력이 %d 증가합니다." % BONUS,
		"◇", Color("#aebaff"), Rarity.COMMON
	)

func apply_to(player: Player) -> void:
	player.magic_defense += BONUS
