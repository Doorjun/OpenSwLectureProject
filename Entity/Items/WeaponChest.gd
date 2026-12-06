extends "res://Entity/Items/WeaponPickup.gd"

const Catalog = preload("res://Entity/Items/WeaponItemCatalog.gd")
const RarityWeights = preload("res://Entity/Player/Augments/AugmentRarityWeights.gd")

## Uses the same default rarity weights as augment selection.
@export var rarity_weights: RarityWeights = Catalog.DEFAULT_RARITY_WEIGHTS

var opened := false

func _ready() -> void:
	prompt.text = "[E] 무기 상자 열기"
	add_to_group("weapon_pickups")
	add_to_group("weapon_chests")

func interact(player: Player) -> bool:
	if opened or player.current_state == player.State.DEAD:
		return false
	var reward := Catalog.draw(rarity_weights)
	if reward == null:
		return false
	opened = true
	remove_from_group("weapon_pickups")
	icon.region_rect = Rect2(32, 0, 32, 32)
	icon.self_modulate = ItemData.RARITY_COLORS[reward.rarity]
	prompt.hide()
	var pickup := Catalog.spawn(reward, global_position + Vector2(0, 24), get_parent() as Node2D)
	pickup.toss_from(global_position + Vector2(0, -10))
	player._update_pickup_prompt()
	return true

func show_prompt(enabled: bool) -> void:
	prompt.visible = enabled and not opened
	icon.modulate = Color.WHITE if enabled else Color("#e0d9c9")
