extends "res://Entity/Items/WeaponChest.gd"

const SELECTION_SCENE = preload("res://UI/Weapons/WeaponSelection.tscn")

var _offering := false

func _ready() -> void:
	super()
	prompt.text = "[E] 황금 무기 상자 열기"

func interact(player: Player) -> bool:
	if opened or _offering or player.current_state == player.State.DEAD or get_tree().paused:
		return false
	var choices := Catalog.draw_choices(3, rarity_weights)
	if choices.size() != 3:
		return false
	var selection := SELECTION_SCENE.instantiate()
	add_child(selection)
	selection.weapon_selected.connect(_complete.bind(player))
	if not selection.open(player, choices):
		selection.queue_free()
		return false
	_offering = true
	return true

func _complete(_item: Resource, player: Player) -> void:
	opened = true
	_offering = false
	remove_from_group("weapon_pickups")
	icon.region_rect = Rect2(32, 0, 32, 32)
	prompt.hide()
	player._update_pickup_prompt()
