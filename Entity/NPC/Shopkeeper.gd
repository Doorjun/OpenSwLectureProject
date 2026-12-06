extends "res://Entity/Items/WeaponPickup.gd"

const Augments = preload("res://Entity/Player/Augments/AugmentCatalog.gd")
const Weapons = preload("res://Entity/Items/WeaponItemCatalog.gd")
const ShopWindow = preload("res://UI/Shop/ShopWindow.gd")

## Weapon prices: common, rare, unique and legendary, in gold.
@export var prices: Array[int] = [20, 45, 90, 160]
## Augments cost approximately half as much as weapons of the same rarity.
@export var augment_prices: Array[int] = [10, 22, 45, 80]
@export_range(4, 7) var minimum_stock := 4
@export_range(4, 7) var maximum_stock := 7

var stock: Array[Dictionary] = []
var shop_window: CanvasLayer
var _animation_time := 0.0
var _stock_generated := false

func _ready() -> void:
	prompt.text = "[E] 상인과 거래"
	add_to_group("weapon_pickups")
	add_to_group("shopkeepers")

func _process(delta: float) -> void:
	_animation_time += delta
	icon.frame = int(_animation_time * 6.0) % 4

func interact(player: Player) -> bool:
	if get_tree().paused or player.current_state == Entity.State.DEAD:
		return false
	if global_position.distance_squared_to(player.global_position) > PICKUP_RANGE * PICKUP_RANGE:
		return false
	if is_instance_valid(shop_window):
		return false
	if not _stock_generated:
		_generate_stock(player)
	shop_window = ShopWindow.new()
	add_child(shop_window)
	shop_window.open(self, player)
	return true

func _generate_stock(player: Player) -> void:
	_stock_generated = true
	var count := randi_range(clampi(minimum_stock, 4, 7), clampi(maxi(minimum_stock, maximum_stock), 4, 7))
	var weapon_count := randi_range(1, mini(2, floori((count - 1) / 2.0)))
	for weapon in Weapons.draw_choices(weapon_count):
		_add_stock("weapon", weapon, weapon.rarity)
	for augment in Augments.draw(count - stock.size(), null, player.acquired_once):
		_add_stock("augment", augment, augment.rarity)
	stock.shuffle()

func _add_stock(kind: String, product: Variant, rarity: int) -> void:
	var tiers: Array[int] = augment_prices if kind == "augment" else prices
	var defaults: Array = [10, 22, 45, 80] if kind == "augment" else [20, 45, 90, 160]
	var price: int = defaults[rarity] if tiers.size() != 4 else tiers[rarity]
	stock.append({"kind": kind, "product": product, "rarity": rarity, "price": maxi(1, price), "sold": false})

func unavailable(entry: Dictionary, player: Player) -> bool:
	return entry.sold or (entry.kind == "augment" and not entry.product.repeatable and player.acquired_once.has(entry.product.get_script()))

func purchase(index: int, player: Player) -> String:
	if index < 0 or index >= stock.size() or not is_instance_valid(player):
		return "구매할 수 없는 상품입니다."
	if player.current_state == Entity.State.DEAD or global_position.distance_squared_to(player.global_position) > PICKUP_RANGE * PICKUP_RANGE:
		return "상인 가까이에서 거래해 주세요."
	var entry := stock[index]
	if unavailable(entry, player):
		return "이미 판매되었거나 획득한 상품입니다."
	if player.gold < entry.price:
		return "골드가 부족합니다."
	if entry.kind == "weapon":
		var pickup := Weapons.spawn(entry.product, player.global_position, player.get_parent() as Node2D)
		if not pickup.interact(player):
			pickup.queue_free()
			return "무기를 장착할 수 없습니다."
	else:
		entry.product.apply_to(player)
		if not entry.product.repeatable:
			player.acquired_once[entry.product.get_script()] = true
	player.spend_gold(entry.price)
	entry.sold = true
	return "구매했습니다. 무기는 바로 장착되고 증강은 즉시 적용됩니다."

static func spawn_near(player: Player) -> Node2D:
	var npc := load("res://Entity/NPC/Shopkeeper.tscn").instantiate() as Node2D
	npc.position = player.get_parent().to_local(Weapons._find_drop_position(player))
	player.get_parent().add_child(npc)
	return npc
