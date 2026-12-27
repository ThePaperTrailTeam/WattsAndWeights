extends LiveCase
## The start in front of the door, the way in, and the way out, with real keys.


func _choices(main: Main) -> Array[String]:
	return main.stage.door_sheet.choice_ids()


func _damage(number: int) -> void:
	var out: FileAccess = FileAccess.open(SAVES.path_join("slot_%d/save.json" % number), FileAccess.WRITE)
	out.store_string("{")
	out.close()


## Nothing of the game shows, and no key of the game works.
func _check_outside(main: Main) -> void:
	check(main.is_outside() and main.stage.place == "door", "the player is in front of the door")
	check(not main.key_hints.visible and not main.speed_sign.visible, "no sign of the game")
	for name: String in main.scenes:
		check(name == "garage" or not main.scenes[name].visible, "the scene %s does not show" % name)
	var hour: int = main.state.hour
	var speed: int = main.clock.index
	for key: Key in [KEY_A, KEY_W, KEY_D, KEY_S, KEY_1, KEY_5, KEY_EQUAL, KEY_ESCAPE]:
		await press(key)
	main.advance(1.0)
	main.advance(1.0)
	equal([main.state.hour, main.clock.index, main.scene_name, main.menu.is_open()], [hour, speed, "garage", false],
			"no key does something, and the time does not run")


func test_the_first_start_has_four_choices_and_a_new_game() -> void:
	var main: Main = await start_at_door()
	equal(_choices(main), ["new", "options", "records", "credits", "quit"] as Array[String], "no save")
	equal([main.sound.night_level(), main.sound.is_outside], [1.0, true], "the night")
	await _check_outside(main)
	await press(KEY_ENTER)
	await settle(main)
	check(main.menu.field != null and main.menu.field.has_focus(), "the name line has the keyboard")
	check(not main.stage.door_sheet.active, "the sheet below the page takes no key")
	await write("shed")
	await press(KEY_ENTER)
	equal(focused(), "Start", "Enter goes to the next line")
	var opened: Array[bool] = []
	main.stage.door_started.connect(func(is_opening: bool) -> void:
		opened.append(is_opening)
		check(main.front.current_slot() == 1, "the game is there before the door moves"))
	await press(KEY_ENTER)
	check(not main.menu.is_open() and main.is_outside(), "the clipboard goes, and the player walks in")
	var hour: int = main.state.hour
	await arrive(main)
	equal([opened, main.state.hour - hour < 2, main.is_outside(), main.scene_name], [[true] as Array[bool], true, false, "garage"], "the player is in the garage")
	check(main.key_hints.visible and main.speed_sign.visible, "the signs of the game are back")
	equal(main.front.slots()[0].name, "shed", "the name")
	await wait_until(func() -> bool: return main.state.hour > hour, "the time runs")
	await close(main)


func test_continue_loads_first_and_a_second_press_only_skips() -> void:
	write_slot(3, 777.0)
	var main: Main = await start_at_door()
	equal(_choices(main).size(), 7, "with a save, seven choices")
	equal(main.stage.door_sheet.marked(), "continue", "the first one")
	var heard: Array[String] = []
	main.sound.played.connect(func(effect: String) -> void: heard.append(effect))
	var loads: Array[int] = [0]
	main.front.door_changed.connect(func(_is_on: bool) -> void: loads[0] += 1)
	await press(KEY_ENTER)
	equal([main.front.current_slot(), main.state.cash], [3, 777.0], "the save")
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	await arrive(main)
	equal([loads[0], main.scene_name, main.menu.is_open()], [1, "garage", false], "one load, and the player is in")
	# The second press can come before the door moves, and then the door makes no sound.
	check(heard.count("door_open") <= 1, "not more than one sound of the door")
	await close(main)


func test_a_skip_in_the_middle_of_the_way() -> void:
	write_slot(1, 5.0)
	var main: Main = await start_at_door()
	await press(KEY_ENTER)
	await wait_until(func() -> bool: return main.stage.door_open() > 0.2, "the door is on its way")
	check(main.sound._voices.any(func(voice: AudioStreamPlayer) -> bool:
		return voice.playing and GameSound.EFFECTS["door_open"].has(voice.stream)), "with its sound")
	await press(KEY_W, "w")
	check(not main.stage.is_moving() and not main.is_outside(), "the player is in the garage")
	equal(main.scene_name, "garage", "the key did nothing else")
	await wait_until(func() -> bool: return not main.sound._voices.any(func(voice: AudioStreamPlayer) -> bool:
		return voice.playing and GameSound.EFFECTS["door_open"].has(voice.stream)), "the sound ends")
	await press(KEY_W, "w")
	equal(main.scene_name, "rack", "the next key is for the game")
	await close(main)


func test_the_way_out_and_a_different_slot() -> void:
	write_slot(1, 111.0)
	write_slot(2, 222.0)
	var main: Main = await start_at_door()
	main.front.load_game(1)
	await arrive(main)
	main.state.cash = 150.0
	await press(KEY_ESCAPE)
	var heard: Array[String] = []
	main.sound.played.connect(func(effect: String) -> void: heard.append(effect))
	await click_line(main, "To the door")
	check(not main.menu.is_open() and main.front.is_at_door(), "the player goes out")
	await arrive(main)
	equal([heard.count("door_close"), main.front.slots()[0].cash], [1, 150.0], "the door closes, and the game is saved")
	await _check_outside(main)
	for turn: int in 2:
		await press(KEY_DOWN)
	await press(KEY_ENTER)
	await click_line(main, "2  Garage 2")
	await click_line(main, "Load")
	await arrive(main)
	equal([main.front.current_slot(), main.state.cash, main.is_outside()], [2, 222.0, false], "the other garage")
	await close(main)


