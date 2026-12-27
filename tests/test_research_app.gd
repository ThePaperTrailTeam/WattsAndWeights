extends TestCase
## Tests of the program with the board of the research.


func _state() -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 5000.0
	state.open_office()
	return state


func _app(state: GameState) -> ResearchApp:
	var app: ResearchApp = ResearchApp.new()
	app.bind(state)
	return app


func test_the_board_has_all_steps_and_their_words() -> void:
	var app: ResearchApp = _app(_state())
	equal(app.steps.size(), 25, "the steps")
	for name: String in GameState.EFFECTS:
		check(ResearchApp.WORDS.has(name), "no word for %s" % name)
	for step: ResearchBook.Step in ResearchBook.standard().all():
		check(not ResearchApp.effects_text(step).is_empty(), "%s says what it does" % step.id)
	app.free()


func test_the_player_starts_a_step() -> void:
	var state: GameState = _state()
	var app: ResearchApp = _app(state)
	equal(app.selected, "mixed", "the first step")
	check(app.points_label.text.contains("no research is in work"), app.points_label.text)
	app.open("checkpoints")
	check(app.start_button.disabled and app.reason_label.text.contains("Mixed precision"), app.reason_label.text)
	app.open("mixed")
	app.start_button.pressed.emit()
	equal(state.lab().topic, "mixed", "in work")
	check(app.start_button.disabled and app.steps["mixed"].text.contains("In work"), app.steps["mixed"].text)
	state.lab().add(4.0)
	app.refresh()
	near(app.bar.value, 4.0, 0.01, "the bar")
	state.lab().add(6.0)
	state.step_hour()
	app.refresh()
	check(app.steps["mixed"].text.contains("Ready") and not app.start_button.visible, app.steps["mixed"].text)
	app.free()


func test_the_badge_says_that_points_wait() -> void:
	var state: GameState = _state()
	var app: ResearchApp = _app(state)
	equal(app.badge(), 0, "no points")
	state.lab().add(10.0)
	equal(app.badge(), 1, "a step can start")
	state.lab().start(state, "mixed")
	equal(app.badge(), 0, "it runs")
	app.free()


func test_a_researcher_gives_the_days_to_the_end() -> void:
	var state: GameState = _state()
	state.hire(Staff.RESEARCHER, "ingeborg")
	state.person(Staff.RESEARCHER).skill = 2
	state.lab().start(state, "mixed")
	var app: ResearchApp = _app(state)
	check(app.points_label.text.contains("10 days") and app.points_label.text.contains("1.0 points a day"), app.points_label.text)
	app.free()
