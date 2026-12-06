extends PlayerAugment

func _init() -> void:
	super(
		"흡혈의 날",
		"생명력 흡수가 2.5%p 증가합니다.",
		"♥", Color("#ff9d91"), Rarity.COMMON
	)

func apply_to(player: Player) -> void:
	player.life_steal = minf(player.life_steal + 2.5, 100.0)
