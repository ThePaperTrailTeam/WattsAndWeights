extends LiveCase
## The players of the sound in a real tree: the loops, the trip, and the buttons.


func test_the_loops_of_a_game_start_stop_and_come_back() -> void:
	var main: Main = await start()
	var sound: GameSound = main.sound
	await wait_until(func() -> bool: return sound.loop_count() == 2, "one loop for each PC")
	check(sound._music.playing and not sound._music.stream_paused, "the music plays")
	await trip(main)
	equal(sound.loop_count(), 0, "no loop after the trip")
	check(sound._music.stream_paused, "and no music")
	await restart(main)
	await wait_until(func() -> bool: return sound.loop_count() == 2, "the fans turn again")
	check(not sound._music.stream_paused, "the music comes back")
	main.play(GameState.create(main.catalog, 5))
	await frames(3)
	equal(sound.loop_count(), 0, "a new game has no old loop")
	await close(main)


func test_a_button_of_the_system_and_of_the_paper_clicks() -> void:
	var main: Main = await start()
	var heard: Array[String] = []
	main.sound.played.connect(func(effect: String) -> void: heard.append(effect))
	main.go("computer/shop")
	await arrive(main)
	heard.clear()
	await click(computer(main).desktop.begin_button)
	equal(heard, ["button"] as Array[String], "a button of the system")
	await press(KEY_ESCAPE)
	main.go("rack")
	await arrive(main)
	heard.clear()
	await click((main.scenes["rack"] as RackScene).places[0])
	equal(heard, [] as Array[String], "a PC is no button")
	await arrive(main)
	await click((main.scenes["rack"] as RackScene).keys.stop_key)
	equal(heard, ["button"] as Array[String], "a button of the paper")
	await close(main)


func test_a_part_clicks_into_its_place_or_knocks() -> void:
	var main: Main = await start()
	var heard: Array[String] = []
	main.sound.played.connect(func(effect: String) -> void: heard.append(effect))
	for type: String in ["case", "cpu"]:
		main.state.inventory.append(type)
	main.show_scene("workshop")
	await arrive(main)
	heard.clear()
	await move_part(main, "case")
	equal(heard, ["part_place"] as Array[String], "the case is in its place")
	var scene: WorkshopScene = main.scenes["workshop"]
	scene.take("cpu")
	scene.drop_on("cpu")
	equal(heard, ["part_place", "part_refuse"] as Array[String], "no board, no processor")
	await close(main)


func test_a_volume_of_the_menu_is_in_the_settings() -> void:
	var main: Main = await start()
	await press(KEY_S, "s")
	await press(KEY_ESCAPE)
	var line: VolumeLine = main.menu.volume_lines["music"]
	equal(line.value_label.text, "100 %", "full at the start")
	line.slider.grab_focus()
	await press(KEY_LEFT)
	near(main.settings.volumes["music"], 0.9, 0.001, "one step down")
	await press(KEY_HOME)
	equal(line.value_label.text, "Off", "down to off")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "the bus is quiet")
	line.slider.value = 1.0
	await click(main.menu.mute_switch)
	check(main.settings.mute_in_background, "the last line")
	var file: ConfigFile = ConfigFile.new()
	file.load(SAVES.path_join(GameSettings.FILE))
	equal(file.get_value("sound", "mute_in_background"), true, "the file has it")
	await close(main)


func test_the_sound_of_the_door_ends_softly_after_a_skip() -> void:
	var main: Main = await start()
	var sound: GameSound = main.sound
	sound.play("door_open")
	await frames(2)
	var voice: AudioStreamPlayer = sound._voices.filter(func(each: AudioStreamPlayer) -> bool:
		return each.playing and GameSound.EFFECTS["door_open"].has(each.stream))[0]
	sound.cut_door()
	sound.advance(GameSound.CUT_SECONDS / 2.0)
	check(voice.playing and voice.volume_db < 0.0, "it fades")
	await wait_until(func() -> bool: return not voice.playing, "it ends")
	sound.start_outside()
	await frames(3)
	check(sound._night_player.playing and sound._music.stream_paused, "the night plays, and the music waits")
	equal(sound.loop_count(), 0, "no fan")
	await close(main)