func test_the_way_to_the_door_from_each_place() -> void:
	var main: Main = await start()
	for path: String in ["computer", "rack", "rack/%d" % main.state.machines[0].id, "workshop"]:
		main.go(path)
		await arrive(main)
		if path == "workshop":
			main.state.inventory.append("case")
			main.state.changed.emit()
			await frames(2)
			check((main.scenes["workshop"] as WorkshopScene).take("case"), "a part is in the hand")
		equal(main.front.to_door(), "", "to the door from %s" % path)
		var least: float = INF
		while main.stage.place != "door" or main.stage.is_moving():
			await tree.process_frame
			# The eye goes below the lower edge of the door, and not through the door.
			var eye: Vector3 = main.stage._eye_now.origin
			if main.stage.is_moving() and absf(eye.z - WorldDoor.WALL_Z) < 0.4:
				least = minf(least, main.stage.door_open() * WorldDoor.HIGH - eye.y)
		check(is_finite(least) and least > 0.1, "the eye is %.2f below the door on the way from %s" % [least, path])
		await _check_outside(main)
		equal(main.front.continue_game(), "", "back in")
		await arrive(main)
		equal([main.scene_name, main.stage.place], ["garage", "garage"], "the garage after %s" % path)
	equal((main.scenes["workshop"] as WorkshopScene).desk.hand, null, "the part is back on the bench")
	await close(main)


func test_less_motion_has_no_walk_and_no_sound_of_the_door() -> void:
	write_slot(1, 5.0)
	var main: Main = await start_at_door()
	main.settings.choose("less_motion", true)
	var heard: Array[String] = []
	main.sound.played.connect(func(effect: String) -> void: heard.append(effect))
	await press(KEY_ENTER)
	await arrive(main)
	equal([main.is_outside(), heard.has("door_open")], [false, false], "the player is in")
	main.front.to_door()
	await arrive(main)
	equal([main.is_outside(), heard.has("door_close")], [true, false], "and out")
	main.settings.choose("less_motion", false)
	await close(main)


func test_a_damaged_save_leaves_the_door_closed_and_says_why() -> void:
	write_slot(2, 5.0)
	_damage(2)
	var main: Main = await start_at_door()
	equal(_choices(main), ["new", "options", "records", "credits", "quit"] as Array[String], "nothing to continue")
	check(main.menu.is_open() and main.front.is_at_door(), "a page comes up")
	var text: String = "\n".join(main.menu.page.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
	check(text.contains("Slot 2:") and text.contains("damaged") and not text.contains("new game starts"), "it says why: " + text)
	await press(KEY_ESCAPE)
	check(not main.menu.is_open(), "Esc closes the page")
	await stop(main)
	# The save goes bad while the player stands in front of the door.
	remove_folder(SAVES)
	write_slot(2, 5.0)
	main = await start_at_door()
	main.front.delete_slot(1)
	write_slot(4, 9.0)
	_damage(4)
	main.menu.open_page("load")
	await click_line(main, "4  Garage 4")
	await settle(main)
	check((menu_line(main, "Load") as PaperChoice).disabled, "it does not load")
	equal([main.front.is_at_door(), main.stage.is_moving()], [true, false], "the door stays closed")
	await close(main)


func test_five_full_slots_and_a_replace() -> void:
	for number: int in range(1, 6):
		write_slot(number, 100.0 * number)
	var main: Main = await start_at_door()
	main.stage.door_sheet.mark("new")
	await press(KEY_ENTER)
	await click_line(main, "4  Garage 4")
	await settle(main)
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	await settle(main)
	equal(focused(), "Keep the old one", "the question, with the answer no first")
	await press(KEY_ENTER)
	equal([main.front.slots()[3].cash, main.front.is_at_door()], [400.0, true], "the old game stays")
	await click_line(main, "Start")
	await click_line(main, "Start the new game")
	await arrive(main)
	equal([main.front.current_slot(), main.state.cash, main.is_outside()], [4, GameState.START_CASH, false], "the new game")
	await close(main)


func test_the_choices_follow_the_saves() -> void:
	write_slot(1, 5.0)
	var main: Main = await start_at_door()
	main.front.delete_slot(1)
	equal(_choices(main), ["new", "options", "records", "credits", "quit"] as Array[String], "the last save is gone")
	near(main.stage.door_level(), WorldDoor.LEVEL_NO_SAVE, 0.001, "the light is weak")
	await close(main)


## The engine can hang at its end while tasks wait in its queue, so the game empties the queue when it goes.
func test_the_game_leaves_no_waiting_task_when_it_goes() -> void:
	var main: Main = await start_at_door()
	var tasks: PackedInt64Array = PackedInt64Array()
	for i: int in OS.get_processor_count() * 4:
		tasks.append(WorkerThreadPool.add_task(OS.delay_msec.bind(5), false))
	await close(main)
	var still_waits: int = 0
	for i: int in tasks.size() - OS.get_processor_count():
		still_waits += 0 if WorkerThreadPool.is_task_completed(tasks[i]) else 1
	equal(still_waits, 0, "each task that waited has started")
	for id: int in tasks:
		WorkerThreadPool.wait_for_task_completion(id)
