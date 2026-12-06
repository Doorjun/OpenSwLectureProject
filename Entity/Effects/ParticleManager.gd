extends Node2D

const MAX_IDLE_PER_SCENE := 16

# Active emitters belong to the scene that requested them. The autoload only
# retains idle emitters so scene changes automatically clear ongoing effects.
var _idle_by_scene: Dictionary[PackedScene, Array] = {}


## Plays a one-shot CPU or GPU particle scene at a world position. Pass a parent
## to use a specific canvas or when the effect is requested before scene setup.
func play(
	particle_scene: PackedScene,
	world_position: Vector2,
	world_rotation: float = 0.0,
	parent: Node = null
) -> void:
	if particle_scene == null:
		return
	var effect_parent := parent if parent != null else get_tree().current_scene
	if not is_instance_valid(effect_parent) or not effect_parent.is_inside_tree():
		return
	if effect_parent.is_queued_for_deletion():
		return

	var idle: Array = _idle_by_scene.get(particle_scene, [])
	var emitter: Variant = null
	if not idle.is_empty():
		emitter = idle.pop_back()
		emitter.reparent(effect_parent, false)
	else:
		emitter = particle_scene.instantiate()
		if not (emitter is GPUParticles2D or emitter is CPUParticles2D):
			push_warning("ParticleManager requires a GPUParticles2D or CPUParticles2D scene root.")
			emitter.free()
			return
		emitter.one_shot = true
		emitter.emitting = false
		emitter.finished.connect(_recycle.bind(emitter, particle_scene))
		effect_parent.add_child(emitter)

	emitter.global_position = world_position
	emitter.global_rotation = world_rotation
	emitter.show()
	emitter.restart()


func _recycle(emitter: Node2D, particle_scene: PackedScene) -> void:
	emitter.hide()
	var idle: Array = _idle_by_scene.get(particle_scene, [])
	if idle.size() >= MAX_IDLE_PER_SCENE:
		emitter.queue_free()
		return
	emitter.reparent(self, false)
	idle.append(emitter)
	_idle_by_scene[particle_scene] = idle
