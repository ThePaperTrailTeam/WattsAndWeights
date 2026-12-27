extends TestCase
## The owners of the company: the offers, the goals, the money of each month, the vote, and the save.

const DAY: int = 24

var _events: Array[Dictionary] = []


func test_the_file_has_no_error() -> void:
	var book: InvestorBook = InvestorBook.standard()
	equal([book.errors.size(), book.investors.size()], [0, 6], "the investors")
	var bad: InvestorBook = InvestorBook.from_text('[{"id": "x", "name": "X"}, 4]')
	equal([bad.errors.size(), bad.investors.size()], [2, 0], "bad entries")


func test_an_investor_writes_only_to_a_company_with_profit() -> void:
	var s: GameState = _state(10.0)
	_look(s)
	equal(_of("share_offer").size(), 0, "too little profit")
	_earn(s, 40.0)
	_look(s)
	equal(_of("share_offer").size(), 1, "the first offer")
	equal(_of("share_offer")[0]["investor"], "aunt", "the garage has an aunt")
	check(_of("share_offer")[0]["cash"] >= 100, "money")
	_look(s)
	equal(_of("share_offer").size(), 1, "one offer at a time")


func test_the_signature_brings_capital_and_takes_a_part() -> void:
	var s: GameState = _offered("aunt")
	var area: Investors = s.investors()
	var cash: float = s.cash
	var sum: float = area.offer_cash
	var profit: float = s.daily_profit()
	near(area.part_after(), 0.92, 1e-9, "the part after it")
	equal(area.sign_offer(s), "", "signed")
	near(s.cash - cash, sum, 1e-6, "the money")
	near(s.ledger.day_total(s.hour / DAY, "capital"), sum, 1e-6, "it is no income")
	near(s.daily_profit(), profit, 1e-9, "the profit is the same")
	near(area.own_part(), 0.92, 1e-9, "the part of the player")
	near(s.effect("user_growth"), 1.03, 1e-9, "the help of the aunt")
	check(not area.sign_offer(s).is_empty(), "no second signature")


func test_a_new_owner_makes_the_part_of_each_other_one_smaller() -> void:
	var area: Investors = _state(1.0).investors()
	area.shares.append(_share("aunt", 0.08))
	var s: GameState = _offered("angel")
	s.investors().shares.append(_share("aunt", 0.08))
	s.investors().sign_offer(s)
	near(s.investors().share_of("aunt").part, 0.08 * 0.88, 1e-9, "the aunt")
	near(s.investors().own_part(), 0.92 * 0.88, 1e-9, "the player")


func test_a_refused_offer_waits() -> void:
	var s: GameState = _offered("aunt")
	var area: Investors = s.investors()
	equal(area.refuse_offer(s), "", "refused")
	equal([area.offer_id, area.own_part()], ["", 1.0], "nothing changed")
	_later(s, Investors.QUIET_DAYS)
	_look(s)
	equal(area.offer_id, "", "the same person waits longer")
	_later(s, Investors.AGAIN_DAYS)
	_look(s)
	equal(area.offer_id, "aunt", "the aunt asks again")
	_later(s, Investors.OFFER_DAYS)
	_look(s)
	equal(area.offer_id, "", "an offer ends")


func test_the_company_pays_a_half_of_the_profit_to_its_owners() -> void:
	var s: GameState = _state(100.0)
	s.investors().shares.append(_share("aunt", 0.2))
	near(s.investors().payout(s), 100.0 * 30.0 * 0.5 * 0.2, 1e-6, "one month")
	s.hour = Investors.MONTH * 3 + Investors.HOUR
	_earn(s, 100.0)
	var cash: float = s.cash
	s.investors().step(s)
	near(cash - s.cash, 300.0, 1e-6, "the payment")
	near(s.ledger.day_total(s.hour / DAY, "shares"), -300.0, 1e-6, "its own kind")
	near(s.daily_profit(), 100.0, 1e-6, "no cost of the company")
	_earn(s, -50.0)
	equal(s.investors().payout(s), 0.0, "a loss pays nobody")


func test_a_goal_that_is_done_ends_the_questions() -> void:
	var s: GameState = _state(100.0)
	var one: Investors.Share = _share("angel", 0.12)
	one.goal = 90.0
	one.until = s.hour + 10 * DAY
	s.investors().shares.append(one)
	_look(s)
	equal([one.until, _of("share_goal").size()], [0, 1], "done")
	_later(s, 200)
	_earn(s, 0.0)
	_look(s)
	equal(_of("share_missed").size(), 0, "no new goal")


