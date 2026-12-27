extends TestCase
## The contracts of the office: the offers, the money, and the hours down.

var _events: Array[Dictionary] = []


## An office with PCs that serve a model of the quality 50. Each PC serves 192 users.
func _office(count: int) -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	for type: String in PcBuild.SLOTS:
		s.catalog.add(TestParts.make(type, {"capacity_w": 900} if type == "psu" else {}))
	s.catalog.add(TestParts.rack_case())
	s.cash = 5000.0
	s.hour = 24 * 200
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Kevin"
	model.params_b = 0.05
	model.tokens_b = 5.0
	model.quality = 50.0
	s.models.append(model)
	equal(s.release(model.id), "", "on sale")
	equal(s.open_office(), "", "the office")
	for index: int in count:
		_add(s, Site.OFFICE)
	_events.clear()
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s


func _add(s: GameState, site_id: String) -> Machine:
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids(site_id):
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC"), "", "a PC")
	equal(s.serve(s.machines[-1].id), "", "it serves")
	return s.machines[-1]


## A contract that runs from this hour.
func _run(s: GameState, users: int, quality: int = 45) -> Contract:
	var one: Contract = Contract.new()
	one.id = s._take_id()
	one.customer = ContractBook.CUSTOMERS[s.contracts.size()]
	one.users = users
	one.quality = quality
	one.start = s.hour
	one.end = s.hour + Contract.TERM_DAYS * 24
	s.contracts.append(one)
	return one


func _steps(s: GameState, hours: int) -> void:
	for hour: int in hours:
		s.step_hour()


func test_a_signature_reaches_the_goal() -> void:
	var s: GameState = _office(1)
	equal(Goals.progress("first_contract", s), Vector2(0, 1), "no contract")
	_run(s, 100)
	check(Goals.is_done("first_contract", s), "one contract")


func _count(type: String) -> int:
	return _events.filter(func(event: Dictionary) -> bool: return event["type"] == type).size()


## No fault and no cut comes in the way.
func _is_quiet(s: GameState) -> bool:
	return _count("pc_fault") + _count("power_cut") == 0


func test_the_pay_grows_with_the_quality() -> void:
	for want: Array in [[45, 334.0], [50, 500.0], [60, 1008.0]]:
		var one: Contract = Contract.new()
		one.users = 400
		one.quality = want[0]
		near(one.pay_per_hour() * 24.0, want[1], 1.0, "400 users at the quality %d" % want[0])
		near(one.penalty_per_hour(), one.pay_per_hour() * 3.0, 0.001, "the penalty")


func _pay(quality: float) -> float:
	var one: Contract = Contract.new()
	one.users = 400
	one.quality = roundi(quality)
	return one.pay_per_hour()


func test_ten_points_above_the_quality_60_give_two_and_a_half_times_the_pay() -> void:
	near(_pay(70.0) / _pay(60.0), 2.5, 1e-9, "from 60 to 70")
	near(_pay(80.0) / _pay(70.0), 2.5, 1e-9, "from 70 to 80")
	near(_pay(75.0) / _pay(65.0), 2.5, 1e-9, "from 65 to 75")
	near(_pay(61.0) / _pay(60.0), pow(2.5, 0.1), 1e-9, "one point is a tenth of the step")


func test_the_pay_up_to_the_quality_60_is_the_old_one_and_never_less_above_it() -> void:
	for quality: int in range(45, 101):
		var old: float = 400.0 * 0.8 * (4.0 + 0.4 * quality) * pow(quality / 40.0, 3.0) / 720.0
		if quality <= 60:
			near(_pay(quality), old, 1e-9, "the same at the quality %d" % quality)
		else:
			check(_pay(quality) > old, "more at the quality %d" % quality)


