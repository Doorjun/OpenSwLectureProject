extends PlayerAugment

const BONUS := 6

func _init() -> void:
	super(
		"마력 응축",
		"마법 공격력이 %d 증가합니다." % BONUS,
		"✧", Color("#b9a4ff"), Rarity.RARE
	)

func apply_to(player: Player) -> void:
	player.magic_power += BONUS
