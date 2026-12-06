extends PlayerAugment

const BONUS := 12

func _init() -> void:
	super(
		"철갑 피부",
		"물리 방어력이 %d 증가합니다." % BONUS,
		"◆", Color("#aebed0"), Rarity.COMMON
	)

func apply_to(player: Player) -> void:
	player.defense += BONUS
