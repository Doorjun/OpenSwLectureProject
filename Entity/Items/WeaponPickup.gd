extends Node2D

const ItemData = preload("res://Entity/Items/WeaponItemData.gd")
const Reveal = preload("res://Entity/Items/ItemReveal.gd")

var flying := false

const PICKUP_RANGE := 42.0

@export var item: ItemData

@onready var icon: Sprite2D = $Icon
@onready var prompt: Label = $Prompt

func _ready() -> void:
	if item == null:
		queue_free()
		return
	icon.texture = item.icon
	prompt.text = "[E] [%s] %s" % [ItemData.RARITY_LABELS[item.rarity], item.display_name]
	prompt.add_theme_color_override("font_color", ItemData.RARITY_COLORS[item.rarity])
	icon.self_modulate = ItemData.RARITY_COLORS[item.rarity]
	add_to_group("weapon_pickups")
	_reveal_on_spawn.call_deferred()

func interact(player: Player) -> bool:
	if flying:
		return false
	return player._equip_pickup(self)

func show_prompt(enabled: bool) -> void:
	prompt.visible = enabled and not flying
	icon.modulate = Color.WHITE if enabled else Color("#e0d9c9")

func _reveal_on_spawn() -> void:
	if not flying and not is_queued_for_deletion():
		Reveal.play(self, icon.global_position, item.rarity, 0.65)

## The root stays at the landing point; only the visual follows the airborne arc.
func toss_from(origin: Vector2) -> void:
	flying = true
	prompt.hide()
	var landing := icon.position
	var start := to_local(origin)
	icon.position = start
	icon.scale = Vector2.ONE * 0.35
	var tween := create_tween()
	tween.tween_method(func(progress: float):
		icon.position = start.lerp(landing, progress) + Vector2(0, -sin(progress * PI) * 30.0)
		icon.rotation = progress * TAU * 2.0
		icon.scale = Vector2.ONE * lerpf(0.35, 0.75, minf(progress * 3.0, 1.0))
	, 0.0, 1.0, 0.65)
	tween.tween_callback(func():
		flying = false
		icon.position = landing
		icon.rotation = 0.0
		Reveal.play(self, icon.global_position, item.rarity, 0.65)
	)
	tween.tween_property(icon, "scale", Vector2(0.85, 0.6), 0.07)
	tween.tween_property(icon, "scale", Vector2.ONE * 0.75, 0.12)
