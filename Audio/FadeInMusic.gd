extends AudioStreamPlayer

@export_range(0.0, 10.0, 0.1) var fade_in_duration: float = 2.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var target_volume := volume_linear
	if fade_in_duration <= 0.0:
		play()
		return

	volume_linear = 0.0
	play()
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(
		self, "volume_linear", target_volume, fade_in_duration
	)
