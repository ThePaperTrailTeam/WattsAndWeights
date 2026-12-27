extends TestCase
## The loan in a company with a hall: the offer, the payments, the letters, and the save.

## Day 40 at 08:00.
const START: int = 40 * 24 + Bank.HOUR

var _events: Array[Dictionary] = []


func test_the_bank_writes_after_the_hall_opens() -> void:
	var s: GameState = _state()
	s.sites.pop_back()
	_steps(s, 48)
	check(not s.bank.is_offered and _mails(s, "loan_offer") == 0, "no hall, no offer")
	check(s.loan_problem(10000.0).contains("hall"), s.loan_problem(10000.0))
	s.open_hall()
	check(s.loan_problem(10000.0).contains("did not write"), s.loan_problem(10000.0))
	_steps(s, 24 * 3)
	equal([s.bank.is_offered, _mails(s, "loan_offer"), _count("loan_offer")], [true, 1, 1], "one time")


func test_a_loan_must_fit_the_profit() -> void:
	var s: GameState = _offered()
	_earn(s, 0.0)
	check(s.take_loan(10000.0).contains("more profit"), "no profit")
	_earn(s, 500.0)
	var most: float = s.loan_most()
	check(most >= Bank.STEP and most < Bank.MOST, "a part of the most: %s" % most)
	for bad: float in [0.0, -10000.0, 5000.0, 10001.0, most + Bank.STEP, NAN, INF]:
		check(not s.take_loan(bad).is_empty(), str(bad))
	check(not s.bank.has_loan(), "a refused command changes nothing")
	equal(s.take_loan(most), "", "the most")
	check(s.take_loan(Bank.STEP).contains("one at a time"), "one loan")


func test_borrowed_money_is_no_profit_and_the_interest_is_a_cost() -> void:
	var s: GameState = _offered()
	_earn(s, 3000.0)
	s._check_goals()
	var goals: Array[String] = s.goals_done.duplicate()
	var cash: float = s.cash
	var profit: float = s.daily_profit()
	var rate: float = s.net_per_hour()
	equal(s.take_loan(Bank.MOST), "", "a loan")
	near(s.cash - cash, Bank.MOST, 1e-6, "the cash")
	near(s.ledger.day_total(40, "capital"), Bank.MOST, 1e-6, "its own kind of money")
	equal([s.earned, s.goals_done], [0.0, goals], "no income and no goal")
	near(profit - s.daily_profit(), Bank.MOST * Bank.RATE / 360.0, 1e-6, "the interest of a day lowers the profit")
	near(rate - s.net_per_hour(), s.bank.interest_per_hour(), 1e-9, "also in the rate of now")
	check(not "capital" in GameState.PROFIT_KINDS, "no part of the profit")


func test_a_payment_each_month_until_the_end() -> void:
	var s: GameState = _borrowed(Bank.MOST)
	var other: GameState = _offered()
	_earn(other, 3000.0)
	s.cash += 1000000.0
	other.cash += 1000000.0
	var cost: float = s.bank.cost_to_come()
	var first: Bank.Bill = s.bank.bill(s.bank.due)
	_steps(s, Bank.PERIOD - 1)
	_steps(other, Bank.PERIOD - 1)
	near(s.cash - other.cash, Bank.MOST, 0.01, "nothing before the day")
	_steps(s, 1)
	_steps(other, 1)
	near(s.cash - other.cash, Bank.MOST - first.total(), 0.01, "the first payment")
	near(s.ledger.day_total(s.hour / 24, "interest"), -first.interest, 1e-6, "the interest")
	near(s.ledger.day_total(s.hour / 24, "capital"), -first.back, 1e-6, "the money back")
	_steps(s, Bank.PERIOD * Bank.PAYMENTS)
	_steps(other, Bank.PERIOD * Bank.PAYMENTS)
	check(not s.bank.has_loan(), "the end")
	near(other.cash - s.cash, cost, 0.05, "it cost the interest and nothing else")
	equal([_count("loan_done"), _count("loan_late")], [1, 0], "the events")
	_steps(s, Bank.PERIOD * 2)
	near(s.ledger.day_total(s.hour / 24, "interest"), 0.0, 1e-9, "nothing after the end")


