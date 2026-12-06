extends PlayerAugment

const BONUS_PERCENT := 15

func _init() -> void:
	super("민첩", "이동 속도가 %d%% 증가합니다." % BONUS_PERCENT, "»", Color("#8de0d9"), Rarity.UNIQUE)

func apply_to(player: Player) -> void:
	player.move_speed *= 1.0 + BONUS_PERCENT / 100.0
