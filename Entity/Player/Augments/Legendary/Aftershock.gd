extends PlayerAugment

func _init() -> void:
	super(
		"여진",
		"근접 공격 한 번으로 적 둘 이상에게 피해를 주면 0.25초 뒤 같은 범위에 원래 피해의 50%를 주는 충격파가 발생합니다.",
		"✦", Color("#ffd080"), Rarity.LEGENDARY, false
	)

func apply_to(player: Player) -> void:
	player.echo_strike_enabled = true