## The clock gives many hours in one frame.
func test_the_payment_day_at_100x() -> void:
	var first: GameState = _borrowed(Bank.MOST)
	# Enough for the rent and the payments of all these days.
	first.cash = 1000000.0
	var s: GameState = _copy(first, first.to_dict())
	var slow: GameState = _copy(first, first.to_dict())
	var clock: SimClock = SimClock.new()
	clock.select(SimClock.SPEEDS.size() - 1)
	var most: int = 0
	while s.hour < START + Bank.PERIOD * 3 + 100:
		var hours: int = clock.advance(0.25)
		most = maxi(most, hours)
		_steps(s, hours)
	check(most > 24, "more than a day in one frame: %d" % most)
	equal(s.bank.left, Bank.PAYMENTS - 3, "three payments")
	_steps(slow, s.hour - slow.hour)
	equal(slow.to_dict(), s.to_dict(), "the same as hour by hour")


func test_too_little_cash_gives_a_letter_and_a_fee_and_never_an_end() -> void:
	var s: GameState = _borrowed(Bank.MOST)
	s.cash = -500.0
	_steps(s, Bank.PERIOD)
	var after: float = s.cash
	equal([s.bank.missed, _count("loan_late"), _mails(s, "loan_late")], [1, 1, 1], "the first letter")
	check(after < 0.0 and s.ledger.day_total(s.hour / 24, "interest") == 0.0, "the bank took nothing")
	equal(s.mailbox.mails()[-1]["values"]["payment"], roundi(s.bank.bill(s.bank.due).total()), "the letter knows the next payment")
	_steps(s, Bank.RETRY_DAYS * 24 * 5)
	var variants: Array = s.mailbox.mails().filter(func(m: Dictionary) -> bool: return m["key"] == "loan_late") \
			.map(func(m: Dictionary) -> int: return m["variant"])
	equal(variants, [0, 1, 2, 3, 3, 3], "less polite each time")
	equal(s.bank.debt, Bank.MOST, "the same debt")
	equal([s.bank.left, s.machines.size()], [Bank.PAYMENTS, 1], "the company loses nothing else")
	s.cash = 100000.0
	_steps(s, Bank.RETRY_DAYS * 24)
	equal([s.bank.missed, s.bank.fees, s.bank.left], [0, 0.0, Bank.PAYMENTS - 1], "one payment ends it")
	check(-s.ledger.day_total(s.hour / 24, "interest") > 6.0 * s.bank.late_fee(), "with six fees")


func test_a_company_with_a_debt_can_take_a_loan() -> void:
	var s: GameState = _offered()
	_earn(s, 3000.0)
	s.cash = -2000.0
	equal(s.take_loan(50000.0), "", "the profit counts and not the cash")
	equal(s.cash, 48000.0, "above zero")


func test_the_player_pays_back_early() -> void:
	var s: GameState = _borrowed(50000.0)
	check(s.pay_back_problem().is_empty(), "the cash of the loan is still there")
	_steps(s, 240)
	s.cash = 50000.0
	check(s.pay_back_loan().contains("more"), "the interest is missing")
	s.cash = 60000.0
	var owed: Bank.Bill = s.bank.payoff(s.hour)
	equal(s.pay_back_loan(), "", "all of it")
	near(s.cash, 60000.0 - owed.total(), 1e-6, "the cash")
	near(owed.interest, 50000.0 * Bank.RATE / 36.0, 1e-6, "ten days of interest")
	equal([s.bank.has_loan(), s.pay_back_loan()], [false, "You have no loan."], "one time")
	equal(_count("loan_done"), 1, "the event")
	_earn(s, 3000.0)
	equal(s.take_loan(10000.0), "", "the next loan")


