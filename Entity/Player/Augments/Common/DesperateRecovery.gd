extends PlayerAugment

func _init() -> void:
	super(
		"절박한 회복",
		"체력이 35% 이하일 때 스태미나 회복 속도가 30% 증가합니다.",
		"+", Color("#a7df9a"), Rarity.COMMON, false
	)

func apply_to(player: Player) -> void:
	player.desperate_recovery_enabled = true
