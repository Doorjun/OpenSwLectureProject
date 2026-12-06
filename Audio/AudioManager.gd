extends Node

const MAX_SFX_PLAYERS := 16
const MAX_UI_PLAYERS := 4
const BUTTON_SOUND = preload("res://Audio/Sources/kenney_rpg-audio/Audio/metalClick.ogg")

var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var ui_players: Array[AudioStreamPlayer] = []
var _pitch_random := RandomNumberGenerator.new()


func _ready() -> void:
	# 배경음악
	music_player = AudioStreamPlayer.new()
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	music_player.bus = &"Music"
	add_child(music_player)
	var menu_mix := preload("res://Audio/MenuMusicMix.gd").new()
	menu_mix.name = "MenuMusicMix"
	add_child(menu_mix)

	# 효과음 풀
	for i in range(MAX_SFX_PLAYERS):
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		sfx_players.append(player)

	# UI 사운드 풀
	for i in range(MAX_UI_PLAYERS):
		var player := AudioStreamPlayer.new()
		player.bus = &"UI"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		ui_players.append(player)

	get_tree().node_added.connect(_connect_button_sound)


func _connect_button_sound(node: Node) -> void:
	var button := node as BaseButton
	if button != null and not button.pressed.is_connected(_play_button_sound):
		button.pressed.connect(_play_button_sound)


func _play_button_sound() -> void:
	play_ui(BUTTON_SOUND)


func play_sfx(sound: AudioStream, volume_db: float = -9.0, pitch_range: float = 0.06) -> void:
	_play_from_pool(sfx_players, sound, volume_db, pitch_range)


func play_ui(sound: AudioStream) -> void:
	_play_from_pool(ui_players, sound, -12.0, 0.0)


func _play_from_pool(
	players: Array[AudioStreamPlayer], sound: AudioStream, volume_db: float, pitch_range: float
) -> void:
	if sound == null:
		return

	for player in players:
		if not player.playing:
			player.stream = sound
			player.volume_db = volume_db
			player.pitch_scale = 1.0 + _pitch_random.randf_range(-pitch_range, pitch_range)
			player.play()
			return


func play_music(music: AudioStream) -> void:
	if music == null:
		music_player.stop()
		return

	if music_player.stream == music and music_player.playing:
		return

	music_player.stop()
	music_player.stream = music
	music_player.play()


func stop_music() -> void:
	music_player.stop()
