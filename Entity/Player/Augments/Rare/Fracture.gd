extends PlayerAugment

func _init() -> void:
	super(
		"균열",
		"같은 적에게 연속으로 피해를 주면 대상에 대한 물리·마법 관통력이 타격마다 4씩 증가합니다. 최대 5중첩이며 대상이 바뀌면 초기화됩니다.",
		"◆", Color("#b6b6ff"), Rarity.RARE, false
	)

func apply_to(player: Player) -> void:
	player.fracture_enabled = true
