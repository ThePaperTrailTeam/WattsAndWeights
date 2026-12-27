extends TestCase
## The API in a company with a hall: its servers, its money, its commands, and its save.

const DAY_40: int = 40 * 24
## The users that one PC of the test serves.
const ONE: float = 192.0

var _events: Array[Dictionary] = []


func test_it_needs_a_hall_a_good_model_and_a_server_that_works() -> void:
	var s: GameState = _state()
	s.open_office()
	equal(s.open_api(), "You do not have a hall.", "no hall")
	check(not s.set_api_price(5.0).is_empty(), "no price")
	s.open_hall()
	check(s.open_api().contains("model"), "no model")
	_model(s, 45.0)
	check(s.open_api().contains("45") and s.open_api().contains("50"), s.open_api())
	s.live_model().quality = 60.0
	_add(s, Site.OFFICE)
	check(s.open_api().contains("hall"), "a PC of the office does not count")
	_add(s, Site.HALL)
	equal(s.open_api(), "", "open")
	check(s.api.is_open and s.api.price > 0.0, "with a price")
	equal(s.open_api(), "The API is open.", "one time")
	equal(s.close_api(), "", "closed")
	equal(s.close_api(), "The API is closed.", "one time")


func test_a_price_must_be_possible() -> void:
	var s: GameState = _open(1)
	equal(s.set_api_price(12.5), "", "a price")
	for bad: float in [0.0, -1.0, INF, NAN, ApiDesk.PRICE_MAX + 1.0]:
		check(not s.set_api_price(bad).is_empty(), str(bad))
	equal(s.api.price, 12.5, "the good one stays")


func test_only_the_hall_answers_and_the_subscribers_get_the_rest() -> void:
	var s: GameState = _open(1)
	_add(s, Site.OFFICE)
	s.hour = DAY_40 + ApiDesk.NOON
	near(s.api_room(), ONE, 0.1, "the server of the hall")
	near(s.api_users(), ONE, 0.1, "300 users want more")
	near(s.capacity(), ONE, 0.1, "the office is for the subscribers")
	s.hour = DAY_40 + ApiDesk.NOON + 12
	near(s.api_users(), 72.0, 0.1, "the night")
	near(s.capacity(), ONE * 2.0 - 72.0, 0.1, "the subscribers get the free servers")


func test_the_contracts_come_first_and_use_the_office_first() -> void:
	var s: GameState = _open(2)
	_add(s, Site.OFFICE)
	s.hour = DAY_40 + ApiDesk.NOON
	var one: Contract = _contract(s, 150)
	near(s.api_room(), ONE * 2.0, 0.1, "the contract fits in the office")
	one.users = 300
	near(s.api_room(), ONE * 3.0 - 300.0, 0.1, "a part of it needs the hall")
	s.api.reach = 1000.0
	near(s.capacity(), 0.0, 0.1, "nothing is left for the subscribers")
	s.step_hour()
	check(not one.is_down, "the API never takes the room of a contract")


## A subtraction of numbers with a fraction can end a little below zero, and a save refuses such an income.
func test_the_free_room_is_never_below_zero() -> void:
	var s: GameState = _open(3)
	_add(s, Site.OFFICE)
	s.api.reach = 1e6
	var one: Contract = _contract(s, 150)
	for size: int in range(1, 400):
		s.live_model().params_b = 0.1 + float(size) * 0.0137
		for users: int in [1, 7, 50, 150]:
			one.users = users
			if s.capacity() < 0.0:
				check(false, "%s users with a size of %s" % [s.capacity(), s.live_model().params_b])
				return


func test_it_pays_for_each_hour() -> void:
	var s: GameState = _open(1)
	s.set_api_price(9.0)
	s.hour = DAY_40 + 2
	var before: float = s.cash
	var rate: float = s.api_money_per_hour()
	near(rate, 72.0 * 10.0 / 720.0 * 9.0, 1e-6, "72 users at the price")
	s.step_hour()
	near(s.ledger.day_total(40, "api"), rate, 1e-6, "in the ledger")
	near(s.cash - before, s.income_per_hour + rate - s.cost_per_hour - s.internet.fee_per_hour()
			- s.office_rent_per_hour(), 1e-6, "in the cash")
	equal([s.api.wanted[2], s.api.served[2], s.api.paid[2]], [s.api.demand(2), s.api.demand(2), rate], "in the log")
	near(s.net_per_hour(), s.income_per_hour + s.api_money_per_hour() - s.cost_per_hour - s.internet.fee_per_hour()
			- s.office_rent_per_hour(), 1e-6, "in the rate of now")


func test_the_day_brings_new_customers() -> void:
	var s: GameState = _open(3)
	s.api.reach = ApiDesk.START
	var market: float = ApiDesk.market_price(60.0)
	s.set_api_price(market)
	_steps(s, 24)
	near(s.api.reach, ApiDesk.START * (1.0 + ApiDesk.GROWTH), 0.01, "after a day of good answers")
	near(s.api.answered(), 1.0, 1e-9, "all requests")
	check(s.api.served[ApiDesk.NOON] > s.api.served[2] * 4.0, "a hill and a hole")
	check(s.daily_profit() == 0.0 or s.ledger.day_total(40, "api") > 0.0, "money")


