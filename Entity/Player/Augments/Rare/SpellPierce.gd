extends PlayerAugment

const BONUS := 15

func _init() -> void:
	super("마력 침투", "마법 관통력이 %d 증가합니다." % BONUS, "◆", Color("#cab3ff"), Rarity.RARE)

func apply_to(player: Player) -> void:
	player.magic_penetration += BONUS
