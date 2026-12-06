@tool
extends Node2D

@export var enemy_scene: PackedScene
@export var is_boss: bool = false

func _ready() -> void:
	$Preview.visible = Engine.is_editor_hint()