func test_a_hall_that_is_too_small_does_not_grow() -> void:
	var s: GameState = _open(1)
	s.set_api_price(ApiDesk.market_price(60.0))
	s.api.reach = 1000.0
	_steps(s, 24)
	check(s.api.answered() < ApiDesk.BAD, "few answers")
	near(s.api.reach, 970.0, 0.01, "customers leave")
	var told: Array[Dictionary] = _events.filter(func(e: Dictionary) -> bool: return e["type"] == "api_slow")
	equal([told.size(), told[0]["part"]], [1, roundi(s.api.answered() * 100.0)], "the player knows it")
	_steps(s, 24)
	equal(_events.filter(func(e: Dictionary) -> bool: return e["type"] == "api_slow").size(), 1, "one time")


func test_the_reports_use_the_mean_of_the_day() -> void:
	var s: GameState = _open(1)
	_add(s, Site.OFFICE)
	s.hour = DAY_40 + 2
	var day: float = s.api_money_per_day()
	s.hour = DAY_40 + ApiDesk.NOON
	near(s.api_money_per_day(), day, 1e-6, "the same at night and at noon")
	check(day < s.api_money_per_hour() * 24.0, "less than 24 hours like noon")
	near(MoneyReport._net_per_hour(s), s.net_per_hour() - s.api_money_per_hour() + day / 24.0, 1e-6, "the mean")
	var lines: Array[MoneyReport.Line] = MoneyReport.machine_lines(s)
	near(lines[0].income - lines[1].income, day, 1e-6, "only the server of the hall earns it")


func test_the_bar_tells_each_part_of_the_money() -> void:
	var s: GameState = _open(1)
	var bar: StatusBar = StatusBar.new()
	bar.bind(s)
	var tip: String = bar.value_tip("rate")
	check(tip.contains("API: ") and tip.contains("Rooms: "), tip)
	check(not tip.contains("Contracts: ") and not tip.contains("Wages: "), "only what the company has")
	bar.free()


func test_the_first_money_is_a_goal() -> void:
	var s: GameState = _open(1)
	s.is_hall_offered = true
	s.is_office_offered = true
	s.goals_done = Goals.LIST + Goals.OFFICE + (["hall", "first_server", "first_copies", "server_rack"] as Array[String])
	equal([s.goal(), Goals.progress("first_api", s)], ["first_api", Vector2(0, 1)], "an open API is not enough")
	_steps(s, 24)
	check(s.goals_done.has("first_api"), "the first money is enough")


func test_a_closed_api_costs_nothing_and_pays_nothing() -> void:
	var s: GameState = _open(1)
	_steps(s, 5)
	var before: float = s.ledger.day_total(40, "api")
	check(before > 0.0, "it paid")
	s.close_api()
	_steps(s, 5)
	equal(s.ledger.day_total(40, "api"), before, "no money")
	equal(s.api_users(), 0.0, "no users")


func test_no_model_and_no_power_give_no_answer() -> void:
	var s: GameState = _open(1)
	s.live_model_id = 0
	s.step_hour()
	equal([s.api_users(), s.ledger.day_total(40, "api")], [0.0, 0.0], "no model")


func test_a_save_goes_on_in_the_same_way() -> void:
	var s: GameState = _open(2)
	_steps(s, 30)
	var again: GameState = _copy(s, s.to_dict())
	equal(again.to_dict(), s.to_dict(), "the same")
	_steps(s, 60)
	_steps(again, 60)
	equal(again.to_dict(), s.to_dict(), "it goes on in the same way")


func test_a_damaged_api_does_not_take_the_save_with_it() -> void:
	var s: GameState = _open(1)
	for bad: Variant in [null, {}, [], {"open": true}]:
		var d: Dictionary = s.to_dict()
		d["api"] = bad
		var again: GameState = _copy(s, d)
		check(again != null and not again.api.is_open, str(bad))


func _copy(s: GameState, d: Dictionary) -> GameState:
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 1000000.0
	s.hour = DAY_40
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


## A company with an open API, and this many servers in the hall that serve a model of quality 60.
func _open(servers: int) -> GameState:
	var s: GameState = _state()
	s.open_office()
	s.open_hall()
	_model(s, 60.0)
	for i: int in servers:
		_add(s, Site.HALL)
	equal(s.open_api(), "", "the API opens")
	s.api.reach = 300.0
	return s


func _add(s: GameState, site_id: String) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(s.catalog.find({"case": "case_rack"}.get(type, type)))
	for part: Part in build.all_parts():
		s.inventory.append(part.id)
	equal(s.assemble(build, "PC", site_id), "", "a server")
	equal(s.serve(s.machines[-1].id), "", "it serves")


func _model(s: GameState, quality: float) -> void:
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Test"
	model.params_b = 0.05
	model.tokens_b = 1.0
	model.quality = quality
	s.models.append(model)
	s.live_model_id = model.id


func _contract(s: GameState, users: int) -> Contract:
	var one: Contract = Contract.new()
	one.id = s._take_id()
	one.customer = ContractBook.CUSTOMERS[0]
	one.users = users
	one.quality = 50
	one.start = s.hour
	one.end = s.hour + 1000
	s.contracts.append(one)
	return one


func _steps(s: GameState, count: int) -> void:
	for i: int in count:
		s.step_hour()
