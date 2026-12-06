extends PlayerAugment

const BONUS := 5

func _init() -> void:
	super("힘", "힘이 %d 증가합니다." % BONUS, "✦", Color("#f8ca84"), Rarity.COMMON)

func apply_to(player: Player) -> void:
	player.strength += BONUS
