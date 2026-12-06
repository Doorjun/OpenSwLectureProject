extends PlayerAugment

const POWER_BONUS := 12
const FLAT_BONUS := 6
const DEFENSE_PENALTY := 15

func _init() -> void:
	super(
		"무모한 힘",
		"힘과 마법 공격력이 각각 %d, 고정 공격력이 %d 증가합니다. 물리·마법 방어력은 각각 최대 %d 감소합니다." % [POWER_BONUS, FLAT_BONUS, DEFENSE_PENALTY],
		"✹", Color("#ffa58b"), Rarity.LEGENDARY
	)

func apply_to(player: Player) -> void:
	player.strength += POWER_BONUS
	player.magic_power += POWER_BONUS
	player.flat_attack += FLAT_BONUS
	player.defense = maxi(0, player.defense - DEFENSE_PENALTY)
	player.magic_defense = maxi(0, player.magic_defense - DEFENSE_PENALTY)