func test_the_penalty_follows_the_quality_of_the_contract_above_60() -> void:
	var one: Contract = Contract.new()
	one.users = 400
	one.quality = 70
	near(one.penalty_per_hour(), _pay(70.0) * 3.0, 1e-9, "three times the pay that it asks for")
	near(one.pay_per_hour(74.0), _pay(74.0), 1e-9, "a better model earns more")
	near(one.penalty_per_hour(), _pay(70.0) * 3.0, 1e-9, "and the penalty stays")


func test_a_company_pays_for_a_few_points_more_than_it_asked_for() -> void:
	var one: Contract = Contract.new()
	one.users = 400
	for asked: int in [45, 55, 60, 70]:
		one.quality = asked
		var most: float = maxf(Contract.HIGH, float(asked) + Contract.MORE)
		near(one.best_paid(), most, 1e-9, "the best quality for %d" % asked)
		near(one.pay_per_hour(most), _pay(most), 1e-9, "the full pay for %d" % asked)
		near(one.pay_per_hour(100.0), _pay(most), 1e-9, "and no more for %d" % asked)


func test_the_first_offer_comes_after_the_move_and_stays() -> void:
	var s: GameState = _office(0)
	_steps(s, 24 * 2)
	equal(s.offers().size(), 0, "not at once")
	_steps(s, 24)
	equal(s.offers().size(), 1, "on the third morning")
	equal(s.hour / 24, 203, "the day")
	var one: Contract = s.offers()[0]
	equal([one.users, one.quality, one.until], [200, 45, 0], "the first offer")
	equal(_count("contract_offer"), 1, "the event")
	_steps(s, 24 * 25)
	check(s.find_contract(one.id) != null, "it stays")
	_steps(s, 24 * 30)
	equal(s.offers().size(), 2, "the next offer")
	var second: Contract = s.offers()[1]
	check(second.until > s.hour, "it goes away")
	_steps(s, second.until - s.hour)
	equal(s.find_contract(second.id), null, "it is gone")


func test_a_company_with_no_office_gets_no_offer() -> void:
	var s: GameState = GameState.create(Catalog.new(), 7)
	_steps(s, 24 * 60)
	equal(s.contracts.size(), 0, "no contract")


func test_the_offers_are_the_same_for_a_seed_and_possible() -> void:
	var names: Array[String] = []
	for number: int in 24:
		var one: Contract = ContractBook.offer(3, number, 62.0)
		equal(one.to_dict(), ContractBook.offer(3, number, 62.0).to_dict(), "the same offer")
		if number > 0:
			check(one.users >= 200 and one.users <= 500 and one.users % 50 == 0, "%d users" % one.users)
			check(one.quality >= 50 and one.quality <= 65 and one.quality % 5 == 0, "the quality %d" % one.quality)
		names.append(one.customer)
		var days: int = ContractBook.days_to_next(3, number)
		check(days >= 37 and days <= 53, "%d days" % days)
		check(ContractBook.days_to_next(3, number, 20) <= 23, "less with a salesperson")
	for turn: int in 2:
		var some: Array[String] = names.slice(turn * 12, turn * 12 + 12)
		for name: String in ContractBook.CUSTOMERS:
			equal(some.count(name), 1, "%s comes one time in each round" % name)


func test_the_player_signs_or_declines() -> void:
	var s: GameState = _office(2)
	_steps(s, 24 * 3)
	var one: Contract = s.offers()[0]
	s.live_model().quality = 44.4
	check(s.sign_problem(one.id).contains("45"), s.sign_problem(one.id))
	s.live_model().quality = 44.6
	equal(s.sign_problem(one.id), "", "the screens show 45")
	equal(s.sign_contract(one.id), "", "the signature")
	check(one.start > s.hour + 48 and one.end - one.start == 180 * 24, "it starts later")
	check(not one.is_running(s.hour) and s.contract_money_per_hour() == 0.0, "no money yet")
	check(not s.sign_contract(one.id).is_empty() and not s.decline_contract(one.id).is_empty(), "no second time")
	equal(s.promised_users(), 200, "the promise")
	var other: Contract = Contract.new()
	other.id = s._take_id()
	other.customer = "notary"
	s.contracts.append(other)
	equal(s.decline_contract(other.id), "", "no, thank you")
	equal(s.contracts.size(), 1, "it is gone")


