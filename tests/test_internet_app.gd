extends TestCase
## Tests of the program Internet, and of the places that show the limits of the line.

const DAY: int = 24


func _state() -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1, ItemCatalog.from_text(
			'[{"id":"switch","kind":"garage","name":"Switch","price":60,"ports":8}]'), TestLines.three())
	state.cash = 1000.0
	return state


func _app(state: GameState) -> InternetApp:
	var app: InternetApp = InternetApp.new()
	app.bind(state)
	return app


func _add_server(state: GameState) -> Machine:
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.name = "Rig"
	machine.job = Machine.Job.SERVE
	state.machines.append(machine)
	return machine


func _run_until(state: GameState, condition: Callable) -> void:
	for hour: int in 60 * DAY:
		if condition.call():
			return
		state.step_hour()
	check(false, "it does not come in 60 days")


func test_the_program_shows_the_line_of_now() -> void:
	var state: GameState = _state()
	_add_server(state)
	var app: InternetApp = _app(state)
	equal(app.line_label.text, "Test small, Small", "the line")
	equal(app.state_label.text, "The line works.", "its state")
	equal(app.users_label.text, "0 of 10", "the users")
	equal(app.ports_label.text, "1 of 4", "the ports")
	equal(app.fee_label.text, "$72.00", "the fee")
	equal(app.list.ids(), ["small", "middle", "large", "second"] as Array[String], "all lines")
	equal(app.list.rows[0].cells[4], "Your line", "the present one")
	equal(app.list.selected, "small", "it is selected")
	check(not app.button.visible, "nothing to order")
	equal(app.list.rows[3].cells[0], "Test second, Second (second line)", "the second line says what it is")
	app.select("middle")
	check(app.button.visible, "another line has an order")
	app.free()


func test_an_order_from_the_program() -> void:
	var state: GameState = _state()
	var app: InternetApp = _app(state)
	var orders: Array[bool] = []
	app.ordered.connect(func() -> void: orders.append(true))
	app.select("middle")
	check(app.detail_label.text.contains("20 users") and app.detail_label.text.contains("$50.00"), app.detail_label.text)
	app.button.pressed.emit()
	equal([state.cash, state.internet.ordered_id, orders.size()], [950.0, "middle", 1], "the order")
	equal(app.list.rows[1].cells[4], "From 08:00", "it waits for the morning")
	app.select("large")
	check(app.button.disabled and not app.reason_label.text.is_empty(), "one order at a time")
	_run_until(state, func() -> bool: return state.hour == 8)
	app.refresh()
	equal(app.line_label.text, "Test middle, Middle", "the new line")
	app.free()


func test_a_line_that_costs_too_much() -> void:
	var state: GameState = _state()
	state.cash = 20.0
	var app: InternetApp = _app(state)
	app.select("large")
	check(app.button.disabled and app.reason_label.text.contains("80"), app.reason_label.text)
	state.cash = 100.0
	app.refresh()
	check(not app.button.disabled and not app.reason_label.visible, "with the cash")
	app.free()


func test_the_second_line_starts_and_ends() -> void:
	var state: GameState = _state()
	var app: InternetApp = _app(state)
	app.select("second")
	app.button.pressed.emit()
	equal(app.list.rows[3].cells[4], "From 08:00", "ordered")
	_run_until(state, func() -> bool: return state.internet.has_second)
	app.refresh()
	equal([app.list.rows[3].cells[4], app.button.text], ["Your second", "End the second line"], "it works")
	equal(app.fee_label.text, "$108.00", "both fees")
	_run_until(state, func() -> bool: return state.internet.is_out())
	app.refresh()
	check(app.state_label.text.contains("Test second carries"), app.state_label.text)
	app.button.pressed.emit()
	equal(app.list.rows[3].cells[4], "Ends 08:00", "it ends")
	app.free()


func test_an_outage_shows_in_the_program_and_in_the_alerts() -> void:
	var state: GameState = _state()
	var app: InternetApp = _app(state)
	_run_until(state, func() -> bool: return state.internet.is_out())
	app.refresh()
	var until: String = "%02d:00" % (state.internet.out_until % DAY)
	check(app.state_label.text.contains(until), app.state_label.text)
	equal(app.users_label.text, "0 of 0", "the line carries nobody")
	var alerts: Array[Alerts.Alert] = Alerts.list(state)
	equal(alerts.map(func(a: Alerts.Alert) -> String: return a.kind), ["line"], "one alert")
	check(alerts[0].text.contains(until) and not alerts[0].is_red, alerts[0].text)
	equal(alerts[0].path, "computer/internet", "the place")
	_run_until(state, func() -> bool: return not state.internet.is_out())
	equal(Alerts.list(state).size(), 0, "it ends with the outage")
	app.free()


