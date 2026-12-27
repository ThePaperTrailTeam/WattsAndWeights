extends TestCase
## Tests of the program with the events of the world and the reports about the failures.

const SAVES: String = "user://test_logbook_app"


func test_a_new_company_has_an_empty_logbook() -> void:
	var app: LogbookApp = _app(_state())
	equal([app.list.rows.size(), app.badge()], [0, 0], "no event")
	check(not app.name_label.get_parent().get_parent().visible, "no details")
	check(app.effects_label.text.contains("nothing"), app.effects_label.text)
	app.open("reports")
	equal(app.report_list.rows.size(), 0, "no report")
	app.free()


func test_the_player_answers_an_event() -> void:
	var s: GameState = _state()
	s.cash = 10.0
	_begin(s, "power_jump")
	var app: LogbookApp = _app(s)
	equal(app.badge(), 1, "one question")
	check(app.name_label.text.contains("Electricity"), app.name_label.text)
	equal(app.answer_buttons.map(func(one: Button) -> bool: return one.visible), [true, true, false], "two answers")
	check(app.answer_buttons[0].disabled and not app.answer_buttons[0].tooltip_text.is_empty(), "no money for the first one")
	s.cash = 500.0
	app.refresh()
	check(not app.answer_buttons[0].disabled and app.answer_buttons[0].text.contains("$"), app.answer_buttons[0].text)
	var told: Array[int] = [0]
	app.changed.connect(func() -> void: told[0] += 1)
	app.answer_buttons[1].pressed.emit()
	equal([told[0], app.badge()], [1, 0], "the answer")
	check(app.effects_label.text.contains("bill for electricity +22 %"), app.effects_label.text)
	check(app.note_label.text.contains("four cents"), app.note_label.text)
	check(not app.answer_buttons[0].visible, "no second answer")
	app.free()


func test_each_event_fits_in_the_program() -> void:
	var s: GameState = _state()
	s.models.append(_model())
	s.live_model_id = 1
	for event: EventBook.Event in EventBook.standard().events:
		if event.names("{rival}") or event.names("{machine}"):
			continue
		s.events().history.clear()
		s.events().begin_event(s, event, RandomNumberGenerator.new())
		var app: LogbookApp = _app(s)
		check(not (app.name_label.text + app.text_label.text + app.note_label.text).contains("{"), event.id)
		app.free()


func test_the_reports_show_their_lines() -> void:
	var s: GameState = _state()
	s.incidents().mail(s, {"type": "supply_overload", "machine": "PC 1", "watts": 700, "capacity": 600})
	var app: LogbookApp = _app(s)
	app.open("reports")
	check(app.is_at("reports") and not app.is_at("events"), "the page")
	equal(app.report_name.text, "PC 1 shut down", "the title")
	check(app.report_text.text.begins_with("1. PC 1 needed 700 W"), app.report_text.text)
	equal(app.report_text.text.split("\n").size(), 3, "the lines")
	app.free()


func test_the_program_comes_with_the_first_event() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["logbook"].visible, "nothing to read")
	_begin(main.state, "sale")
	scene.refresh()
	check(scene.desktop.icons["logbook"].visible, "with the first event")
	main.free()
	remove_folder(SAVES)


func _begin(s: GameState, id: String) -> void:
	s.events().begin_event(s, s.events().book.find(id), RandomNumberGenerator.new())


func _app(state: GameState) -> LogbookApp:
	var app: LogbookApp = LogbookApp.new()
	app.bind(state)
	return app


func _state() -> GameState:
	return GameState.create(Catalog.new(), 1)


func _model() -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = 1
	model.name = "Test"
	model.quality = 40.0
	return model
