extends PlayerAugment

const BONUS := 1

func _init() -> void:
	super("꿰뚫는 투사체", "투사체 관통 횟수가 %d 증가합니다." % BONUS, "»", Color("#8de0d9"), Rarity.LEGENDARY)

func apply_to(player: Player) -> void:
	player.projectile_penetration += BONUS
