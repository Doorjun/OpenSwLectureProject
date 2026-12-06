extends Node2D

@onready var badges: HBoxContainer = $Badges

var _labels: Dictionary[Script, Label] = {}

func _ready() -> void:
	badges.resized.connect(_center_badges)

func show_status(kind: Script, title: String, color: Color, stacks: int) -> void:
	var label := _labels.get(kind) as Label
	if label == null:
		label = Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 19)
		label.add_theme_color_override("font_outline_color", Color("#171020"))
		label.add_theme_constant_override("outline_size", 5)
		badges.add_child(label)
		_labels[kind] = label
	label.text = "%s ×%d" % [title, stacks]
	label.add_theme_color_override("font_color", color)
	badges.reset_size()

func remove_status(kind: Script) -> void:
	var label := _labels.get(kind) as Label
	if label == null:
		return
	_labels.erase(kind)
	badges.remove_child(label)
	label.queue_free()
	badges.reset_size()

func clear_statuses() -> void:
	for kind in _labels.keys():
		remove_status(kind)

func _center_badges() -> void:
	badges.position.x = -badges.size.x * 0.5
