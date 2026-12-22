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
