extends CanvasLayer

const DungeonManager = preload("res://Dungeon/Generation/DungeonManager.gd")
const AugmentCatalog = preload("res://Entity/Player/Augments/AugmentCatalog.gd")
const AugmentCard = preload("res://UI/Augments/AugmentCard.gd")
const RarityWeights = preload("res://Entity/Player/Augments/AugmentRarityWeights.gd")
const REVEAL_EFFECTS := {
	PlayerAugment.Rarity.COMMON: [preload("res://UI/Augments/Effects/CommonPixelReveal.tscn")],
	PlayerAugment.Rarity.RARE: [preload("res://UI/Augments/Effects/RarePixelReveal.tscn")],
	PlayerAugment.Rarity.UNIQUE: [preload("res://UI/Augments/Effects/UniquePixelReveal.tscn")],
	PlayerAugment.Rarity.LEGENDARY: [preload("res://UI/Augments/Effects/LegendaryPixelReveal.tscn")],
}

@export var rarity_weights: RarityWeights = AugmentCatalog.DEFAULT_RARITY_WEIGHTS

@onready var dungeon := get_parent() as DungeonManager
@onready var overlay: Control = $Overlay
@onready var cards: HBoxContainer = $Overlay/Center/Content/Cards
@onready var heading: Label = $Overlay/Center/Content/Heading

var offered_player: Player
var reveal_layer: Node2D
var _level_player: Player
var _pending_level_rewards := 0
var _level_reward_open := false

func _ready() -> void:
	dungeon.dungeon_generated.connect(_on_dungeon_generated)
	var pause_menu := dungeon.get_node_or_null("PauseMenuUI") as PauseMenuUI
	if pause_menu != null:
		pause_menu.resumed.connect(_try_open_level_reward)
	for card: AugmentCard in cards.get_children():
		card.pressed.connect(_select.bind(card))

func _on_dungeon_generated(_seed: int) -> void:
	var next_player := dungeon.player as Player
	if next_player == _level_player:
		return
	if is_instance_valid(_level_player):
		_level_player.levels_gained.disconnect(_on_levels_gained)
	if overlay.visible:
		_close()
	_pending_level_rewards = 0
	_level_player = next_player
	if _level_player != null:
		_level_player.levels_gained.connect(_on_levels_gained)

func _on_levels_gained(count: int) -> void:
	_pending_level_rewards += count
	_try_open_level_reward.call_deferred()

func _try_open_level_reward() -> void:
	if _pending_level_rewards > 0:
		_open_offer(true)

func _open() -> void:
	_open_offer(_pending_level_rewards > 0)

func _open_offer(level_reward: bool) -> void:
	if overlay.visible or get_tree().paused:
		return
	var player := dungeon.player as Player
	if not is_instance_valid(player) or player.current_state == Entity.State.DEAD:
		return

	var augments := AugmentCatalog.draw(cards.get_child_count(), rarity_weights, player.acquired_once)
	if augments.size() < cards.get_child_count():
		push_warning("Enable enough augment rarities to offer three choices.")
		return
	offered_player = player
	_level_reward_open = level_reward
	heading.text = "레벨업 · 증강 선택" if level_reward else "증강 선택"
	for index in range(augments.size()):
		var card := cards.get_child(index) as AugmentCard
		card.show_augment(augments[index])
	get_tree().paused = true
	overlay.show()
	(cards.get_child(0) as Button).grab_focus()
	reveal_layer = Node2D.new()
	overlay.add_child(reveal_layer)
	_play_reveal_effects(reveal_layer)

func _play_reveal_effects(layer_for_offer: Node2D) -> void:
	# Let the containers lay out the freshly displayed cards before positioning the bursts.
	await get_tree().process_frame
	if not is_instance_valid(layer_for_offer) or layer_for_offer != reveal_layer:
		return
	for card: AugmentCard in cards.get_children():
		var origin := card.symbol.get_global_rect().get_center()
		for effect: PackedScene in REVEAL_EFFECTS[card.augment.rarity]:
			ParticleManager.play(effect, origin, 0.0, layer_for_offer)

func _input(event: InputEvent) -> void:
	if overlay.visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if not _level_reward_open:
			_close()
			_try_open_level_reward()

func _select(card: AugmentCard) -> void:
	if not overlay.visible:
		return
	if is_instance_valid(offered_player) and offered_player == dungeon.player:
		if apply_augment(card.augment) and _level_reward_open:
			_pending_level_rewards -= 1
	_close()
	_try_open_level_reward()

func apply_augment(augment: PlayerAugment) -> bool:
	var player := dungeon.player as Player
	if not is_instance_valid(player) or player.current_state == Entity.State.DEAD:
		return false
	if not augment.repeatable and player.acquired_once.has(augment.get_script()):
		return false
	augment.apply_to(player)
	if not augment.repeatable:
		player.acquired_once[augment.get_script()] = true
	return true

func _close() -> void:
	overlay.hide()
	reveal_layer.queue_free()
	reveal_layer = null
	offered_player = null
	_level_reward_open = false
	get_tree().paused = false
