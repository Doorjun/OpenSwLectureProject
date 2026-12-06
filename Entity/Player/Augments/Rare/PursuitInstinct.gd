extends PlayerAugment

func _init() -> void:
	super(
		"추격 본능",
		"대시 후 1.5초 이내 첫 공격의 생명력 흡수가 10%p 증가합니다.",
		"»", Color("#8de0d9"), Rarity.RARE, false
	)

func apply_to(player: Player) -> void:
	player.pursuit_enabled = true
