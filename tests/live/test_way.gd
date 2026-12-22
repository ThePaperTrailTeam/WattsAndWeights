extends LiveCase
## The way of a new player from an empty save to the first model, with the keys of the places
## and with a real pointer.


func test_a_new_player_reaches_the_first_model() -> void:
	var parts: Array[Part] = []
	for type: String in PcBuild.SLOTS:
		parts.append(TestParts.make(type, {"launch": PAST, "price": 50}))
	var main: Main = await open(parts)
	equal(main.scene_name, "computer", "the game starts at the computer")
	var shop: ShopApp = computer(main).shop
	for type: String in PcBuild.SLOTS:
		await click_row(shop.list, type)
		await click(shop.buy_button)
	equal(main.state.orders.size(), PcBuild.SLOTS.size(), "eight parts are on the way")
	await press(KEY_S, "s")
	await arrive(main)
	check(main.guide.visible, "a note says what comes next")
	await press(KEY_4)
	await wait_until(func() -> bool: return main.state.orders.is_empty(), "the delivery")
	await press(KEY_D, "d")
	await arrive(main)
	var bench: WorkshopScene = main.scenes["workshop"]
	for type: String in ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu"]:
		bench.tray.scroll_to(type)
		await frames(2)
		await click_at(bench.tray.place_of(type).get_center())
		await click(bench.blueprint.find_place(type))
	equal(bench.desk.build.all_parts().size(), 8, "all parts are in the case")
	await click(bench.finish_button)
	equal(main.state.machines.size(), 1, "the first PC")
	await arrive(main)
	equal(main.scene_name, "rack", "the new PC goes to the rack")
	await press(KEY_S, "s")
	await arrive(main)
	await press(KEY_W, "w")
	await arrive(main)
	equal(main.scene_name, "rack", "the rack is straight ahead")
	var rack: RackScene = main.scenes["rack"]
	if not rack.keys.visible:
		await click(rack.places[0])
	await click(rack.keys.train_key)
	await click(rack.form.start_button)
	equal(main.state.runs.size(), 1, "the training runs")
	main.state.runs[0].done_hours = main.state.runs[0].total_hours - 2.0
	await press(KEY_4)
	await wait_until(func() -> bool: return not main.state.models.is_empty(), "the first model")
	await press(KEY_A, "a")
	await arrive(main)
	equal(main.scene_name, "computer", "the player goes from the rack to the computer")
	await close(main)


## A click on any part of a note goes to its place.
func test_a_click_on_the_paper_of_a_note_goes_to_its_place() -> void:
	var main: Main = await start()
	main._guide_memory = {"done": true}
	await press(KEY_S, "s")
	await arrive(main)
	main.tell("Something is at the rack.", false, "Go to the rack", "rack")
	await frames(3)
	check(main.guide.visible, "the note shows")
	await click_at(main.guide.get_global_rect().position + Vector2(8.0, 8.0))
	equal(main.scene_name, "rack", "the place of the note")
	await close(main)


## The settings, the save, and the end of the game are two steps away, also in the dark.
func test_the_menu_is_two_steps_away_from_each_place() -> void:
	var main: Main = await start()
	for is_dark: bool in [false, true]:
		main.state.breaker_on = not is_dark
		main.state.changed.emit()
		for place: String in ["computer", "rack", "workshop"]:
			main.go(place)
			await arrive(main)
			await press(KEY_ESCAPE)
			await press(KEY_ESCAPE)
			check(main.menu.visible, "the menu from the %s, dark: %s" % [place, is_dark])
			await press(KEY_ESCAPE)
			check(not main.menu.visible, "the menu closes")
	await close(main)
