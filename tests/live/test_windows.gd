extends LiveCase
## The windows on the screen of the monitor, which is 4:3.


## The player can make each window as small as `smallest`. Then all of it must still show.
func test_the_content_fits_in_the_smallest_window() -> void:
	var main: Main = await start()
	main.go("computer")
	await arrive(main)
	var desktop: OsDesktop = computer(main).desktop
	for id: String in desktop.apps:
		var app: OsApp = desktop.apps[id]
		desktop.set_installed(id, true)
		desktop.open_app(id)
		desktop.resize_window(id, app.smallest)
		await frames(3)
		for child: Node in app.get_children():
			var part: Control = child as Control
			if part != null and part.visible:
				var need: Vector2 = part.get_combined_minimum_size()
				check(need.x <= app.size.x + 0.5 and need.y <= app.size.y + 0.5,
						"%s needs %s, and it has %s" % [id, need, app.size])
	await close(main)


func test_the_models_and_the_chat_fit_beside_each_other() -> void:
	var main: Main = await start()
	main.go("computer")
	await arrive(main)
	var screen: ComputerScene = computer(main)
	check(screen.models.smallest.x + screen.chat.smallest.x <= screen.desktop.area().size.x,
			"both are on the screen, and none covers the other")
	await close(main)


## The messages stand at the left side of the screen, and an answer must not wait behind them.
func test_a_message_does_not_cover_the_answers() -> void:
	var main: Main = await start()
	main.state._story = Story.LAST_MAIL
	main.state.story().step(main.state)
	main.go("computer")
	await arrive(main)
	var screen: ComputerScene = computer(main)
	for mail: Dictionary in main.state.mailbox.mails():
		if mail["key"] == Story.QUESTION:
			main.go("computer/mail/%s" % mail["id"])
	screen.desktop.notices.clear()
	main.tell("A fact that is long enough for two lines in the box of a message.\nA joke.", true)
	main.tell("One more fact.\nOne more joke.", true)
	await frames(3)
	check(screen.mail.answer_line.is_visible_in_tree(), "the answers show")
	_look_for_covers(screen, screen.mail.answer_buttons)
	var event: EventBook.Event = main.state.events().book.events.filter(func(one: EventBook.Event) -> bool: return one.answers.size() > 1)[0]
	main.state.events().begin_event(main.state, event, RandomNumberGenerator.new())
	main.state._done()
	await frames(3)
	main.go("computer/logbook")
	await frames(3)
	check(screen.logbook.answer_buttons[0].is_visible_in_tree(), "the answers to the event show")
	_look_for_covers(screen, screen.logbook.answer_buttons)
	await close(main)


func _look_for_covers(screen: ComputerScene, buttons: Array[Button]) -> void:
	for button: Button in buttons:
		if not button.is_visible_in_tree():
			continue
		for index: int in screen.desktop.notices.card_count():
			var card: Rect2 = screen.desktop.notices.card(index).get_global_rect()
			# The text is in the middle of the button.
			var middle: Rect2 = button.get_global_rect().grow_individual(-button.size.x / 4.0, 0.0, -button.size.x / 4.0, 0.0)
			check(not middle.intersects(card), "%s at %s, message at %s" % [button.text, button.get_global_rect(), card])
