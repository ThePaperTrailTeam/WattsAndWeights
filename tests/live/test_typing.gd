extends LiveCase
## A breaker trip while the player writes. The text is not finished, so it is not used, and
## it is still there when the power is back.

func test_a_trip_does_not_use_a_price_that_is_not_finished() -> void:
	var main: Main = await start()
	main.go("computer/models")
	await frames(30)
	var models: ModelsApp = computer(main).models
	var price: float = main.state.price
	await click(models.price_field)
	check(models.price_field.is_editing(), "the player writes in the field")
	models.price_field.select_all()
	await write("12")
	equal(models.price_field.text, "12", "the start of a price")
	await trip(main)
	equal(main.state.price, price, "the trip sets no price")
	await restart(main)
	equal(models.price_field.text, "12", "the text is still there")
	check(models.price_error.is_visible_in_tree(), "a line says that it is not set")
	main.set_speed(2)
	var hour: int = main.state.hour
	await wait_until(func() -> bool: return main.state.hour > hour + 2, "three hours")
	equal(models.price_field.text, "12", "the time does not remove it")
	equal(main.state.price, price, "and the price is the old one")
	await click(models.price_field)
	await press(KEY_END)
	await write("5")
	await press(KEY_ENTER)
	equal(main.state.price, 125.0, "the player finishes the price")
	check(not models.price_error.visible, "the line goes away")
	await close(main)


func test_a_click_next_to_the_field_still_sets_the_price() -> void:
	var main: Main = await start()
	main.go("computer/models")
	await frames(30)
	var models: ModelsApp = computer(main).models
	await click(models.price_field)
	models.price_field.select_all()
	await write("9")
	await click(models.users_label)
	equal(main.state.price, 9.0, "the player finished with a click")
	await close(main)


func test_a_trip_keeps_a_chat_line_that_is_not_finished() -> void:
	var main: Main = await start()
	main.go("computer/chat")
	await frames(30)
	var chat: ChatApp = computer(main).chat
	equal(computer(main).desktop.front(), "chat", "the chat is open")
	await click(chat.line_edit)
	await write("who are")
	equal(chat.line_edit.text, "who are", "the start of a line")
	var before: String = chat.log_text.get_parsed_text()
	await trip(main)
	await restart(main)
	equal(chat.line_edit.text, "who are", "the line is still there")
	equal(chat.log_text.get_parsed_text(), before, "nobody got it")
	# The message of the trip is above the left part of the line.
	var line: Rect2 = chat.line_edit.get_global_rect()
	await click_at(Vector2(line.end.x - 12.0, line.get_center().y))
	await press(KEY_ENTER)
	check(chat.log_text.get_parsed_text().contains("You say"), "now the player sends it")
	await close(main)
