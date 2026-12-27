extends TestCase
## Tests of the finances. Each sum on the screen is the sum of the ledger.

const PAST: String = "2019-01-31"
const DAY: int = 24


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	return GameState.create(catalog, 1, null, TestLines.unlimited())


func _app(state: GameState) -> FinancesApp:
	var app: FinancesApp = FinancesApp.new()
	app.bind(state)
	return app


## Writes money into the ledger and the cash together, as the game does.
func _pay(state: GameState, day: int, kind: String, amount: float) -> void:
	state.ledger.add(day, kind, amount)
	state.cash += amount


## Some money on each day of a game of 200 days.
func _long_game() -> GameState:
	var state: GameState = _state()
	for day: int in 200:
		_pay(state, day, "income", 10.0 + float(day) * 0.37)
		_pay(state, day, "electricity", -3.0 - float(day % 7) * 0.41)
		if day % 9 == 0:
			_pay(state, day, "parts", -120.0)
		if day % 31 == 5:
			_pay(state, day, "sales", 61.2)
		if day % 50 == 3:
			_pay(state, day, "items", -15.0)
	state.hour = 199 * DAY + 13
	return state


func _machine(state: GameState, name: String, bandwidth: float, watts: float) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(TestParts.make(type, {} if type != "gpu" else {
			"bandwidth_gbs": bandwidth, "watts": watts}))
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.name = name
	machine.build = build
	state.machines.append(machine)
	return machine


func _sell_a_model(state: GameState) -> void:
	var model: AiModel = AiModel.new()
	model.id = state._take_id()
	model.name = "Kevin"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 40.0
	state.models.append(model)
	equal(state.release(model.id), "", "release")


func test_each_sum_is_the_sum_of_the_ledger() -> void:
	var state: GameState = _long_game()
	var app: FinancesApp = _app(state)
	# The day 199 is 18 July 2020, so the month starts on the day 182.
	equal(state.date_text(), "18 July 2020", "the date of the test")
	var starts: Array[int] = [199, 182, 110]
	for kind: String in MoneyReport.kinds(state):
		for column: int in 3:
			var want: float = 0.0
			for entry: Dictionary in state.ledger.to_list():
				if int(entry["day"]) >= starts[column]:
					want += entry.get(kind, 0.0)
			equal(app.cell(kind, column), MoneyReport.signed(want), "%s, column %d" % [kind, column])
	for column: int in 3:
		var total: float = 0.0
		for entry: Dictionary in state.ledger.to_list():
			if int(entry["day"]) >= starts[column]:
				for kind: String in Ledger.KINDS:
					total += entry.get(kind, 0.0)
		equal(app.cell("total", column), MoneyReport.signed(total), "the total of column %d" % column)
	check(app.table.columns[2].title.contains("July"), "the name of the month")
	app.free()


func test_each_kind_of_money_has_a_name_and_a_row_that_shows() -> void:
	var app: FinancesApp = _app(_long_game())
	for kind: String in Ledger.KINDS:
		check(FinancesApp.NAMES.has(kind), "a name for %s" % kind)
	app.table.size = app.table.custom_minimum_size
	check(app.table.visible_count() >= app.table.rows.size(), "all rows show")
	app.free()


func test_the_first_day_of_a_month_starts_a_new_sum() -> void:
	var state: GameState = _state()
	_pay(state, 30, "income", 40.0)
	_pay(state, 31, "income", 7.0)
	state.hour = 31 * DAY
	var app: FinancesApp = _app(state)
	equal(app.cell("income", 0), "$7.00", "today")
	equal(app.cell("income", 1), "$7.00", "February has one day")
	equal(app.cell("income", 2), "$47.00", "90 days have both")
	app.free()


func test_the_chart_ends_at_the_cash_of_the_player() -> void:
	var state: GameState = _long_game()
	var bars: PackedFloat64Array = MoneyReport.cash_by_day(state)
	equal(bars.size(), 90, "90 days")
	near(bars[-1], state.cash, 0.001, "today")
	for index: int in range(1, bars.size()):
		var change: float = 0.0
		for kind: String in Ledger.KINDS:
			change += state.ledger.day_total(110 + index, kind)
		near(bars[index] - bars[index - 1], change, 0.001, "the change of day %d" % (110 + index))


