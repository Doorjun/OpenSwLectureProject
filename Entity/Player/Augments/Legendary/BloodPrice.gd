extends PlayerAugment

func _init() -> void:
	super(
		"피의 대가",
		"공격할 때 현재 체력의 3%를 소모하고 해당 공격의 피해가 25%, 생명력 흡수가 12.5%p 증가합니다. 이 소모로는 사망하지 않습니다.",
		"✷", Color("#ffa49e"), Rarity.LEGENDARY, false
	)

func apply_to(player: Player) -> void:
	player.blood_price_enabled = true
