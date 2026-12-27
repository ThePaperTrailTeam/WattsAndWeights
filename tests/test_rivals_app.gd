extends TestCase
## Tests of the program for the rivals.

const SAVES: String = "user://test_rivals_app"

var _answers: Array[Callable] = []
var _questions: PackedStringArray = PackedStringArray()


func _state(quality: float = 40.0) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	state.cash = 5000.0
	_add_model(state, "Kevin", quality)
	state.release(state.models[0].id)
	return state


func _add_model(state: GameState, name: String, quality: float) -> AiModel:
	var model: AiModel = AiModel.new()
	model.id = state._take_id()
	model.name = name
	model.params_b = 0.05
	model.quality = quality
	state.models.append(model)
	return model


func _app(state: GameState) -> RivalsApp:
	var app: RivalsApp = RivalsApp.new()
	_answers.clear()
	_questions.clear()
	app.asked.connect(func(_head: String, text: String, _buttons: PackedStringArray, answer: Callable) -> void:
		_questions.append(text)
		_answers.append(answer))
	app.bind(state)
	return app


func _pick(list: OsList, id: String) -> void:
	list.select(id)
	list.picked.emit(id)


func _row(list: OsList, id: String) -> PackedStringArray:
	return list.rows[list.index_of(id)].cells


func test_the_program_comes_with_the_first_dollar() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["rivals"].visible, "not on the first day")
	main.state.earned = 1.0
	scene.refresh()
	check(scene.desktop.icons["rivals"].visible, "with the first dollar")
	main.free()
	remove_folder(SAVES)


func test_the_table_has_all_companies_and_the_player() -> void:
	var s: GameState = _state()
	var app: RivalsApp = _app(s)
	equal(app.companies.rows.size(), s.rivals().list.size() + 1, "the rows")
	var you: PackedStringArray = _row(app.companies, RivalsApp.YOU)
	equal([you[0], you[1], you[2]], ["You", "Kevin", "40"], "your row")
	equal(_row(app.companies, "openfield")[3], "Free", "an open model has no price")
	equal(_row(app.companies, "quickdraw")[2], str(roundi(s.rivals().find("quickdraw").told_quality())), "what the company says")
	equal(app.companies.selected, RivalsApp.YOU, "the player is selected first")
	check(not app.report_button.visible and not app.partner_button.visible, "no report about yourself")
	app.free()


func test_a_report_shows_what_the_company_hides() -> void:
	var s: GameState = _state()
	var app: RivalsApp = _app(s)
	var rival: Rival = s.rivals().find("quickdraw")
	_pick(app.companies, "quickdraw")
	equal(_row(app.companies, "quickdraw")[4], "?", "no users before the report")
	check(not app.report_label.text.contains("true quality of its model is"), app.report_label.text)
	var cash: float = s.cash
	app.report_button.pressed.emit()
	check(s.cash < cash and s.rivals().has_report(s, "quickdraw"), "the report")
	equal(_row(app.companies, "quickdraw")[4], UiKit.count(roundi(rival.users)), "the users")
	check(app.report_label.text.contains("is %d." % roundi(rival.quality)), app.report_label.text)
	check(app.report_button.disabled, "one report is enough")
	app.free()


func test_a_partnership_asks_first_and_says_why_not() -> void:
	var s: GameState = _state()
	var app: RivalsApp = _app(s)
	_pick(app.companies, "everdawn")
	check(app.partner_button.disabled and app.reason_label.text.contains("fame"), app.reason_label.text)
	_pick(app.companies, "garage_2")
	check(not app.partner_button.disabled, app.reason_label.text)
	app.partner_button.pressed.emit()
	equal(s.rivals().partner_id, "", "a question first")
	_answers[0].call(1)
	equal(s.rivals().partner_id, "", "the player said no")
	app.partner_button.pressed.emit()
	_answers[1].call(0)
	equal(s.rivals().partner_id, "garage_2", "the partner")
	equal(_row(app.companies, "garage_2")[5], "Partner", "the state")
	check(app.reason_label.text.contains("until"), app.reason_label.text)
	app.free()


func test_a_letter_stands_above_the_pages_until_the_player_pays() -> void:
	var s: GameState = _state()
	var app: RivalsApp = _app(s)
	check(not app.letter.visible and app.badge() == 0, "no letter")
	var rivals: Rivals = s.rivals()
	rivals.letter_from = "lantern"
	rivals.letter_cost = 300.0
	rivals.letter_until = s.hour + 100
	s.cash = 299.0
	app.refresh()
	check(app.letter.visible and app.badge() == 1, "the letter")
	for part: String in ["Lantern Research", "$300", "$600"]:
		check(app.letter_label.text.contains(part), "%s in: %s" % [part, app.letter_label.text])
	check(app.pay_button.disabled, "too little cash")
	s.cash = 1000.0
	app.refresh()
	app.pay_button.pressed.emit()
	_answers[0].call(0)
	equal([rivals.letter_from, s.cash], ["", 700.0], "paid")
	check(not app.letter.visible, "the letter is gone")
	app.free()


func test_the_users_of_the_groups_are_all_users() -> void:
	var s: GameState = _state()
	s.users = 0.0
	var app: RivalsApp = _app(s)
	app.open("users")
	check(app.is_at("users") and not app.is_at("companies"), "the page")
	equal(app.groups.rows.size(), Crowd.all().size(), "the groups")
	for row: OsList.Row in app.groups.rows:
		equal(row.cells[1], "0", "no users")
		check(RivalsApp.TASTES.has(row.id), "what %s looks at" % row.id)
	app.free()


func test_the_name_page_has_the_free_plan_and_the_free_models() -> void:
	var s: GameState = _state()
	var old: AiModel = _add_model(s, "Uncle", 30.0)
	var app: RivalsApp = _app(s)
	app.open("name")
	equal(app.fame_label.text, "10 of 100", "the fame")
	app.plan_button.pressed.emit()
	check(s.rivals().has_free_plan and app.plan_button.text.begins_with("End"), "the free plan")
	app.plan_button.pressed.emit()
	check(not s.rivals().has_free_plan, "and its end")
	_pick(app.own_models, str(s.live_model_id))
	check(app.open_button.disabled, "not the model on sale")
	_pick(app.own_models, str(old.id))
	app.open_button.pressed.emit()
	_answers[0].call(0)
	check(s.rivals().opened.has(old.id), "the model is free")
	equal(_row(app.own_models, str(old.id))[3], "Free for all", "the state")
	equal(app.reasons.rows.size(), 2, "the fame and the trust")
	app.free()


func test_a_closed_company_has_no_keys() -> void:
	var s: GameState = _state()
	var rival: Rival = s.rivals().find("quickdraw")
	rival.is_closed = true
	rival.closed_hour = 24
	var app: RivalsApp = _app(s)
	_pick(app.companies, "quickdraw")
	equal(_row(app.companies, "quickdraw")[5], "Closed", "the state")
	check(not app.report_button.visible and app.about_label.text.contains(GameState.date_of(24)), app.about_label.text)
	app.free()
