extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"축적 독소",
		"독의 최대 중첩이 2 증가합니다. 재적용하면 중첩이 1 늘고 지속 시간이 갱신됩니다. 틱 피해와 발동 간격은 적용된 독을 따릅니다.",
		"◆", Color("#bcf2a1"), Rarity.RARE, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.TOXIN)
