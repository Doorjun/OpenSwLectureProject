extends PlayerAugment

const CHANCE_BONUS := 10

func _init() -> void:
	super("정밀 타격", "치명타 확률이 %d%%p 증가합니다." % CHANCE_BONUS, "✦", Color("#ffaca0"), Rarity.RARE)

func apply_to(player: Player) -> void:
	player.critical_chance = minf(player.critical_chance + CHANCE_BONUS, 100.0)