func test_early_payback_on_the_payment_day() -> void:
	var before: GameState = _borrowed(50000.0)
	before.cash += 50000.0
	_steps(before, Bank.PERIOD - 1)
	var after: GameState = _copy(before, before.to_dict())
	equal(before.pay_back_loan(), "", "one hour before the bank comes")
	var cash: float = before.cash
	_steps(before, 1)
	check(before.cash > cash - 1000.0 and not before.bank.has_loan(), "the bank takes nothing more")
	_steps(after, 1)
	equal(after.bank.left, Bank.PAYMENTS - 1, "the bank came first")
	near(after.bank.payoff(after.hour).interest, 0.0, 1e-9, "no interest two times")
	equal(after.pay_back_loan(), "", "the rest in the same hour")
	near(after.cash, before.cash, 1.0, "both ways cost the same, but for one hour of interest")


func test_a_save_in_the_middle_of_a_term() -> void:
	var s: GameState = _borrowed(Bank.MOST)
	_steps(s, Bank.PERIOD * 2 + 100)
	s.cash = 10.0
	_steps(s, Bank.PERIOD - 50)
	equal(s.bank.missed, 1, "also with a missed payment")
	var again: GameState = _copy(s, s.to_dict())
	equal(again.to_dict(), s.to_dict(), "the same")
	s.cash = 100000.0
	again.cash = 100000.0
	_steps(s, Bank.PERIOD * 2)
	_steps(again, Bank.PERIOD * 2)
	equal(again.to_dict(), s.to_dict(), "it goes on in the same way")


func test_an_old_save_has_no_loan_and_gets_the_offer() -> void:
	var s: GameState = _state()
	for bad: Variant in [null, {}, [], {"left": 3}]:
		var d: Dictionary = s.to_dict()
		d["bank"] = bad
		var again: GameState = _copy(s, d)
		check(again != null and not again.bank.has_loan(), str(bad))
	var old: Dictionary = s.to_dict()
	old.erase("bank")
	var loaded: GameState = _copy(s, old)
	equal(loaded.bank.is_offered, false, "no offer yet")
	_steps(loaded, 24)
	equal([loaded.bank.is_offered, _mails(loaded, "loan_offer")], [true, 1], "the next morning")


func _count(type: String) -> int:
	return _events.filter(func(e: Dictionary) -> bool: return e["type"] == type).size()


func _mails(s: GameState, key: String) -> int:
	return s.mailbox.mails().filter(func(m: Dictionary) -> bool: return m["key"] == key).size()


func _steps(s: GameState, hours: int) -> void:
	for i: int in hours:
		s.step_hour()


func _copy(s: GameState, d: Dictionary) -> GameState:
	return GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)


## Writes seven full days with this profit into the ledger.
func _earn(s: GameState, profit: float) -> void:
	s.ledger = Ledger.new()
	for day: int in GameState.PROFIT_DAYS:
		s.ledger.add(s.hour / 24 - GameState.PROFIT_DAYS + day, "contracts", profit)


func _offered() -> GameState:
	var s: GameState = _state()
	s.bank.is_offered = true
	return s


func _borrowed(amount: float) -> GameState:
	var s: GameState = _offered()
	_earn(s, 3000.0)
	equal(s.take_loan(amount), "", "the loan")
	return s


## A company with a hall and one PC that has no job, on day 40 at 08:00.
func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	parts.add(TestParts.rack_case())
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	s.cash = 20000.0
	s.hour = START
	s.open_office()
	s.open_hall()
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(s.catalog.find({"case": "case_rack"}.get(type, type)))
	for part: Part in build.all_parts():
		s.inventory.append(part.id)
	equal(s.assemble(build, "PC", Site.HALL), "", "a PC")
	s.happened.connect(func(event: Dictionary) -> void: _events.append(event))
	return s
