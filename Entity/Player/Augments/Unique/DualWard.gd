extends PlayerAugment

const DEFENSE_BONUS := 16
const FLAT_BONUS := 2

func _init() -> void:
	super(
		"이중 방벽",
		"물리·마법 방어력이 각각 %d, 고정 방어력이 %d 증가합니다." % [DEFENSE_BONUS, FLAT_BONUS],
		"▣", Color("#a9d4ff"), Rarity.UNIQUE
	)

func apply_to(player: Player) -> void:
	player.defense += DEFENSE_BONUS
	player.magic_defense += DEFENSE_BONUS
	player.flat_defense += FLAT_BONUS
