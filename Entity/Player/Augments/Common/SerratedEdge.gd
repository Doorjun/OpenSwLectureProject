extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"톱니날",
		"공격으로 피해를 주면 25% 확률로 6초간 출혈을 겁니다. 출혈은 0.5초마다 힘의 10%만큼 물리 피해를 줍니다.",
		"✦", Color("#ffa395"), Rarity.COMMON, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.SERRATED)