func test_a_worse_model_does_not_go_on_sale_with_a_contract() -> void:
	var s: GameState = _office(1)
	_run(s, 100)
	var model: AiModel = AiModel.new()
	model.id = s._take_id()
	model.name = "Small"
	model.params_b = 0.05
	model.tokens_b = 1.0
	model.quality = 30.0
	s.models.append(model)
	check(s.release_problem(model.id).contains("45"), s.release_problem(model.id))
	model.quality = 47.0
	equal(s.release_problem(model.id), "", "a good one")


func test_a_contract_pays_each_hour_and_takes_the_room_of_users() -> void:
	var s: GameState = _office(2)
	near(s.office_capacity(), 384.0, 0.1, "two PCs")
	near(s.capacity(), 384.0, 0.1, "all for the users")
	var one: Contract = _run(s, 200)
	near(s.capacity(), 184.0, 0.1, "the rest for the users")
	_steps(s, 24)
	check(_is_quiet(s) and not one.is_down, "it is up")
	var paid: float = s.ledger.day_total(200, "contracts")
	near(paid, s.contract_pay(one) * 24.0, 0.01, "the money")
	near(s.contract_money_per_hour(), s.contract_pay(one), 0.0001, "the rate")
	near(s.net_per_hour(), s.income_per_hour + s.contract_pay(one) - s.cost_per_hour - s.internet.fee_per_hour()
			- s.office_rent_per_hour(), 0.0001, "the profit of an hour")


func test_a_company_pays_for_a_better_model_than_it_asked_for() -> void:
	var s: GameState = _office(2)
	var one: Contract = _run(s, 200, 45)
	near(s.contract_pay(one), one.pay_per_hour(50.0), 1e-9, "the model has the quality 50")
	check(s.contract_pay(one) > one.pay_per_hour(), "more than for the quality 45")
	near(one.pay_per_hour(40.0), one.pay_per_hour(), 1e-9, "never less than the contract says")
	near(one.penalty_per_hour(), one.pay_per_hour() * 3.0, 1e-9, "the penalty stays")
	s.live_model().quality = 60.0
	var before: float = s.ledger.day_total(200, "contracts")
	s.step_hour()
	near(s.ledger.day_total(200, "contracts") - before, one.pay_per_hour(60.0), 0.001, "the money of an hour")


func test_only_the_pcs_of_the_office_count() -> void:
	var s: GameState = _office(1)
	_add(s, Site.GARAGE)
	var one: Contract = _run(s, 200)
	_steps(s, 1)
	check(one.is_down, "192 users in the office are too few")
	near(s.capacity(), 384.0, 0.1, "and all PCs work for the users")


func test_the_hours_down_are_free_then_cost_and_then_the_customer_leaves() -> void:
	var s: GameState = _office(2)
	var one: Contract = _run(s, 300)
	_steps(s, 1)
	check(not one.is_down, "up")
	equal(s.stop(s.machines[1].id), "", "one PC stops")
	_steps(s, 7)
	equal([one.is_down, one.down_hours, one.free_hours()], [true, 7, 0], "seven hours")
	equal(_count("contract_down"), 1, "one event")
	equal(s.ledger.day_total(200, "penalties"), 0.0, "they are free")
	near(s.contract_money_per_hour(), 0.0, 0.0001, "no money")
	_steps(s, 1)
	near(s.ledger.day_total(200, "penalties"), -one.pay_per_hour() * 3.0, 0.001, "the eighth hour")
	check(s.contract_money_per_hour() < 0.0, "a cost")
	equal(_count("contract_penalty"), 1, "the event")
	equal(s.serve(s.machines[1].id), "", "it serves again")
	_steps(s, 3)
	equal([one.is_down, one.down_hours], [false, 8], "up again, and the hours stay")
	s.stop(s.machines[1].id)
	_steps(s, 72 - 8)
	equal(s.signed_contracts().size(), 0, "the customer left")
	equal([_count("contract_down"), _count("contract_penalty"), _count("contract_left")], [2, 1, 1], "the events")


