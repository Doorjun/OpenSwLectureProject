extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"맹독 도포",
		"공격으로 피해를 주면 25% 확률로 10초간 독을 겁니다. 독은 1초마다 마법 공격력의 10%만큼 마법 피해를 줍니다.",
		"●", Color("#b6ed78"), Rarity.COMMON, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.VENOM)
