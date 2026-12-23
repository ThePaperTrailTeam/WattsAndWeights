extends LiveCase
## The keys of the places with a real keyboard.


func test_a_search_text_with_the_letters_of_the_places_stays_in_the_field() -> void:
	var main: Main = await start()
	main.go("computer/shop")
	await frames(3)
	var shop: ShopApp = computer(main).shop
	await click(shop.search)
	await write("wasd")
	equal(shop.search.text, "wasd", "each letter is in the field")
	equal(main.scene_name, "computer", "the player stays")
	await press(KEY_ESCAPE)
	equal(main.scene_name, "computer", "the first Esc ends the writing")
	await press(KEY_S, "s")
	equal(main.scene_name, "garage", "S goes back to the garage")
	equal(shop.search.text, "wasd", "and it writes nothing")
	await close(main)


## A second key during the move changes its goal at once.
func test_the_keys_lead_from_each_place_to_each_place() -> void:
	var main: Main = await start()
	for pair: Array in [[KEY_W, "rack"], [KEY_D, "workshop"], [KEY_A, "computer"],
			[KEY_D, "workshop"], [KEY_W, "rack"], [KEY_A, "computer"], [KEY_S, "garage"],
			[KEY_D, "workshop"], [KEY_ESCAPE, "garage"], [KEY_W, "rack"], [KEY_S, "garage"]]:
		await press(pair[0])
		equal(main.scene_name, pair[1], "the key %s" % OS.get_keycode_string(pair[0]))
	await press(KEY_ESCAPE)
	check(main.menu.visible, "Esc in the garage opens the menu")
	await close(main)


func test_a_player_with_only_a_mouse_can_go_back() -> void:
	var main: Main = await start()
	for place: String in ["computer", "rack", "workshop"]:
		main.go(place)
		await arrive(main)
		await click(main.key_hints.keys["s"])
		equal(main.scene_name, "garage", "a click on the letter at the %s" % place)
	check(main.key_hints.letters.has("a"), "the letters stay")
	await close(main)


## The menu works with the keyboard alone, from the first line to the credits and back.
func test_the_menu_works_with_the_keyboard_alone() -> void:
	var main: Main = await start()
	main.menu.set_credits([{"title": "All", "lines": range(60).map(
			func(number: int) -> String: return "Name %d" % number)}])
	await press(KEY_S)
	await press(KEY_ESCAPE)
	var menu: GameMenu = main.menu
	check(menu.continue_button.has_focus(), "the focus is on the first line")
	for each: Control in [menu.new_button, menu.move_switch, menu.light_switch, menu.full_switch,
			menu.volume_lines["music"].slider, menu.volume_lines["effects"].slider,
			menu.volume_lines["machines"].slider, menu.mute_switch, menu.credits_button]:
		await press(KEY_DOWN)
		check(each.has_focus(), "the next line")
	await press(KEY_ENTER)
	check(menu.credits.visible, "the credits")
	for each: int in 60:
		await press(KEY_PAGEDOWN)
	var bar: VScrollBar = menu.credits.scroll.get_v_scroll_bar()
	check(bar.max_value > bar.page, "the content is longer than the sheet")
	near(bar.value, bar.max_value - bar.page, 1.0, "the keys reach the last line")
	await press(KEY_ESCAPE)
	check(menu.credits_button.has_focus(), "back at the line of the credits")
	await press(KEY_ESCAPE)
	check(not main.menu.visible, "the menu closes")
	await close(main)


## The real file, from the real menu, to its last line with the wheel and with the keys.
func test_a_player_reads_the_credits() -> void:
	var main: Main = await start()
	var sections: Array = JSON.parse_string(FileAccess.get_file_as_string(Main.CREDITS_FILE))
	await press(KEY_S, "s")
	await press(KEY_ESCAPE)
	check(main.menu.credits_button.is_visible_in_tree(), "the menu has the button")
	await click(main.menu.credits_button)
	await frames(3)
	var sheet: CreditsSheet = main.menu.credits
	var texts: PackedStringArray = sheet.texts_shown()
	check("\n".join(texts).contains("Paper Trail Development"), "the name of the maker")
	var titles: Array = sections.map(func(section: Dictionary) -> String: return section["title"])
	equal(sheet.titles_shown(), PackedStringArray(titles), "each section of the file")
	var area: Rect2 = sheet.scroll.get_global_rect()
	for label: Label in sheet.find_children("*", "Label", true, false):
		if sheet.scroll.is_ancestor_of(label):
			check(label.get_global_rect().end.x <= area.end.x, "it wraps: " + label.text)
	var bar: VScrollBar = sheet.scroll.get_v_scroll_bar()
	var most: float = bar.max_value - bar.page
	check(most > 0.0, "the content is longer than the sheet")
	for turn: int in 200:
		if bar.value >= most - 1.0:
			break
		await turn_wheel(area.get_center())
	near(bar.value, most, 1.0, "the wheel reaches the last line")
	for each: int in 60:
		await press(KEY_PAGEUP)
	near(bar.value, 0.0, 1.0, "the keys go back to the first line")
	for each: int in 60:
		await press(KEY_PAGEDOWN)
	near(bar.value, most, 1.0, "and to the last one")
	await close(main)


## The engine must count the wait for a new picture, or the old one never comes back.
func test_a_new_picture_waits_in_real_time() -> void:
	var main: Main = await start()
	check(main.display.start("exclusive", Vector2i.ZERO), "a trial")
	main.display._left = 0.05
	await wait_until(func() -> bool: return not main.display.is_waiting(), "the wait ends")
	equal(main.settings.window_mode, "window", "nobody kept it")
	await close(main)
