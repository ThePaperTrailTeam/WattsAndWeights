extends LiveCase
## The first walk into the hall in the full game: the payment starts it, and a key or a click ends it.


## A game with an office. The player pays for the hall with the key in the mail.
func _pay(less_motion: bool = false) -> Main:
	var main: Main = await start()
	main.settings.less_motion = less_motion
	main.stage.use_settings(main.settings.has_motion(), true)
	var s: GameState = main.state
	s.open_office()
	s.goals_done.append("day_2000")
	s.cash = SiteKind.HALL_MOVE_PRICE + 100.0
	SiteRules._offer_hall(s)
	var mail: MailApp = computer(main).mail
	mail.show_entry(str(s.mailbox.mails()[-1]["id"]))
	equal(s.mailbox.mails()[-1]["key"], Mailbox.HALL_OFFER, "the mail of the offer")
	mail.rent_button.pressed.emit()
	equal([s.has_hall(), main.scene_name, main.stage.place], [true, "hall", "hall"], "the payment leads to the hall")
	return main


func _is_walking(main: Main) -> bool:
	return main.stage.is_moving() and main.stage.is_first_walk()


func test_the_payment_starts_the_first_walk() -> void:
	var main: Main = await _pay()
	check(_is_walking(main), "the walk")
	equal([main.key_hints.visible, main.speed_sign.visible], [false, false], "no sign covers it")
	await arrive(main)
	equal([main.key_hints.visible, main.speed_sign.visible], [true, true], "the signs are back")
	equal([main.scene_name, main.scenes["hall"].visible], ["hall", true], "the player stands in the hall")
	main.go("garage")
	await arrive(main)
	main.go("hall")
	check(not _is_walking(main), "only one time")
	await close(main)


func test_a_key_or_a_click_ends_the_first_walk() -> void:
	for what: String in ["key", "click"]:
		var main: Main = await _pay()
		await frames(2)
		check(_is_walking(main), "the walk before the " + what)
		if what == "key":
			await press(KEY_G, "g")
		else:
			await click_at(Vector2(640.0, 360.0))
		equal([main.stage.is_moving(), main.scene_name], [false, "hall"], "the %s only ends the walk" % what)
		await close(main)


func test_with_less_motion_the_payment_shows_the_hall() -> void:
	var main: Main = await _pay(true)
	check(not _is_walking(main), "no walk")
	await arrive(main)
	equal(main.scene_name, "hall", "the hall")
	await close(main)


func test_the_racks_and_the_network_fit_into_their_window() -> void:
	var main: Main = await _pay(true)
	await arrive(main)
	main.go("computer/network")
	await arrive(main)
	var app: NetworkApp = computer(main).network
	for cash: float in [90000.0, 5.0]:
		main.state.cash = cash
		for place: String in NetworkApp.PLACES:
			app.show_place(place)
			app.refresh()
			await frames(3)
			var need: float = (app.get_child(0) as Control).get_combined_minimum_size().y
			check(app.tabs.visible and need <= app.size.y, "%s with $%.0f needs %.0f of %.0f" % [place, cash, need, app.size.y])
	check(app.first_size.y <= 594.0, "the window fits above the task bar")
	await close(main)
