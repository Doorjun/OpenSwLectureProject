extends CanvasLayer

signal weapon_selected(item: Resource)

const REVEAL_EFFECTS := [
	preload("res://UI/Augments/Effects/CommonPixelReveal.tscn"),
	preload("res://UI/Augments/Effects/RarePixelReveal.tscn"),
	preload("res://UI/Augments/Effects/UniquePixelReveal.tscn"),
	preload("res://UI/Augments/Effects/LegendaryPixelReveal.tscn"),
]

const Catalog = preload("res://Entity/Items/WeaponItemCatalog.gd")

@onready var cards: HBoxContainer = $Overlay/Center/Content/Cards

var offered_player: Player
var _owns_pause := false
var _selected := false

func _ready() -> void:
	for card in cards.get_children():
		card.pressed.connect(_select.bind(card))

func open(player: Player, choices: Array) -> bool:
	if get_tree().paused or choices.size() != cards.get_child_count():
		return false
	offered_player = player
	for index in range(choices.size()):
		cards.get_child(index).show_weapon(choices[index])
	_owns_pause = true
	get_tree().paused = true
	$Overlay.show()
	cards.get_child(0).grab_focus()
	_play_reveals()
	return true

func _input(event: InputEvent) -> void:
	if _owns_pause and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()

func _select(card: Button) -> void:
	if _selected or not is_instance_valid(offered_player):
		return
	if offered_player.current_state == Entity.State.DEAD:
		return
	var pickup := Catalog.spawn(card.weapon_item, offered_player.global_position, offered_player.get_parent() as Node2D)
	if not pickup.interact(offered_player):
		pickup.queue_free()
		return
	_selected = true
	weapon_selected.emit(card.weapon_item)
	get_tree().paused = false
	_owns_pause = false
	queue_free()

func _exit_tree() -> void:
	if _owns_pause:
		get_tree().paused = false

func _play_reveals() -> void:
	await get_tree().process_frame
	if _selected:
		return
	var reveal_layer := Node2D.new()
	$Overlay.add_child(reveal_layer)
	for card in cards.get_children():
		var origin: Vector2 = card.symbol.get_global_rect().get_center()
		ParticleManager.play(REVEAL_EFFECTS[card.weapon_item.rarity], origin, 0.0, reveal_layer)
