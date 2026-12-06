class_name HitEffect
extends AnimatedSprite2D

@export var hit_sound: AudioStream
@export var directional: bool = false
## Angle of the sprite's impact axis before rotation.
@export var sprite_angle: float = 0.0


func _ready() -> void:
	animation_finished.connect(queue_free)
	AudioManager.play_sfx(hit_sound, -14.0, 0.08)


func face_hit_direction(direction: Vector2) -> void:
	if directional and not direction.is_zero_approx():
		global_rotation = direction.angle() - sprite_angle
