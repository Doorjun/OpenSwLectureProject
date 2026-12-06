extends Node2D

signal travel_requested

const OPEN_TEXTURE := preload("res://asset/AI_Generated_Effect/DimensionPortalOpen.png")
const IDLE_TEXTURE := preload("res://asset/AI_Generated_Effect/DimensionPortalIdle.png")
const FRAME_SIZE := 64
const INTERACTION_RADIUS := 48.0
const INTERACTION_HINT := "[E] 다음 스테이지"

var traveler: Player
var _sprite := AnimatedSprite2D.new()
var _prompt := Label.new()


func _ready() -> void:
	var frames := SpriteFrames.new()
	_add_animation(frames, &"open", OPEN_TEXTURE, 16, false)
	_add_animation(frames, &"idle", IDLE_TEXTURE, 32, true)
	_sprite.sprite_frames = frames
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.position.y = -24.0
	_sprite.scale = Vector2.ONE * 1.5
	add_child(_sprite)
	_sprite.animation_finished.connect(func(): _sprite.play(&"idle"))
	_sprite.play(&"open")

	_prompt.text = INTERACTION_HINT
	_prompt.position = Vector2(-108, -84)
	_prompt.size.x = 216.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_constant_override(&"outline_size", 6)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.z_index = 1
	_prompt.hide()
	add_child(_prompt)


func _process(_delta: float) -> void:
	_prompt.visible = _can_travel()
	if not _prompt.visible:
		_prompt.text = INTERACTION_HINT


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pickup_item") and _can_travel():
		get_viewport().set_input_as_handled()
		travel_requested.emit()


func show_travel_error() -> void:
	_prompt.text = "이동 실패 · [E] 다시 시도"


func _can_travel() -> bool:
	return _sprite.animation == &"idle" and is_instance_valid(traveler) \
		and traveler.current_state != Entity.State.DEAD \
		and global_position.distance_squared_to(traveler.global_position) <= INTERACTION_RADIUS ** 2


func _add_animation(frames: SpriteFrames, animation: StringName, sheet: Texture2D, count: int, loop: bool) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, 24.0)
	frames.set_animation_loop(animation, loop)
	var columns := sheet.get_width() / FRAME_SIZE
	for index in range(count):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2((index % columns) * FRAME_SIZE, (index / columns) * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
		frames.add_frame(animation, frame)
