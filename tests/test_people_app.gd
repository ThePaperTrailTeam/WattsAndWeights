extends TestCase
## Tests of the program for the people of the office.

const SAVES: String = "user://test_people_app"

var _answers: Array[Callable] = []


## Each person has a name and texts with the key in them.
func _app(state: GameState) -> PeopleApp:
	var app: PeopleApp = PeopleApp.new()
	for job: String in Staff.all_jobs():
		for key: String in Staff.PEOPLE[job]:
			app.texts[key] = {"name": "The " + key, "letter": "Letter of " + key, "desk": "Desk of " + key}
	_answers.clear()
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray,
			answer: Callable) -> void: _answers.append(answer))
	app.bind(state)
	return app


func _state() -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 5000.0
	state.open_office()
	return state


func test_a_free_desk_shows_the_letter_of_the_person_who_wants_it() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	var key: String = state.applicant(Staff.TECHNICIAN)
	equal(app.list.rows[0].cells, PackedStringArray(["Technician", "Nobody", "", "", "", "3 letters"]), "the row")
	check(app.name_label.text.contains("The " + key), app.name_label.text)
	check(app.hire_button.text.contains(UiKit.money(Staff.WAGES[Staff.TECHNICIAN])), app.hire_button.text)
	equal(app.letter_label.text, "Letter of " + key, "the letter")
	check(app.hire_button.visible and not app.hire_button.disabled and not app.go_button.visible, "the player can hire")
	app.free()


func test_the_player_hires_and_lets_go_after_a_question() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	app.list.select(Staff.SALES)
	app._show_desk()
	var key: String = state.applicant(Staff.SALES)
	app.hire_button.pressed.emit()
	equal(state.person(Staff.SALES).key, key, "the person of the letter")
	equal(app.list.rows[1].cells[5], "On the phone", "the state")
	equal(app.letter_label.text, "Desk of " + key, "the desk")
	check(app.wage_label.text.contains(UiKit.money(Staff.WAGES[Staff.SALES])), app.wage_label.text)
	check(app.go_button.visible and not app.hire_button.visible, "the button")
	app.go_button.pressed.emit()
	_answers[0].call(1)
	check(state.person(Staff.SALES) != null, "the player said no")
	app.go_button.pressed.emit()
	_answers[1].call(0)
	check(state.person(Staff.SALES) == null, "the desk is free")
	check(app.letter_label.text != "Letter of " + key, "a letter of another person")
	app.free()


func test_the_technician_says_what_is_missing() -> void:
	var state: GameState = _state()
	state.catalog.add(TestParts.make("gpu"))
	state.hire(Staff.TECHNICIAN)
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.name = "PC 7"
	machine.dead_part = state.catalog.of_type("gpu")[0].id
	machine.site_id = Site.OFFICE
	var app: PeopleApp = _app(state)
	check(app.state_label.text.contains("No PC waits for a repair"), app.state_label.text)
	state.machines.append(machine)
	app.refresh()
	check(app.state_label.text.contains("PC 7 waits for a spare part"), app.state_label.text)
	state.inventory.append(machine.dead_part)
	app.refresh()
	check(app.state_label.text.contains("next PC is PC 7"), app.state_label.text)
	state.person(Staff.TECHNICIAN).machine_id = machine.id
	state.person(Staff.TECHNICIAN).work_hours = 2
	app.refresh()
	check(app.state_label.text.contains("hour 2 of 4"), app.state_label.text)
	equal(app.list.rows[0].cells[5], "Repairs a PC", "the state")
	app.free()


func test_the_player_reads_all_letters_and_hires_one() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	app.open(Staff.LAWYER)
	var keys: Array[String] = state.applicants(Staff.LAWYER)
	app.next_button.pressed.emit()
	equal(app.letter_label.text, "Letter of " + keys[1], "the second letter")
	check(app.skill_label.text.contains("The skill is"), app.skill_label.text)
	app.hire_button.pressed.emit()
	equal(state.person(Staff.LAWYER).key, keys[1], "the person of this letter")
	check(not app.next_button.visible, "no more letters")
	app.free()


func test_the_player_changes_a_wage_and_sees_the_reason() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	app.open(Staff.SALES)
	app.hire_button.pressed.emit()
	app.more_button.pressed.emit()
	near(state.person(Staff.SALES).wage, 132.0, 1e-9, "ten percent more")
	check(app.skill_label.text.contains("above the usual one"), app.skill_label.text)
	for index: int in 40:
		app.less_button.pressed.emit()
	near(state.person(Staff.SALES).wage, 60.0, 1e-9, "the least wage")
	check(app.less_button.disabled and app.skill_label.text.contains("pay more"), app.skill_label.text)
	app.free()


