extends PlayerAugment

const DAMAGE_BONUS := 35

func _init() -> void:
	super("치명적인 일격", "치명타 피해가 %d%%p 증가합니다." % DAMAGE_BONUS, "✶", Color("#ffd080"), Rarity.UNIQUE)

func apply_to(player: Player) -> void:
	player.critical_damage += DAMAGE_BONUS
