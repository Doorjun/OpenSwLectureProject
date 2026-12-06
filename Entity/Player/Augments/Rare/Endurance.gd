extends PlayerAugment

const BONUS := 1

func _init() -> void:
	super("지구력", "최대 스태미나와 현재 스태미나가 각각 %d 증가합니다." % BONUS, "◆", Color("#b6b6ff"), Rarity.RARE)

func apply_to(player: Player) -> void:
	player.max_stamina += BONUS
	player.cur_stamina += BONUS
