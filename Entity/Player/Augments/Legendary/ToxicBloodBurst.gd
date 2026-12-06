extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"독혈 폭발",
		"독과 출혈이 모두 최대 중첩인 적을 직접 타격하면 두 효과를 소모해 남은 지속 피해의 70%를 즉시 줍니다. 독은 마법, 출혈은 물리 피해로 계산합니다.",
		"✸", Color("#ffd19c"), Rarity.LEGENDARY, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.BURST)
