extends LiveCase
## The garage door with real keys: the choices on the sheet, and the end of the move.


func test_the_keys_select_a_choice_on_the_door() -> void:
	var main: Main = await start()
	var stage: WorldStage = main.stage
	stage.go_to("door", true)
	await arrive(main)
	var sheet: DoorSheet = stage.door_sheet
	sheet.set_choices(DoorSheet.usual_choices(true))
	var got: Array[String] = []
	sheet.chosen.connect(func(id: String) -> void: got.append(id))
	equal(sheet.marked(), "continue", "the first choice has the stroke of the marker")
	await press(KEY_DOWN)
	await press(KEY_DOWN)
	equal(sheet.marked(), "load", "the down key moves the stroke")
	await press(KEY_UP)
	equal(sheet.marked(), "new", "the up key moves it back")
	await press(KEY_UP)
	await press(KEY_UP)
	equal(sheet.marked(), "quit", "above the first line, the last one comes")
	await press(KEY_ENTER)
	equal(got, ["quit"] as Array[String], "Enter selects the line with the stroke")
	equal(main.scene_name, "computer", "the keys of the game did not move the player")
	stage.door_choices_on = false
	await press(KEY_UP)
	equal(sheet.marked(), "quit", "below a page of the menu, the sheet takes no key")
	await close(main)


func test_a_key_ends_the_move_of_the_door() -> void:
	var main: Main = await start()
	var stage: WorldStage = main.stage
	stage.go_to("door", true)
	await arrive(main)
	var cuts: Array[int] = [0]
	stage.door_cut.connect(func() -> void: cuts[0] += 1)
	stage.go_to("garage")
	await frames(12)
	check(stage.is_moving(), "the door is on its way")
	await press(KEY_SPACE)
	check(not stage.is_moving(), "a key ends the move at once")
	equal(stage.place, "garage", "the player is in the garage")
	equal(cuts[0], 1, "the stage tells it, so that the sound can stop")
	equal(main.clock.index, 0, "the key did nothing else: the game is paused as before")
	await close(main)
