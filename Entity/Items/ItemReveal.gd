extends RefCounted

const EFFECTS := [
	preload("res://UI/Augments/Effects/CommonPixelReveal.tscn"),
	preload("res://UI/Augments/Effects/RarePixelReveal.tscn"),
	preload("res://UI/Augments/Effects/UniquePixelReveal.tscn"),
	preload("res://UI/Augments/Effects/LegendaryPixelReveal.tscn"),
]

static func play(parent: Node, position: Vector2, rarity: int, size: float = 1.0) -> void:
	var effect := EFFECTS[clampi(rarity, 0, EFFECTS.size() - 1)].instantiate() as CPUParticles2D
	parent.add_child(effect)
	effect.global_position = position
	effect.scale = Vector2.ONE * size
	effect.z_index = 10
	effect.finished.connect(effect.queue_free)
	effect.restart()
