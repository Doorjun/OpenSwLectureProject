extends RefCounted

const ItemData = preload("res://Entity/Items/WeaponItemData.gd")
const Pickup = preload("res://Entity/Items/WeaponPickup.gd")
const PICKUP_SCENE = preload("res://Entity/Items/WeaponPickup.tscn")
const RarityWeights = preload("res://Entity/Player/Augments/AugmentRarityWeights.gd")
const DEFAULT_RARITY_WEIGHTS = preload("res://Entity/Player/Augments/DefaultRarityWeights.tres")
const ITEMS: Array[ItemData] = [
	preload("res://Entity/Items/Weapons/Greatsword.tres"),
	preload("res://Entity/Items/Weapons/Flame_Sword.tres"),
	preload("res://Entity/Items/Weapons/WoodBow.tres"),
	preload("res://Entity/Items/Weapons/Bone_Bow.tres"),
	preload("res://Entity/Items/Weapons/Spirit_Bow.tres"),
	preload("res://Entity/Items/Weapons/WoodHammer.tres"),
	preload("res://Entity/Items/Weapons/ThunderHammer.tres"),
	preload("res://Entity/Items/Weapons/WoodAxe.tres"),
	preload("res://Entity/Items/Weapons/Great_Axe.tres"),
	preload("res://Entity/Items/Weapons/Bone_Hammar.tres"),
	preload("res://Entity/Items/Weapons/Fists.tres"),
	preload("res://Entity/Items/Weapons/IronFist.tres"),
	preload("res://Entity/Items/Weapons/WoodDagger.tres"),
	preload("res://Entity/Items/Weapons/WoodSpear.tres"),
	preload("res://Entity/Items/Weapons/Lance.tres"),
	preload("res://Entity/Items/Weapons/Holy_Lance.tres"),
]

static var _random := RandomNumberGenerator.new()

static func draw(settings: RarityWeights = null, excluded: Array[ItemData] = []) -> ItemData:
	var by_rarity: Array[Array] = [[], [], [], []]
	for item in ITEMS:
		if item != null and item.weapon_scene != null and not excluded.has(item):
			by_rarity[item.rarity].append(item)
	var weights := (settings if settings != null else DEFAULT_RARITY_WEIGHTS).get_weights()
	for rarity in range(weights.size()):
		if by_rarity[rarity].is_empty():
			weights[rarity] = 0.0
	if weights.count(0.0) == weights.size():
		return null
	var rarity := _random.rand_weighted(weights)
	var candidates := by_rarity[rarity]
	return candidates[_random.randi_range(0, candidates.size() - 1)]

static func draw_choices(count: int = 3, settings: RarityWeights = null) -> Array[ItemData]:
	var choices: Array[ItemData] = []
	for index in range(count):
		var choice := draw(settings, choices)
		if choice == null:
			break
		choices.append(choice)
	return choices

static func get_item_for_scene(scene_path: String) -> ItemData:
	for item in ITEMS:
		if item.weapon_scene.resource_path == scene_path:
			return item
	return null

static func spawn(item: ItemData, world_position: Vector2, parent: Node2D) -> Pickup:
	var pickup := PICKUP_SCENE.instantiate() as Pickup
	pickup.item = item
	pickup.position = parent.to_local(world_position)
	parent.add_child(pickup)
	return pickup

static func spawn_random_near(player: Player) -> void:
	var item := draw()
	if item != null:
		spawn_near(item, player)

static func spawn_near(item: ItemData, player: Player) -> Pickup:
	return spawn(item, _find_drop_position(player), player.get_parent() as Node2D)

static func spawn_chest_near(player: Player) -> Node2D:
	var chest := load("res://Entity/Items/WeaponChest.tscn").instantiate() as Node2D
	chest.position = player.get_parent().to_local(_find_drop_position(player))
	player.get_parent().add_child(chest)
	return chest

static func _find_drop_position(player: Player) -> Vector2:
	var center := player.global_position
	for index in range(8):
		var offset := Vector2.from_angle(TAU * index / 8.0) * 32.0
		if player.test_move(player.global_transform, offset):
			continue
		var spot := center + offset
		var occupied := false
		for pickup: Pickup in player.get_tree().get_nodes_in_group("weapon_pickups"):
			if not pickup.is_queued_for_deletion() and pickup.global_position.distance_squared_to(spot) < 18.0 * 18.0:
				occupied = true
				break
		if not occupied:
			center = spot
			break
	return center

static func spawn_gold_chest_near(player: Player) -> Node2D:
	var chest := load("res://Entity/Items/GoldWeaponChest.tscn").instantiate() as Node2D
	chest.position = player.get_parent().to_local(_find_drop_position(player))
	player.get_parent().add_child(chest)
	return chest
