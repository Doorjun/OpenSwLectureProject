extends Node2D

const ItemData = preload("res://Entity/Items/WeaponItemData.gd")

var rarity := 0

func _ready() -> void:
	var tint: Color = ItemData.RARITY_COLORS[rarity]
	var height := 140.0 + rarity * 18.0
	var column := _particles(tint, 48 + rarity * 12, 0.48)
	column.position.y = -height
	column.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	column.emission_rect_extents = Vector2(9.0 + rarity * 3.0, 2.0)
	column.direction = Vector2.DOWN
	column.spread = 1.5
	column.initial_velocity_min = height / 0.42
	column.initial_velocity_max = height / 0.38
	column.explosiveness = 0.65
	column.scale_amount_min = 0.8
	column.scale_amount_max = 1.5
	# Thin white streaks take the rarity tint from the particle color ramp.
	var image := Image.create(3, 14, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	column.texture = ImageTexture.create_from_image(image)
	column.restart()
	var tween := create_tween()
	tween.tween_interval(0.36)
	tween.tween_callback(_impact.bind(tint))
	tween.tween_interval(1.0)
	tween.tween_callback(queue_free)

func _particles(tint: Color, count: int, duration: float) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.emitting = false
	particles.amount = count
	particles.lifetime = duration
	particles.one_shot = true
	particles.local_coords = true
	particles.gravity = Vector2.ZERO
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gradient := Gradient.new()
	gradient.set_color(0, tint.lightened(0.25))
	gradient.add_point(0.65, tint)
	gradient.set_color(gradient.get_point_count() - 1, Color(tint, 0.0))
	particles.color_ramp = gradient
	add_child(particles)
	return particles

func _impact(tint: Color) -> void:
	var sparks := _particles(tint, 16 + rarity * 6, 0.45)
	sparks.explosiveness = 1.0
	sparks.direction = Vector2.UP
	sparks.spread = 80.0
	sparks.initial_velocity_min = 24.0
	sparks.initial_velocity_max = 65.0 + rarity * 8.0
	sparks.gravity = Vector2(0, 95)
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 4.0
	sparks.restart()
