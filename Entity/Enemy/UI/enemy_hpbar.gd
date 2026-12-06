extends Node2D

@onready var health_bar: ProgressBar = $HealthBar

@export var target: Entity

func set_hpbar(value:Entity):
	target = value

func _process(_delta: float) -> void:
	if target == null:
		return
	health_bar.max_value = owner.max_health
	health_bar.value = clampi(owner.health, 0, owner.max_health)
