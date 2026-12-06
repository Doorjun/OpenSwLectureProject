extends PlayerAugment

func _init() -> void:
	super(
		"연쇄 사격",
		"투사체가 적을 관통할 때마다 해당 투사체의 다음 타격 피해가 20% 증가합니다. 최대 3중첩입니다.",
		"»", Color("#a8dfff"), Rarity.UNIQUE, false
	)

func apply_to(player: Player) -> void:
	player.chain_shot_enabled = true
