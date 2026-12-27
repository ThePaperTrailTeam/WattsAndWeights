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
	check(main.menu.is_open(), "Esc in the garage opens the menu")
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


## The keyboard alone reaches each line of each page, and it stays on the clipboard.
func test_the_menu_works_with_the_keyboard_alone() -> void:
	var main: Main = await start()
	await press(KEY_S)
	await press(KEY_ESCAPE)
	await settle(main)
	for words: String in ["Continue", "Save", "Load", "Options", "Records", "To the door", "Quit", "Continue", "Save", "Load"]:
		equal(focused(), words, "the next line, and after the last one the first one")
		await press(KEY_DOWN)
	equal(focused(), "Options", "the options")
	await press(KEY_ENTER)
	await settle(main)
	equal(focused(), "Window", "the first line of the options")
	await press(KEY_UP)
	equal(focused(), "marks", "the marks of the pages are above it")
	for id: String in ["game", "controls", "access", "sound", "privacy"]:
		await press(KEY_RIGHT)
		await settle(main)
		equal([main.menu.page_id(), focused()], [id, "marks"], "the right key opens the next page")
		var lines: Array[Control] = main.menu._lines()
		for line: Control in lines.slice(1):
			await press(KEY_DOWN)
			check(line.has_focus(), "the down key reaches the line %s of %s" % [line.get("caption"), id])
			await frames(2)
			# The sheet has a small turn, so the test asks in the units of the area.
			var middle: Vector2 = main.menu.scroll.get_global_transform().affine_inverse() \
					* (line.get_global_transform() * (line.size / 2.0))
			check(middle.y > 0.0 and middle.y < main.menu.scroll.size.y, "the page scrolls to the line %s" % line.get("caption"))
		await press(KEY_DOWN)
	await press(KEY_ESCAPE)
	await settle(main)
	equal(focused(), "Options", "back at the line that opened the options")
	await press(KEY_ESCAPE)
	check(not main.menu.is_open(), "the menu closes")
	await press(KEY_W, "w")
	equal(main.scene_name, "rack", "and the keys are for the game")
	await close(main)


func test_a_new_key_comes_from_the_keyboard() -> void:
	var main: Main = await start()
	main.menu.open_page("controls")
	await settle(main)
	await press(KEY_ENTER)
	await settle(main)
	await press(KEY_W, "w")
	equal(main.menu.page_id(), "key", "a key with work does not change")
	check(main.menu.status().contains("Go to the rack"), "the page says why: " + main.menu.status())
	await settle(main)
	await press(KEY_ENTER)
	check(main.menu.page_id() == "key" and main.menu.status().contains("menus use this key"), "Enter is not free")
	await settle(main)
	await press(KEY_P, "p")
	equal(main.settings.keys.get("scene_computer"), KEY_P, "the new key")
	equal(focused(), "P  Go to the PC", "the list shows it")
	main.settings.reset_keys()
	await close(main)


## A fast second press must not select a thing on the next page.
func test_a_double_press_selects_one_thing() -> void:
	var main: Main = await start()
	main.menu.open_pause("")
	await settle(main)
	for turn: int in 3:
		await press(KEY_DOWN)
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	equal([main.menu.page_id(), main.menu.options.mode], ["video", "full_screen"], "the second press changed no setting")
	await close(main)


## The real file, from the real menu, to its last line with the wheel and with the keys.
func test_a_player_reads_the_credits() -> void:
	var main: Main = await start()
	main.menu.open_page("credits")
	await settle(main)
	var texts: PackedStringArray = PackedStringArray()
	var area: Rect2 = main.menu.scroll.get_global_rect()
	for label: Label in main.menu.page.find_children("*", "Label", true, false):
		texts.append(label.text)
		check(label.size.x <= main.menu.scroll.size.x, "it wraps: " + label.text)
	for section: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Main.CREDITS_FILE)):
		check(texts.has(section["title"]), "the section %s" % section["title"])
		for line: String in section["lines"]:
			check(texts.has(line), "the line %s" % line)
	var bar: VScrollBar = main.menu.scroll.get_v_scroll_bar()
	var most: float = bar.max_value - bar.page
	check(most > 0.0 and bar.value == 0.0, "the page is long, and it starts at the top")
	for turn: int in 200:
		if bar.value >= most - 1.0:
			break
		await turn_wheel(area.get_center())
	near(bar.value, most, 1.0, "the wheel reaches the last line")
	for key: Array in [[KEY_PAGEUP, 0.0], [KEY_PAGEDOWN, most], [KEY_UP, 0.0], [KEY_DOWN, most]]:
		for turn: int in 100:
			await press(key[0])
		near(bar.value, key[1], 1.0, "the key %s" % OS.get_keycode_string(key[0]))
	await press(KEY_ESCAPE)
	check(not main.menu.is_open(), "Esc goes back")
	await close(main)


## The engine must count the wait for a new picture, or the old one never comes back.
func test_a_new_picture_waits_in_real_time() -> void:
	var main: Main = await start()
	check(main.display.start("exclusive", Vector2i.ZERO), "a trial")
	main.display._left = 0.05
	await wait_until(func() -> bool: return not main.display.is_waiting(), "the wait ends")
	equal(main.settings.window_mode, "full_screen", "nobody kept it")
	await close(main)
