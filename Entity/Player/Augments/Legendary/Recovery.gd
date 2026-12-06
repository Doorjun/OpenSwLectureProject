extends PlayerAugment

const BONUS_PERCENT := 25

func _init() -> void:
	super("회복", "스태미나 회복 속도가 %d%% 증가합니다." % BONUS_PERCENT, "+", Color("#a7df9a"), Rarity.LEGENDARY)

func apply_to(player: Player) -> void:
	player.stamina_regen *= 1.0 + BONUS_PERCENT / 100.0
