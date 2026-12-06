extends Node2D

func setup(source: AnimatedSprite2D, lifetime: float, tint: Color) -> void:
	var snapshot := Sprite2D.new()
	snapshot.texture = source.sprite_frames.get_frame_texture(source.animation, source.frame)
	snapshot.transform = source.transform
	snapshot.centered = source.centered
	snapshot.offset = source.offset
	snapshot.flip_h = source.flip_h
	snapshot.flip_v = source.flip_v
	snapshot.texture_filter = source.texture_filter
	add_child(snapshot)
	modulate = tint

	# The snapshot stays in the world and fades independently of the player.
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, lifetime)
	fade.tween_callback(queue_free)
