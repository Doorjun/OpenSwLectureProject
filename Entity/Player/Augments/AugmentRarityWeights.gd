extends Resource

## Relative weights. A zero weight excludes that rarity from the draw.
@export_range(0.0, 100.0, 0.1) var common: float = 50.0
@export_range(0.0, 100.0, 0.1) var rare: float = 30.0
@export_range(0.0, 100.0, 0.1) var unique: float = 15.0
@export_range(0.0, 100.0, 0.1) var legendary: float = 5.0

func get_weights() -> PackedFloat32Array:
	return PackedFloat32Array([
		maxf(common, 0.0), maxf(rare, 0.0), maxf(unique, 0.0), maxf(legendary, 0.0),
	])
