extends AudioStreamPlayer

const BOSS_THEME := preload("res://Audio/Sources/Original/boss_theme.wav")

@onready var dungeon = get_parent()
var _boss_music: AudioStreamPlayer
var _fade: Tween
var _dungeon_volume: float
var _defeated_during_boss := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dungeon_volume = volume_linear
	volume_linear = 0.0
	play()

	_boss_music = AudioStreamPlayer.new()
	_boss_music.bus = bus
	_boss_music.stream = BOSS_THEME
	_boss_music.volume_linear = 0.0
	add_child(_boss_music)

	_crossfade(_dungeon_volume, 0.0, 2.0)
	dungeon.dungeon_generated.connect(_on_dungeon_generated)


func _on_dungeon_generated(_seed: int) -> void:
	if _defeated_during_boss or _boss_music.playing:
		_crossfade(_dungeon_volume, 0.0, 0.65)
	_defeated_during_boss = false
	if not dungeon.player.died.is_connected(_on_player_died):
		dungeon.player.died.connect(_on_player_died, CONNECT_ONE_SHOT)
	for room in dungeon.rooms:
		if room.has_signal(&"boss_encounter_started"):
			room.boss_encounter_started.connect(_on_boss_started)
			room.boss_encounter_ended.connect(_on_boss_ended)


func _on_boss_started() -> void:
	_boss_music.play()
	_crossfade(0.0, _dungeon_volume, 0.45)


func _on_boss_ended() -> void:
	if _boss_music.playing and not _defeated_during_boss:
		_crossfade(_dungeon_volume, 0.0, 0.85)


func _on_player_died() -> void:
	if _boss_music.playing:
		_defeated_during_boss = true
		_crossfade(0.0, 0.0, 0.65)


func _crossfade(dungeon_volume: float, boss_volume: float, duration: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_property(self, "volume_linear", dungeon_volume, duration)
	_fade.tween_property(_boss_music, "volume_linear", boss_volume, duration)
	if boss_volume == 0.0 and _boss_music.playing:
		_fade.chain().tween_callback(_boss_music.stop)
