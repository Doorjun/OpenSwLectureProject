extends Node2D

const LINE_SHEET := preload("res://asset/AI_Generated_Effect/CrimsonLineSlash.png")
const RIFT_SHEET := preload("res://asset/AI_Generated_Effect/LinearSpatialRift.png")
const TRAVEL_SHEET := preload("res://asset/AI_Generated_Effect/CrimsonProjectileTravel.png")
const SPAWN_SHEET := preload("res://asset/AI_Generated_Effect/CrimsonProjectileSpawn.png")
const IMPACT_SHEET := preload("res://asset/AI_Generated_Effect/CrimsonProjectileImpact.png")

const RIFT_DURATION := 12.0
const RIFT_RADIUS := 13.0

var start: Vector2
var finish: Vector2
var source: Entity
var _age := 0.0
var _tick_left := 0.0

static func sprite(sheet: Texture2D, count: int, fps: float, loop: bool, first: int = 0, frame_size: int = 64) -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", fps)
	frames.set_animation_loop(&"default", loop)
	var columns := sheet.get_width() / frame_size
	for index in range(first, first + count):
		var tile := AtlasTexture.new()
		tile.atlas = sheet
		tile.region = Rect2(index % columns * frame_size, index / columns * frame_size, frame_size, frame_size)
		frames.add_frame(&"default", tile)
	var visual := AnimatedSprite2D.new()
	visual.sprite_frames = frames
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var glow := CanvasItemMaterial.new()
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	visual.material = glow
	visual.play()
	return visual

static func burst(parent: Node2D, sheet: Texture2D, count: int, at: Vector2, angle: float, size: Vector2 = Vector2.ONE) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var visual := sprite(sheet, count, 26.0, false)
	parent.add_child(visual)
	visual.global_position = at
	visual.global_rotation = angle
	visual.scale = size
	visual.animation_finished.connect(visual.queue_free)

func _ready() -> void:
	add_to_group(&"demon_boss_rifts")
	z_index = -1
	var visual := sprite(RIFT_SHEET, 5, 16.0, true, 2)
	add_child(visual)
	visual.global_position = (start + finish) * 0.5
	visual.global_rotation = start.direction_to(finish).angle()
	visual.scale = Vector2(start.distance_to(finish) / 60.0, 1.2)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= RIFT_DURATION or not is_instance_valid(source) or source.current_state == Entity.State.DEAD:
		queue_free()
		return
	modulate.a = minf(1.0, (RIFT_DURATION - _age) / 0.45)
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	for node in get_tree().get_nodes_in_group(&"player"):
		var player := node as Entity
		if player == null or player.current_state == Entity.State.DEAD:
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(player.global_position, start, finish)
		if player.global_position.distance_squared_to(nearest) <= RIFT_RADIUS ** 2:
			var ray := PhysicsRayQueryParameters2D.create(nearest, player.global_position, 1, [source.get_rid(), player.get_rid()])
			if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			_tick_left = 0.7
			player.take_damage(maxi(1, roundi(source.magic_power * 0.45)), null, Vector2.ZERO, Entity.DamageType.MAGIC, source.magic_penetration, source)