func test_an_empty_ledger_has_words_and_no_fault() -> void:
	var state: GameState = _state()
	equal(state.ledger.days().size(), 0, "the ledger is empty")
	var app: FinancesApp = _app(state)
	for column: int in 3:
		equal(app.cell("total", column), "$0.00", "nothing in column %d" % column)
	equal(MoneyReport.cash_by_day(state).size(), 1, "the cash of today")
	check(not app.last_label.text.contains("nan") and not app.last_label.text.contains("inf"),
			app.last_label.text)
	check(app.last_label.text.contains("does not change"), app.last_label.text)
	check(app.machines.empty_text.contains("serves"), "no machine serves")
	app.free()


func test_the_days_that_the_cash_lasts() -> void:
	var state: GameState = _state()
	state.cash = 240.0
	state.cost_per_hour = 1.0
	equal(MoneyReport.days_left(state), 10.0, "one dollar in each hour")
	var app: FinancesApp = _app(state)
	check(app.last_label.text.contains("10 days"), app.last_label.text)
	state.cost_per_hour = 200.0
	state.hour += 1
	app.refresh()
	check(app.last_label.text.contains("less than 2 days"), app.last_label.text)
	state.income_per_hour = 300.0
	state.hour += 1
	app.refresh()
	equal(MoneyReport.days_left(state), INF, "a profit has no end")
	check(app.last_label.text.contains("grows"), app.last_label.text)
	for digit: int in 10:
		check(not app.last_label.text.contains(str(digit)), "words, and no number: " + app.last_label.text)
	state.income_per_hour = 0.0
	state.cash = -5.0
	state.hour += 1
	app.refresh()
	check(app.last_label.text.contains("no cash"), app.last_label.text)
	app.free()


func test_the_internet_is_a_cost() -> void:
	var state: GameState = _state()
	state.internet = Internet.create(TestLines.three())
	state.cash = 24.0
	near(MoneyReport.days_left(state), 10.0, 1e-9, "0.1 dollars each hour")
	state.step_hour()
	var app: FinancesApp = _app(state)
	equal(app.cell("internet", 0), "-$0.10", "the fee of one hour")
	check(app.last_label.text.contains("9 days"), app.last_label.text)
	app.free()


func test_a_day_with_a_loss() -> void:
	var state: GameState = _state()
	_pay(state, 0, "income", 2.0)
	_pay(state, 0, "electricity", -9.5)
	var app: FinancesApp = _app(state)
	equal(app.cell("total", 0), "-$7.50", "the loss")
	app.free()


func test_the_profit_of_each_machine() -> void:
	var state: GameState = _state()
	var fast: Machine = _machine(state, "Fast", 300.0, 200.0)
	var slow: Machine = _machine(state, "Slow", 100.0, 100.0)
	var idle: Machine = _machine(state, "Idle", 100.0, 100.0)
	_sell_a_model(state)
	for machine: Machine in [fast, slow]:
		equal(state.serve(machine.id), "", "%s serves" % machine.name)
	for hour: int in 200:
		state.step_hour()
	var lines: Array[MoneyReport.Line] = MoneyReport.machine_lines(state)
	equal(lines.size(), 2, "the machine with no job is not there")
	near(lines[0].income, lines[1].income * 3.0, 0.001, "three times the speed, three times the money")
	near(lines[0].income + lines[1].income, state.income_per_hour * 24.0, 0.001,
			"together they earn all of the income")
	near(lines[0].cost, Market.electricity(fast.watts()) * 24.0, 0.001, "the electricity")
	near(lines[0].cost + lines[1].cost + Market.electricity(idle.watts()) * 24.0,
			state.cost_per_hour * 24.0, 0.001, "all costs are the cost of the state")
	var app: FinancesApp = _app(state)
	equal(app.machines.rows.size(), 2, "two rows")
	equal(app.machines.rows[0].cells[3], MoneyReport.signed(lines[0].income - lines[0].cost), "the profit")
	state.breaker_on = false
	for machine: Machine in state.machines:
		machine.is_on = false
	equal(MoneyReport.machine_lines(state).size(), 0, "a machine with no power earns nothing")
	app.free()


