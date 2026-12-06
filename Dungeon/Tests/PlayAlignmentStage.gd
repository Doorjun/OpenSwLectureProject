extends Node2D

@export_enum("A: Straight", "B: Corner", "C: Three Rooms") var example: int = 0
const STAGES := ["TestAStraight", "TestBCorner", "TestCThreeRooms"]

func _ready() -> void:
	var stage: Node2D = load("res://Dungeon/Tests/Generated/%s.tscn" % STAGES[example]).instantiate()
	add_child(stage)
	for module in stage.get_children():
		for layer in module.tile_layers(): layer.update_internals()
	var player := preload("res://Entity/Player/Player.tscn").instantiate()
	player.position = stage.get_node("Room_00/PlayerSpawn").position
	stage.add_child(player)
