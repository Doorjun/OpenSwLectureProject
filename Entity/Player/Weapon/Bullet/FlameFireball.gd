extends Bullet

func activate() -> void:
	super()
	$AnimatedSprite2D.frame = 0
	$AnimatedSprite2D.play("fly")

func deactivate() -> void:
	super()
	$AnimatedSprite2D.stop()
