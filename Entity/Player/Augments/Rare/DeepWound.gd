extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"깊은 상처",
		"출혈의 최대 중첩이 1 증가합니다. 치명타로 피해를 주면 6초간 출혈을 겁니다. 이 출혈은 0.5초마다 힘의 20%만큼 물리 피해를 줍니다.",
		"✶", Color("#ffc1a9"), Rarity.RARE, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.DEEP_WOUND)
