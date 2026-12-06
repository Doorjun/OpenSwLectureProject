extends PlayerAugment

const BONUS := 25

func _init() -> void:
	super("활력", "최대 체력과 현재 체력이 각각 %d 증가합니다." % BONUS, "♥", Color("#ff9d91"), Rarity.COMMON)

func apply_to(player: Player) -> void:
	player.max_health += BONUS
	player.health += BONUS
