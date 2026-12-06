extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"전염",
		"내 독에 걸린 적이 죽으면 200px 안의 가장 가까운 적 최대 2명에게 독을 1중첩씩 옮깁니다. 기존 독의 중첩당 틱 피해, 발동 간격, 남은 지속 시간을 이어받습니다.",
		"◈", Color("#b4f8a0"), Rarity.UNIQUE, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.CONTAGION)
