extends TestCase
## Tests of the program for the API.

const SAVES: String = "user://test_api_app"

var _answers: Array[Callable] = []


func test_the_program_comes_with_the_hall() -> void:
	var main: Main = (load("res://ui/main.tscn") as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.state.open_office()
	main.advance(0.0)
	var scene: ComputerScene = main.scenes["computer"] as ComputerScene
	scene.refresh()
	check(not scene.desktop.icons["api"].visible, "not in the office")
	main.state.open_hall()
	scene.refresh()
	check(scene.desktop.icons["api"].visible, "with a hall")
	main.free()
	remove_folder(SAVES)


func test_it_says_what_is_missing() -> void:
	var s: GameState = _state(0)
	s.live_model_id = 0
	var app: ApiApp = _app(s)
	check(app.open_button.disabled and app.state_label.text.contains("Release a model"), app.state_label.text)
	s.live_model_id = s.models[0].id
	app.refresh()
	check(app.open_button.disabled and app.state_label.text.contains("No PC in the hall"), app.state_label.text)
	app.free()


func test_it_opens_and_asks_before_it_closes() -> void:
	var s: GameState = _state(1)
	var app: ApiApp = _app(s)
	equal(app.price_field.text, "%.2f" % ApiDesk.market_price(60.0), "the price of the market")
	app.open_button.pressed.emit()
	check(s.api.is_open and app.state_label.text.contains("Kevin answers"), app.state_label.text)
	app.open_button.pressed.emit()
	_answers[0].call(1)
	check(s.api.is_open, "the player said no")
	app.open_button.pressed.emit()
	_answers[1].call(0)
	check(not s.api.is_open and app.outlook_label.text.contains("another company"), app.outlook_label.text)
	app.free()


func test_the_player_sets_the_price() -> void:
	var s: GameState = _state(1)
	var app: ApiApp = _app(s)
	app.enter_price("$12.50")
	equal([s.api.price, app.price_field.text], [12.5, "12.50"], "a price")
	check(app.price_hint.text.contains("higher"), app.price_hint.text)
	app.enter_price("much")
	equal([s.api.price, app.price_field.text], [12.5, "12.50"], "no price")
	check(app.price_hint.text.contains("must be a number"), app.price_hint.text)
	app._steps[0].pressed.emit()
	equal(s.api.price, 12.0, "50 cents less")
	check(not app.price_hint.text.contains("must be"), "the error is gone")
	app.enter_price("0.1")
	app._steps[0].pressed.emit()
	equal(s.api.price, ApiDesk.PRICE_MIN, "never below the lowest price")
	app.free()


func test_the_values_of_a_day() -> void:
	var s: GameState = _state(2)
	var app: ApiApp = _app(s)
	equal(app.answered_label.text, "None yet", "before the first day")
	s.open_api()
	for i: int in 24:
		s.step_hour()
	app.refresh()
	equal(app.answered_label.text, "100 percent", "all requests")
	equal(app.money_label.text, UiKit.money(s.ledger.day_total(40, "api")), "the income is the one of the ledger")
	equal(app.customers_label.text, UiKit.count(roundi(s.api.reach)), "the customers")
	check(app.outlook_label.text.contains("New customers"), app.outlook_label.text)
	app.free()


func test_the_outlook_agrees_with_the_rules() -> void:
	var s: GameState = _state(2)
	s.open_api()
	s.set_api_price(ApiDesk.market_price(60.0))
	var goal: float = ApiDesk.goal(60.0, s.api.price)
	# The size of the customers, the part of the requests with an answer, and a word of the text.
	for row: Array in [[300.0, 1.0, "New customers"], [300.0, 0.8, "nobody new"], [300.0, 0.4, "leave"],
			[goal, 1.0, "All companies"], [goal * 1.2, 1.0, "too high"]]:
		s.api.reach = row[0]
		for hour: int in ApiDesk.DAY:
			s.api.record(hour, s.api.demand(hour) * row[1], 1000.0, 1.0)
		var next: float = s.api.next_reach(60.0, row[1])
		var text: String = ApiApp.outlook(s)
		check(text.contains(row[2]), "%s: %s" % [row, text])
		equal(text.contains("leave"), next < s.api.reach - 0.01, "%s: leaves" % [row])
		equal(text.contains("New customers"), next > s.api.reach + 0.01, "%s: grows" % [row])


## A company with a hall, a model of quality 60, and this many servers that serve it.
func _state(servers: int) -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = 40 * 24
	s.open_office()
	s.open_hall()
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.05
	model.quality = 60.0
	s.models.append(model)
	s.live_model_id = model.id
	for i: int in servers:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			build.place(s.catalog.find({"case": "case_rack"}.get(type, type)))
		for part: Part in build.all_parts():
			s.inventory.append(part.id)
		equal(s.assemble(build, "PC", Site.HALL), "", "a server")
		equal(s.serve(s.machines[-1].id), "", "it serves")
	return s


func _app(s: GameState) -> ApiApp:
	var app: ApiApp = ApiApp.new()
	_answers.clear()
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray, answer: Callable) -> void:
		_answers.append(answer))
	app.bind(s)
	return app
