extends PlayerAugment

func _init() -> void:
	super(
		"피의 저축",
		"치유에 쓰고 남은 생명력 흡수를 보호막으로 전환합니다. 최대 체력의 7.5%까지 쌓입니다.",
		"♥", Color("#ffaaa4"), Rarity.UNIQUE, false
	)

func apply_to(player: Player) -> void:
	player.life_steal_shield_ratio = 0.075
