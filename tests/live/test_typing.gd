extends LiveCase
## A breaker trip while the player writes. The text is not finished, so it is not used, and
## it is still there when the power is back.

const PAST: String = "2019-01-31"


## A game with a model on sale, and with two PCs that are too much for the breaker at work.
func _start() -> Main:
	var parts: Array[Part] = []
	for type: String in PcBuild.SLOTS:
		var values: Dictionary = {"launch": PAST}
		if type == "gpu":
			values["watts"] = 2500
		elif type == "psu":
			values["capacity_w"] = 9000
		parts.append(TestParts.make(type, values))
	var main: Main = await open(parts)
	main.set_speed(0)
	for number: int in 2:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			main.state.inventory.append(type)
			build.place(main.catalog.find(type))
		equal(main.state.assemble(build, "Rig %d" % number), "", "a PC")
	var model: AiModel = AiModel.new()
	model.id = main.state._take_id()
	model.name = "Kevin 0.1"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 40.0
	main.state.models.append(model)
	equal(main.state.release(model.id), "", "the model is on sale")
	equal(main.state.serve(main.state.machines[0].id), "", "one PC serves it")
	return main


func _computer(main: Main) -> ComputerScene:
	return main.scenes["computer"] as ComputerScene


## The second PC starts its job, the time runs, and the breaker trips.
func _trip(main: Main) -> void:
	equal(main.state.serve(main.state.machines[1].id), "", "the second PC works too")
	main.set_speed(2)
	await wait_until(func() -> bool: return not main.state.breaker_on, "the trip")
	await frames(3)
	check(_computer(main).is_dark(), "the screen is black")


## The player goes to the garage with the mouse, resets the breaker, and comes back with Q.
func _restart(main: Main) -> void:
	await click(_computer(main).garage_button)
	equal(main.scene_name, "garage", "the note leads to the garage")
	main.state.stop(main.state.machines[1].id)
	(main.scenes["garage"] as GarageScene).room.breaker_selected.emit()
	await frames(3)
	check(main.state.breaker_on, "the power is back")
	await press(KEY_Q, "q")
	await frames(30)
	equal(main.scene_name, "computer", "the player is back")
	check(not _computer(main).is_dark(), "the screen has light")


func test_a_trip_does_not_use_a_price_that_is_not_finished() -> void:
	var main: Main = await _start()
	main.go("computer/models")
	await frames(30)
	var models: ModelsApp = _computer(main).models
	var price: float = main.state.price
	await click(models.price_field)
	check(models.price_field.is_editing(), "the player writes in the field")
	models.price_field.select_all()
	await write("12")
	equal(models.price_field.text, "12", "the start of a price")
	await _trip(main)
	equal(main.state.price, price, "the trip sets no price")
	await _restart(main)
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
	var main: Main = await _start()
	main.go("computer/models")
	await frames(30)
	var models: ModelsApp = _computer(main).models
	await click(models.price_field)
	models.price_field.select_all()
	await write("9")
	await click(models.users_label)
	equal(main.state.price, 9.0, "the player finished with a click")
	await close(main)


func test_a_trip_keeps_a_chat_line_that_is_not_finished() -> void:
	var main: Main = await _start()
	main.go("computer/chat")
	await frames(30)
	var chat: ChatApp = _computer(main).chat
	equal(_computer(main).desktop.front(), "chat", "the chat is open")
	await click(chat.line_edit)
	await write("who are")
	equal(chat.line_edit.text, "who are", "the start of a line")
	var before: String = chat.log_text.get_parsed_text()
	await _trip(main)
	await _restart(main)
	equal(chat.line_edit.text, "who are", "the line is still there")
	equal(chat.log_text.get_parsed_text(), before, "nobody got it")
	await click(chat.line_edit)
	await press(KEY_ENTER)
	check(chat.log_text.get_parsed_text().contains("You say"), "now the player sends it")
	await close(main)
