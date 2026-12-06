extends PlayerAugment

const BONUS := 3

func _init() -> void:
	super(
		"벼린 날",
		"고정 공격력이 %d 증가합니다." % BONUS,
		"✦", Color("#ffd19a"), Rarity.COMMON
	)

func apply_to(player: Player) -> void:
	player.flat_attack += BONUS