# ---------------------------------------------------------------- the models and the paper

## A game in which 40 people want a model, and one PC can serve many of them.
func _selling() -> GameState:
	var state: GameState = _state()
	for type: String in PcBuild.SLOTS:
		state.catalog.add(TestParts.make(type, {"launch": "2019-01-01"}))
	var model: AiModel = AiModel.new()
	model.id = state._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 10.0
	state.models.append(model)
	state.release(model.id)
	state.set_price(state.fair_price())
	_build(state)
	return state


func _build(state: GameState) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Rig"), "", "a PC")
	return state.machines[-1]


func test_the_models_show_the_three_numbers_and_the_limit() -> void:
	var state: GameState = _selling()
	var app: ModelsApp = ModelsApp.new()
	app.bind(state)
	equal(app.limit_label.text, "Your PCs", "no PC serves")
	state.serve(state.machines[0].id)
	app.refresh()
	equal([app.target_label.text, app.capacity_label.text, app.line_label.text],
			["100", UiKit.count(floori(state.capacity())), "10"], "the numbers")
	equal(app.limit_label.text, "The internet line", "the smallest one")
	check(app.price_hint.text.contains("line"), app.price_hint.text)
	check(app.line_button.visible, "the way to the program")
	var paths: Array[String] = []
	app.go_wanted.connect(func(path: String) -> void: paths.append(path))
	app.line_button.pressed.emit()
	equal(paths, ["computer/internet"] as Array[String], "the path")
	state.internet.plan_id = "large"
	state.price = 16.0
	app.refresh()
	equal(app.limit_label.text, "The demand", "a larger line and a high price")
	check(not app.line_button.visible, "no better line is necessary")
	app.free()


func test_the_models_say_that_the_line_is_out() -> void:
	var state: GameState = _selling()
	state.serve(state.machines[0].id)
	state.internet.out_until = state.hour + 5
	var app: ModelsApp = ModelsApp.new()
	app.bind(state)
	equal(app.line_label.text, "0", "the line")
	check(app.price_hint.text.contains("out"), app.price_hint.text)
	app.free()


func test_the_paper_says_that_no_port_is_free() -> void:
	var state: GameState = _selling()
	for count: int in 4:
		_build(state)
	equal(JobPaper.short_reason(state, state.machines[4], true), "", "a free port")
	for index: int in 4:
		equal(state.serve(state.machines[index].id), "", "serve")
	equal(JobPaper.short_reason(state, state.machines[4], true), "no free port", "four PCs serve")
	equal(JobPaper.short_reason(state, state.machines[4], false), "", "it can still train")
	state.buy_item("switch")
	equal(JobPaper.short_reason(state, state.machines[4], true), "", "with a switch")


func test_the_paper_knows_the_limit_of_the_line() -> void:
	var state: GameState = _selling()
	_build(state)
	state.serve(state.machines[0].id)
	state.internet.plan_id = "small"
	var paper: JobPaper = JobPaper.new()
	paper.bind(state)
	paper.show_machine(state.machines[1].id)
	equal(paper.serve_key.detail, "not needed", "one PC fills the line")
	check(paper.serve_key.tooltip_text.contains("line"), paper.serve_key.tooltip_text)
	paper.free()


func test_the_store_shows_the_ports() -> void:
	var state: GameState = _state()
	var app: StoreApp = StoreApp.new()
	app.bind(state)
	app.select("switch")
	check(app.facts_label.text.contains("Ports of the router: 4 now, 12 with it"), app.facts_label.text)
	app.free()


func test_the_note_leads_to_a_better_line() -> void:
	var state: GameState = _selling()
	_build(state)
	state.serve(state.machines[0].id)
	var guide: GuideLine = GuideLine.new()
	guide.refresh(state, 1, {"price": true}, false)
	equal([guide.step, guide.path], ["line", "computer/internet"], "the line is the limit")
	state.order_line("large")
	guide.refresh(state, 1, {"price": true}, false)
	equal(guide.step, "better", "after the order, the model is the next step")
