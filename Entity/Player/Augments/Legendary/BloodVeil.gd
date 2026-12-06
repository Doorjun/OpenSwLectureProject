extends PlayerAugment

const StatusAugments = preload("res://Entity/Player/Augments/StatusAugments.gd")

func _init() -> void:
	super(
		"피의 장막",
		"내 출혈로 실제 깎은 체력의 15%를 회복합니다. 피의 저축이 있으면 초과 회복량이 보호막으로 전환됩니다.",
		"♥", Color("#ff9a9a"), Rarity.LEGENDARY, false
	)

func apply_to(player: Player) -> void:
	player.status_augments.enable(StatusAugments.Perk.VEIL)
