extends PlayerAugment

const BONUS := 15

func _init() -> void:
	super("갑옷 파쇄", "물리 관통력이 %d 증가합니다." % BONUS, "◆", Color("#f6bb85"), Rarity.RARE)

func apply_to(player: Player) -> void:
	player.physical_penetration += BONUS
