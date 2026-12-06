extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"혈흔 추적",
		"대시 후 첫 공격으로 출혈 중인 적에게 피해를 주면 출혈을 상한 내에서 1중첩 추가하고 스태미나를 0.5 회복합니다. 기존 틱 피해와 발동 간격을 유지하고 지속 시간을 갱신합니다.",
		"»", Color("#ff9eab"), Rarity.UNIQUE, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.BLOOD_TRAIL)
