extends Resource

@export_range(0.1, 60.0, 0.1, "or_greater", "suffix:s") var duration: float = 5.0
@export_range(0.1, 10.0, 0.1, "or_greater", "suffix:s") var tick_interval: float = 1.0
@export_range(1, 20, 1, "or_greater") var max_stacks: int = 1

func get_tick_damage() -> int:
	return 0

func get_display_name() -> String:
	return resource_name

func get_display_color() -> Color:
	return Color.WHITE

func get_particle_scene() -> PackedScene:
	return null

func play_particles(target: Entity) -> void:
	var scene := get_particle_scene()
	if scene != null:
		ParticleManager.play(scene, target.body_sprite.global_position, 0.0, target.get_parent())

func apply_tick(_target: Entity, _damage: int) -> void:
	push_error("StatusEffect subclasses must implement apply_tick().")
