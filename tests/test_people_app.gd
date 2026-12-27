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
	equal(app.list.rows[0].cells, PackedStringArray(["Technician", "The " + key,
		UiKit.money(Staff.WAGES[Staff.TECHNICIAN]), "Wants the job"]), "the row")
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
	equal(app.list.rows[1].cells[3], "On the phone", "the state")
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
	equal(app.list.rows[0].cells[3], "Repairs a PC", "the state")
	app.free()


func test_the_night_shift_comes_with_the_hall() -> void:
	var state: GameState = _state()
	var app: PeopleApp = _app(state)
	equal(app.list.rows.size(), 2, "the office")
	check(not app.job_label.text.contains("hall"), app.job_label.text)
	state.open_hall()
	app.refresh()
	equal([app.list.rows.size(), app.list.rows[2].cells[0]], [3, "Night technician"], "the hall")
	check(app.job_label.text.contains("In the hall"), app.job_label.text)
	app.list.select(Staff.NIGHT)
	app._show_desk()
	state.hour = 24 * 3 + 12
	app.hire_button.pressed.emit()
	check(state.person(Staff.NIGHT) != null, "the player hires")
	equal(app.list.rows[2].cells[3], "At home", "at noon")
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
	equal(app.list.rows[2].cells[3], "Ready", "at night")
	app.free()


func test_the_program_comes_with_the_office_and_the_text_has_the_name() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text('{"pc_fixed":{"fact":"{person} is done.","dry":["Oh."],"absurd":["Moths."]}}')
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
	main.free()
	remove_folder(SAVES)
