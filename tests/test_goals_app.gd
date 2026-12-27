extends TestCase
## Tests of the program Goals. The line with the present goal has its test in `test_ui_flow.gd`.


func _state() -> GameState:
	return GameState.create(Catalog.new(), 1)


func _app(state: GameState) -> GoalsApp:
	var app: GoalsApp = GoalsApp.new()
	for id: String in Goals.LIST:
		app.texts[id] = {"name": "The goal " + id, "text": "Do it.", "done": "You did it."}
	app.empty_text = "That was all."
	app.bind(state)
	return app


func test_a_challenge_shows_its_goal_above_the_list() -> void:
	var app: GoalsApp = GoalsApp.new()
	app.bind(GameState.create(Catalog.new(), 7, null, null, GameSetup.of_challenge("sun")))
	var words: String = "$0 of $%d a day, 365 days" % HouseRules.CHALLENGES["sun"]["profit"]
	check(app.challenge_label.visible and app.challenge_label.text.contains(words), app.challenge_label.text)
	app.bind(GameState.create(Catalog.new(), 7))
	check(not app.challenge_label.visible, "the story has no challenge")
	app.free()


func test_all_goals_show_with_their_progress() -> void:
	var state: GameState = _state()
	state.machines.append(Machine.new())
	var app: GoalsApp = _app(state)
	equal(app.list.ids(), Goals.LIST, "the rows")
	equal(app.list.rows[0].cells, PackedStringArray(["The goal second_pc", "1 of 2", ""]), "the first")
	equal(app.list.selected, "second_pc", "the present goal is selected")
	check(app.list.rows[0].is_strong and not app.list.rows[1].is_strong, "only this one is bold")
	equal(app.text_label.text, "Do it.", "what to do")
	near(app.bar.value, 0.5, 0.011, "half of it")
	app.free()


func test_a_goal_that_is_done_has_a_stamp() -> void:
	var state: GameState = _state()
	var app: GoalsApp = _app(state)
	state.goals_done.append("second_pc")
	app.refresh()
	equal(app.list.rows[0].cells[2], GoalsApp.STAMP, "the stamp")
	equal(app.list.rows[0].cells[1], "", "no progress")
	equal(app.text_label.text, "You did it.", "the dry line")
	check(not app.bar.visible and not app.end_label.visible, "no bar")
	state.goals_done.assign(Goals.LIST)
	app.refresh()
	check(app.end_label.visible, "after the last one")
	equal(app.end_label.text, "That was all.", "the text")
	app.free()


func test_the_goals_of_the_office_show_after_the_offer() -> void:
	var state: GameState = _state()
	state.goals_done.assign(Goals.LIST)
	var app: GoalsApp = _app(state)
	check(app.end_label.visible, "all goals of the garage are done")
	state.is_office_offered = true
	app.refresh()
	equal(app.list.ids(), Goals.LIST + Goals.OFFICE, "all goals")
	check(not app.end_label.visible, "this is not the end now")
	app.select("second_pc")
	app.open("")
	equal(app.list.selected, "office", "the present goal shows when the program opens")
	app.free()


func test_the_progress_in_words() -> void:
	var state: GameState = _state()
	state.hour = 8 * 24
	state.ledger.add(5, "income", 28.7)
	equal(GoalWords.progress("day_20", state), "$4.10 of $20", "money")
	state.ledger.add(5, "electricity", -70.0)
	equal(GoalWords.progress("day_20", state), "-$5.90 of $20", "a loss")
	equal(GoalWords.share("day_20", state), 0.0, "a loss is no progress")
	equal(GoalWords.progress("circuit", state), "0 of 1", "a thing")
	check(not GoalWords.progress("day_10000", state).contains("."), "a large goal has no cents: " + GoalWords.progress("day_10000", state))