func test_an_offer_waits_for_an_answer() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	state.hire(Staff.SUPPORT, "mabel")
	app.open(Staff.SUPPORT)
	check(not app.offer_panel.visible and app.badge() == 0, "no offer")
	check(state.crew().job_offer(state, state.person(Staff.SUPPORT), "Everdawn", 500.0), "an offer")
	app.refresh()
	check(app.offer_panel.visible and app.offer_label.text.contains("Everdawn"), app.offer_label.text)
	equal([app.badge(), app.list.rows[4].cells[5]], [1, "Has an offer"], "the badge")
	app.pay_button.pressed.emit()
	near(state.person(Staff.SUPPORT).wage, 500.0, 1e-9, "the new wage")
	check(not app.offer_panel.visible and app.badge() == 0, "the answer")
	app.free()


func test_a_person_takes_a_task_after_the_player_did_it() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	check(not app.help_checks[Crew.BREAKER].visible, "nobody is there")
	state.hire(Staff.TECHNICIAN)
	app.refresh()
	check(app.help_checks[Crew.BREAKER].visible and app.help_checks[Crew.BREAKER].disabled, "not yet")
	check(app.help_labels[Crew.BREAKER].visible and app.help_labels[Crew.BREAKER].text.contains("5 more times"), app.help_labels[Crew.BREAKER].text)
	for index: int in Crew.BY_HAND[Crew.BREAKER]:
		state.crew().did(Crew.BREAKER, state.hour)
	app._show_desk()
	check(not app.help_checks[Crew.BREAKER].disabled, "now")
	app.help_checks[Crew.BREAKER].button_pressed = true
	equal(state.crew().helped, [Crew.BREAKER] as Array[String], "the technician does it")
	app.help_checks[Crew.BREAKER].button_pressed = false
	check(state.crew().helped.is_empty(), "the player does it again")
	check(app.help_checks[Crew.DUST].visible and app.help_checks[Crew.DUST].disabled, "each task has its own line")
	check(not app.help_checks[Crew.PRICE].visible, "a task of a different job")
	app.free()


func test_the_night_shift_comes_with_the_hall() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	equal(app.list.rows.size(), 7, "the office")
	check(not app.job_label.text.contains("hall"), app.job_label.text)
	state.open_hall()
	app.refresh()
	equal([app.list.rows.size(), app.list.rows[7].cells[0]], [8, "Night technician"], "the hall")
	check(app.job_label.text.contains("In the hall"), app.job_label.text)
	app.list.select(Staff.NIGHT)
	app._show_desk()
	state.hour = 24 * 3 + 12
	app.hire_button.pressed.emit()
	check(state.person(Staff.NIGHT) != null, "the player hires")
	equal(app.list.rows[7].cells[5], "At home", "at noon")
	state.catalog.add(TestParts.make("gpu"))
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.name = "Server 3"
	machine.dead_part = state.catalog.of_type("gpu")[0].id
	machine.site_id = Site.HALL
	state.machines.append(machine)
	app.refresh()
	check(app.state_label.text.contains("Server 3 waits until 20:00"), app.state_label.text)
	state.hour += 9
	app.refresh()
	check(app.state_label.text.contains("Server 3 waits for a spare part"), app.state_label.text)
	equal(app.list.rows[7].cells[5], "Ready", "at night")
	app.free()


func test_the_program_comes_with_the_office_and_the_text_has_the_name() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text('{"pc_fixed":{"fact":"{person} is done.","dry":["Oh."],"absurd":["Moths."]},"person_offer":{"fact":"Your {job} has an offer.","dry":["Oh."],"absurd":["Moths."]}}')
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var computer: ComputerScene = main.scenes["computer"] as ComputerScene
	check(not computer.desktop.icons["people"].visible, "not in the garage")
	main.state.open_office()
	computer.refresh()
	check(computer.desktop.icons["people"].visible, "after the move")
	computer.people.texts = {"bram": {"name": "Bram K."}}
	main.state.happened.emit({
		"type": "pc_fixed", "hour": 1, "machine": "PC 1", "machine_id": 1, "part": "A card", "person": "bram"})
	equal(main.notices.card(0).fact, "Bram K. is done.", "the name in the text")
	main.state.hire(Staff.LAWYER, "priya")
	main.state.crew().job_offer(main.state, main.state.person(Staff.LAWYER), "Everdawn", 900.0)
	main.state.step_hour()
	check(main.notices.card(main.notices.card_count() - 1).fact.contains("Your lawyer has an offer"), "the job in the text")
	main.free()
	remove_folder(SAVES)
