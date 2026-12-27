extends TestCase
## Tests of the program with the owners of the company.

const SAVES: String = "user://test_shares_app"
const DAY_100: int = 100 * 24

var _answers: Array[Callable] = []
var _questions: PackedStringArray = PackedStringArray()


func test_a_company_with_one_owner() -> void:
	var app: SharesApp = _app(_state())
	equal([app.list.rows.size(), app.badge()], [1, 0], "only the player")
	check(app.state_label.text.contains("100 %"), app.state_label.text)
	check(not app.sign_button.visible and not app.back_button.visible, "nothing to sign")
	check(not app.rescue_label.visible, "no rescue")
	app.free()


func test_the_player_signs_an_offer() -> void:
	var s: GameState = _state()
	_offer(s, "angel")
	var app: SharesApp = _app(s)
	equal([app.list.selected, app.badge()], [SharesApp.OFFER, 1], "the offer comes first")
	equal(app.values.slice(0, 3).map(func(label: Label) -> String: return label.text), ["$5,000", "12 %", "88 %"], "the values")
	app.sign_button.pressed.emit()
	check(s.investors().shares.is_empty(), "a question first")
	for part: String in ["12 %", "88 %", "$5,000", "Winslow Tarr"]:
		check(_questions[0].contains(part), "%s in: %s" % [part, _questions[0]])
	check(not _questions[0].contains("send you away"), "the player keeps the control")
	_answers[0].call(1)
	check(s.investors().shares.is_empty(), "the player said no")
	app.sign_button.pressed.emit()
	_answers[1].call(0)
	near(s.investors().own_part(), 0.88, 1e-9, "signed")
	equal([app.list.selected, app.back_button.visible, app.sign_button.visible], ["angel", true, false], "the new owner")
	app.free()


func test_the_question_warns_before_the_control_is_gone() -> void:
	var s: GameState = _state()
	_own(s, "aunt", 0.45)
	_offer(s, "angel")
	var app: SharesApp = _app(s)
	check(app.hint_label.text.contains("second missed date costs you the company"), app.hint_label.text)
	app.sign_button.pressed.emit()
	check(_questions[0].contains("send you away"), _questions[0])
	_answers[0].call(0)
	check(app.state_label.text.contains("less than a half"), app.state_label.text)
	app.free()


func test_the_player_refuses() -> void:
	var s: GameState = _state()
	_offer(s, "aunt")
	var app: SharesApp = _app(s)
	app.refuse_button.pressed.emit()
	equal([s.investors().offer_id, app.list.rows.size(), app.badge()], ["", 1, 0], "no offer")
	app.free()


func test_the_player_buys_a_part_back() -> void:
	var s: GameState = _state()
	_own(s, "aunt", 0.08)
	s.cash = 0.0
	var app: SharesApp = _app(s)
	app.list.select("aunt")
	app._show_owner()
	check(app.back_button.disabled and app.back_button.tooltip_text.contains("more"), "too little cash")
	s.cash = 90000.0
	app.refresh()
	check(not app.back_button.disabled, "enough cash")
	app.back_button.pressed.emit()
	_answers[0].call(0)
	equal([s.investors().own_part(), app.list.rows.size()], [1.0, 1], "alone again")
	app.free()


func test_each_investor_fits_in_the_program() -> void:
	for one: InvestorBook.Investor in InvestorBook.standard().investors:
		var s: GameState = _state()
		_offer(s, one.id)
		var app: SharesApp = _app(s)
		equal(app.name_label.text, one.name, one.id)
		s.investors().sign_offer(s)
		app.refresh()
		equal(app.list.rows.size(), 2, one.id)
		app.free()


func test_the_program_shows_the_last_day_of_a_company() -> void:
	var s: GameState = _state()
	s.rescue().is_on = true
	s.rescue().left = 240
	var app: SharesApp = _app(s)
	check(app.rescue_label.visible and app.rescue_label.text.contains(GameState.date_of(s.hour + 240)), app.rescue_label.text)
	s.cash = -5.0
	var alert: Array = Alerts.list(s).filter(func(a: Alerts.Alert) -> bool: return a.kind == "cash")
	check(alert[0].text.contains(GameState.date_of(s.hour + 240)), alert[0].text)
	app.free()


func test_the_program_comes_with_the_first_offer() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["shares"].visible, "nobody asked")
	_offer(main.state, "aunt")
	scene.refresh()
	check(scene.desktop.icons["shares"].visible, "with the first offer")
	main.state.investors().refuse_offer(main.state)
	scene.refresh()
	check(scene.desktop.icons["shares"].visible, "it stays")
	main.free()
	remove_folder(SAVES)


func _offer(s: GameState, id: String) -> void:
	s.investors().offer_id = id
	s.investors().offer_cash = 5000.0
	s.investors().offer_until = s.hour + 240


func _own(s: GameState, id: String, part: float) -> void:
	var one: Investors.Share = Investors.Share.new()
	one.id = id
	one.part = part
	s.investors().shares.append(one)


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.hour = DAY_100
	return s


func _app(s: GameState) -> SharesApp:
	var app: SharesApp = SharesApp.new()
	_answers.clear()
	_questions.clear()
	app.asked.connect(func(_head: String, text: String, _buttons: PackedStringArray, answer: Callable) -> void:
		_questions.append(text)
		_answers.append(answer))
	app.bind(s)
	return app
