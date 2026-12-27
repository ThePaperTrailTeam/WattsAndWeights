extends TestCase
## The 30 days of a company with less than no cash.

var _events: Array[Dictionary] = []


func test_a_short_time_below_zero_is_no_reason_for_a_letter() -> void:
	var s: GameState = _state(-10.0)
	_run(s, Rescue.QUIET - 1)
	equal(_types(), [], "quiet")
	_run(s, 1)
	equal(_types(), ["rescue_start"], "the letter after a day")
	_run(s, 100)
	equal(_types(), ["rescue_start"], "one letter")


func test_cash_above_zero_gives_the_hours_back() -> void:
	var s: GameState = _state(-10.0)
	_run(s, 100)
	s.cash = 10.0
	_run(s, 1)
	equal(_types(), ["rescue_start", "rescue_done"], "over")
	equal(s.rescue().left, Rescue.HOURS - 99, "one hour back")
	_run(s, 1000)
	equal(s.rescue().left, Rescue.HOURS, "never more than all hours")


func test_a_garage_gets_help_one_time() -> void:
	var s: GameState = _state(-350.0)
	_run(s, Rescue.HOURS)
	equal(_types(), ["rescue_start", "rescue_mom"], "the mother")
	equal([s.cash, s.rescue().left, s.rescue().closed], [Rescue.MOM_CASH, Rescue.HOURS, 0], "a new start")
	equal(_events[1]["cash"], 350, "the debt")
	s.cash = -5.0
	_run(s, Rescue.HOURS)
	equal(_types(), ["rescue_start", "rescue_mom", "rescue_start", "company_closed"], "not two times")


func test_an_office_closes_and_stays_closed() -> void:
	var s: GameState = _state(-900.0)
	s.open_office()
	_run(s, Rescue.HOURS)
	equal(_types(), ["rescue_start", "share_offer", "company_closed"], "with one offer")
	check(s.rescue().closed > 0, "closed")
	_run(s, 50)
	equal(_events.size(), 3, "nothing after it")


func test_the_hard_investor_pays_the_debt() -> void:
	var s: GameState = _state(-900.0)
	s.open_office()
	_run(s, Rescue.QUIET)
	equal(s.investors().offer_id, "hard", "the offer")
	equal(s.investors().sign_offer(s), "", "signed")
	check(s.cash > 0.0, "the cash is %.0f" % s.cash)
	near(s.investors().own_part(), 0.7, 1e-9, "the price of it")
	_events.clear()
	_run(s, 1)
	check(_types().has("rescue_done"), "the rescue is over")


func test_the_save_keeps_the_hours() -> void:
	var s: GameState = _state(-10.0)
	_run(s, 200)
	var copy: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(copy.rescue().to_dict(), s.rescue().to_dict(), "the same data")
	var new_one: Rescue = Rescue.new()
	new_one.read({"left": -4, "is_on": 3}, s)
	equal(new_one.left, Rescue.HOURS, "a damaged save has all hours")


func _run(s: GameState, hours: int) -> void:
	for number: int in hours:
		s.rescue().step(s)
		_events.append_array(s._events)
		s._events.clear()
		s.hour += 1


func _types() -> Array:
	return _events.map(func(event: Dictionary) -> String: return event["type"])


func _state(cash: float) -> GameState:
	_events.clear()
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.cash = cash
	return s
