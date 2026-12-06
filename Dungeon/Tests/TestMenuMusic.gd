extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(15, true).timeout.connect(func(): quit(2))
	var dungeon = load("res://Dungeon/Dungeon.tscn").instantiate()
	dungeon.generate_on_ready = false
	dungeon.spawn_enemies = false
	root.add_child(dungeon)
	dungeon.regenerate(42)
	# Settings applies saved bus volumes deferred during startup.
	await process_frame
	await process_frame
	var music = dungeon.get_node("BackgroundMusic")
	var mix = root.get_node("AudioManager/MenuMusicMix")
	var bus := AudioServer.get_bus_index("Music")
	var original_volume := AudioServer.get_bus_volume_db(bus)
	AudioServer.set_bus_volume_db(bus, -13.0)
	var pause_menu = dungeon.get_node("PauseMenuUI")
	var selection = dungeon.get_node("AugmentSelection")
	for menu in [pause_menu, selection]:
		if menu == pause_menu:
			menu.pause()
		else:
			menu._open()
		await create_timer(0.4, true).timeout
		check(paused and mix.blend == 1.0, "Menu did not duck music")
		check(music.playing and not music.stream_paused and music.can_process(), "Menu paused music playback")
		check(is_equal_approx(mix._gain.volume_db, -9.0) and absf(mix._filter.cutoff_hz - 1800.0) < 1.0, "Menu gain/filter incorrect")
		check(is_equal_approx(AudioServer.get_bus_volume_db(bus), -13.0), "Menu overwrote user music volume")
		# Adjusting the volume while paused must survive returning to gameplay.
		AudioServer.set_bus_volume_db(bus, -17.0)
		if menu == pause_menu:
			menu.resume()
		else:
			menu._close()
		await create_timer(0.4, true).timeout
		check(not paused and mix.blend == 0.0, "Music did not recover after menu closed")
		check(is_equal_approx(AudioServer.get_bus_volume_db(bus), -17.0), "Restoration lost changed music setting")
		AudioServer.set_bus_volume_db(bus, -13.0)
	pause_menu.pause()
	await create_timer(0.08, true).timeout
	check(mix.blend > 0.0 and mix.blend < 1.0, "Menu mix did not transition smoothly")
	pause_menu.resume()
	await create_timer(0.4, true).timeout
	check(mix.blend == 0.0, "Rapid toggle left music muffled")
	AudioServer.set_bus_volume_db(bus, original_volume)
	dungeon.queue_free()
	await process_frame
	print("MENU MUSIC failures=", failures, " pause/augment/playback/filter/user-volume/rapid-toggle")
	quit(1 if failures else 0)