func test_an_owner_with_control_keeps_the_company() -> void:
	var s: GameState = _state(10.0)
	s.investors().shares.append(_late("angel", 0.4))
	for number: int in 4:
		_look(s)
		_later(s, Investors.MORE_DAYS)
		_earn(s, 10.0)
	equal([_of("share_missed").size(), s.investors().voted_out], [4, 0], "only letters")


func test_an_owner_without_control_loses_it_after_the_second_date() -> void:
	var s: GameState = _state(10.0)
	s.investors().shares.append(_late("angel", 0.6))
	_look(s)
	equal([_of("share_missed").size(), _of("board_vote").size()], [1, 0], "a warning first")
	_later(s, Investors.MORE_DAYS)
	_earn(s, 10.0)
	_look(s)
	equal(_of("board_vote").size(), 1, "the vote")
	equal(s.investors().voted_out, s.hour, "the hour of the vote")


func test_the_player_buys_the_shares_back() -> void:
	var s: GameState = _state(100.0)
	var area: Investors = s.investors()
	area.shares.append(_share("aunt", 0.2))
	area.shares.append(_share("angel", 0.4))
	check(not area.has_control(), "no control")
	s.cash = 0.0
	check(area.buy_back(s, "angel").contains("more"), "too little cash")
	s.cash = 1000000.0
	var price: float = area.back_price(s, "angel")
	equal(area.buy_back(s, "angel"), "", "bought")
	near(1000000.0 - s.cash, price, 1e-6, "the price")
	near(area.own_part(), 1.0 - 0.2 / 0.6, 1e-9, "the parts of the others grow too")
	check(area.gone.has("angel") and not area.buy_back(s, "angel").is_empty(), "gone")


func test_the_save_keeps_the_owners() -> void:
	var s: GameState = _offered("aunt")
	s.investors().shares.append(_late("angel", 0.3))
	s.investors().gone.append("seed")
	var copy: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(copy.investors().to_dict(), s.investors().to_dict(), "the same data")
	var old: Dictionary = s.to_dict()
	old["areas"].erase("investors") if old.has("areas") else old.erase("investors")
	copy = GameState.from_dict(old, s.catalog, s.item_catalog, s.internet.plans)
	equal([copy.investors().own_part(), copy.investors().offer_id], [1.0, ""], "an old save has no investor")


func test_a_damaged_save_gives_no_wrong_owner() -> void:
	var s: GameState = _state(10.0)
	var area: Investors = Investors.new()
	area.read({"shares": [{"id": "nobody", "part": 0.2, "paid": 1, "goal": 1, "until": 1, "missed": 0},
			{"id": "aunt", "part": 7, "paid": 1, "goal": 1, "until": 1, "missed": 0}, 5],
			"offer": "nobody", "cash": 1, "until": 1, "again": {"nobody": 4}, "gone": ["nobody"], "next": 0, "voted_out": 0}, s)
	equal([area.own_part(), area.offer_id, area.gone.size(), area.again.size()], [1.0, "", 0, 0], "nothing")


## One morning of the investors.
func _look(s: GameState) -> void:
	s.hour = s.hour / DAY * DAY + Investors.HOUR
	s.investors().step(s)
	_events.append_array(s._events)
	s._events.clear()


func _later(s: GameState, days: int) -> void:
	s.hour += days * DAY
	_earn(s, 40.0)


func _of(type: String) -> Array[Dictionary]:
	return _events.filter(func(event: Dictionary) -> bool: return event["type"] == type)


func _share(id: String, part: float) -> Investors.Share:
	var one: Investors.Share = Investors.Share.new()
	one.id = id
	one.part = part
	return one


## A share with a goal that nobody reaches, and with its date today.
func _late(id: String, part: float) -> Investors.Share:
	var one: Investors.Share = _share(id, part)
	one.goal = 1000000.0
	one.until = 100 * DAY + Investors.HOUR
	return one


func _offered(id: String) -> GameState:
	var s: GameState = _state(500.0)
	s.investors().offer_id = id
	s.investors().offer_cash = 4000.0
	s.investors().offer_until = s.hour + 10 * DAY
	return s


func _earn(s: GameState, profit: float) -> void:
	s.ledger = Ledger.new()
	for day: int in GameState.PROFIT_DAYS:
		s.ledger.add(s.hour / DAY - GameState.PROFIT_DAYS + day, "rent", profit)


func _state(profit: float) -> GameState:
	_events.clear()
	var s: GameState = GameState.create(Catalog.new(), 7)
	s.hour = 100 * DAY + Investors.HOUR
	_earn(s, profit)
	return s