func test_a_new_month_has_new_free_hours_and_a_contract_ends() -> void:
	var s: GameState = _office(2)
	var one: Contract = _run(s, 200)
	one.down_hours = 5
	one.start = s.hour - Contract.MONTH + 1
	_steps(s, 1)
	equal(one.down_hours, 5, "the last hour of the month")
	_steps(s, 1)
	equal(one.down_hours, 0, "the new month")
	one.end = s.hour + 1
	_steps(s, 1)
	equal(s.contracts.size(), 1, "the last hour")
	_steps(s, 1)
	equal([s.contracts.size(), _count("contract_done")], [0, 1], "the end")


func test_a_small_contract_stays_up_when_a_large_one_does_not_fit() -> void:
	var s: GameState = _office(2)
	var large: Contract = _run(s, 400)
	var small: Contract = _run(s, 150)
	_steps(s, 1)
	equal([large.is_down, small.is_down], [true, false], "the room goes to the one that fits")


func test_a_save_keeps_the_contracts() -> void:
	var s: GameState = _office(2)
	_steps(s, 24 * 3)
	s.sign_contract(s.offers()[0].id)
	_run(s, 300).down_hours = 3
	var text: String = JSON.stringify(s.to_dict(), "", true, true)
	var again: GameState = GameState.from_dict(JSON.parse_string(text), s.catalog)
	check(again != null, "it loads")
	equal(again.to_dict()["contracts"], s.to_dict()["contracts"], "the same contracts")
	_steps(s, 48)
	_steps(again, 48)
	equal(again.to_dict()["contracts"], s.to_dict()["contracts"], "they go on in the same way")
	near(again.cash, s.cash, 0.001, "with the same money")
	equal(again.to_dict()["next_offer"], s.to_dict()["next_offer"], "the next offer")
	for bad: Array in [["customer", "nobody"], ["users", 0], ["down_hours", -1], ["end", 3], ["is_down", 1], ["id", s._next_id]]:
		var d: Dictionary = JSON.parse_string(text)
		d["contracts"][1][bad[0]] = bad[1]
		equal(GameState.from_dict(d, s.catalog), null, "a bad %s" % bad[0])


func test_the_alert_tells_of_the_free_hours_and_then_of_the_cost() -> void:
	var s: GameState = _office(0)
	var one: Contract = _run(s, 100)
	var texts: Callable = func() -> Array: return Alerts.list(s).filter(func(a: Alerts.Alert) -> bool:
		return a.kind == "contract").map(func(a: Alerts.Alert) -> String: return a.text)
	equal(texts.call(), [], "the contract is up")
	_steps(s, 2)
	equal(texts.call(), ["A contract has no service. Free hours left this month: 5."], "down")
	_run(s, 200)
	_steps(s, 6)
	equal(texts.call(), ["2 contracts have no service. It costs %s each hour." % UiKit.money(one.penalty_per_hour())],
			"one of them costs money")


func test_a_pc_of_the_office_is_needed_while_a_contract_needs_it() -> void:
	var s: GameState = _office(3)
	equal(s.stop(s.machines[0].id), "", "one PC is free")
	var paper: JobPaper = JobPaper.new()
	paper.bind(s)
	for want: Array in [[0, "not needed"], [500, "192 users"]]:
		if want[0] > 0:
			_run(s, want[0])
		paper.show_machine(s.machines[0].id)
		equal(paper.serve_key.detail, want[1], "%d promised users" % want[0])
	paper.free()