func test_a_pc_that_rents_out_its_card_earns_money() -> void:
	var state: GameState = _state()
	var first: Machine = _machine(state, "First", 300.0, 200.0)
	_machine(state, "Second", 300.0, 100.0)
	equal(state.rent_out(first.id), "", "it rents")
	state.step_hour()
	var lines: Array[MoneyReport.Line] = MoneyReport.machine_lines(state)
	equal(lines.size(), 1, "one PC earns")
	near(lines[0].income, state.rent_per_hour() * 24.0, 0.001, "the rental of one day")
	near(lines[0].cost, Market.electricity(first.watts()) * 24.0, 0.001, "the electricity")
	check(state.rent_per_hour() > state.cost_per_hour, "the rental pays the electricity")
	equal(MoneyReport.days_left(state), INF, "the cash grows")
	check(MoneyReport.days_left_text(state).contains("grows"), "in words")


## The middle time of nine tries in milliseconds.
func _time(what: String, action: Callable) -> void:
	var times: Array[float] = []
	for number: int in 9:
		var start: int = Time.get_ticks_usec()
		action.call()
		times.append(float(Time.get_ticks_usec() - start) / 1000.0)
	times.sort()
	print("finances with 90 days, %s: %.2f ms" % [what, times[4]])
	check(times[4] < time_limit(16.0), "%s takes %.1f ms" % [what, times[4]])


func test_90_days_are_fast() -> void:
	var state: GameState = _long_game()
	var app: FinancesApp = FinancesApp.new()
	_time("open", func() -> void:
		app.bind(state)
		app.open(""))
	_time("refresh with a new hour", func() -> void:
		state.hour += 1
		state.ledger.add(state.hour / DAY, "income", 0.5)
		app.refresh())
	_time("refresh with no change", app.refresh)
	app.free()


func test_the_pcs_in_racks_share_the_money_of_the_contracts() -> void:
	var state: GameState = _state()
	state.cash = 1000.0
	state.open_office()
	var garage: Machine = _machine(state, "Garage", 100.0, 100.0)
	var fast: Machine = _machine(state, "Fast", 300.0, 100.0)
	var slow: Machine = _machine(state, "Slow", 100.0, 100.0)
	for machine: Machine in [fast, slow]:
		machine.site_id = Site.OFFICE
		machine.rack = 1
	_sell_a_model(state)
	for machine: Machine in state.machines:
		machine.is_on = true
		machine.job = Machine.Job.SERVE
	var contract: Contract = Contract.new()
	contract.users = 10
	contract.quality = 40
	contract.start = 1
	contract.end = 1000
	state.contracts.append(contract)
	state.hour = 10
	var pay: float = state.contract_pay(contract) * 24.0
	check(pay > 0.0, "the contract pays")
	var lines: Array[MoneyReport.Line] = MoneyReport.machine_lines(state)
	near(lines[0].income, 0.0, 0.001, "%s does not work for contracts" % garage.name)
	near(lines[1].income, pay * 0.75, 0.001, "three quarters of the speed")
	near(lines[1].income + lines[2].income, pay, 0.001, "together they earn all of it")
	contract.is_down = true
	near(MoneyReport.machine_lines(state)[1].income, 0.0, 0.001, "a contract with no service pays nothing")


func test_the_line_of_the_rooms_tells_the_rent_of_the_hall() -> void:
	var state: GameState = _state()
	state.open_office()
	_pay(state, 0, "office", -90.0)
	var app: FinancesApp = _app(state)
	equal(app.cell("office", -1), "Rent of the rooms", "the office has one rent")
	state.open_hall()
	var had: float = state.find_site(Site.HALL).rent_per_day() + 90.0
	app.refresh()
	equal(app.cell("office", -1), "Rent of the rooms, $%s a day" % UiKit.count(roundi(had)), "the hall")
	state.cash = 10000.0
	state.buy_rack(Site.HALL)
	app.refresh()
	equal(app.cell("office", -1), "Rent of the rooms, $%s a day" % UiKit.count(roundi(had + SiteKind.HALL_RACK_RENT_PER_DAY)), "one more rack")
	app.free()
