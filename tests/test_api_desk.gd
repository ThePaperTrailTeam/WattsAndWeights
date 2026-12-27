extends TestCase
## The customers of the API: the day and the night, the market price, and how many come or leave.

const QUALITY: float = 60.0


func test_the_day_has_a_hill_and_the_night_a_hole() -> void:
	near(ApiDesk.curve(ApiDesk.NOON), 1.0, 1e-9, "the peak")
	near(ApiDesk.curve(ApiDesk.NOON + 12), 0.24, 1e-9, "the night")
	near(ApiDesk.curve(ApiDesk.NOON + 24 * 7), 1.0, 1e-9, "each day is the same")
	var total: float = 0.0
	for hour: int in ApiDesk.DAY:
		total += ApiDesk.curve(hour)
	near(total / 24.0, ApiDesk.MIDDLE, 1e-9, "the middle")


func test_a_user_costs_as_much_as_in_a_contract() -> void:
	var one: Contract = Contract.new()
	one.users = 500
	for quality: float in [60.0, 70.0]:
		one.quality = roundi(quality)
		near(ApiDesk.income(500.0, ApiDesk.market_price(quality)), one.pay_per_hour(), 1e-6, "quality %d" % quality)


func test_the_market_price_earns_the_most_of_all_customers() -> void:
	var market: float = ApiDesk.market_price(QUALITY)
	var all: float = ApiDesk.USERS_PER_POINT * (QUALITY - ApiDesk.ZERO)
	near(ApiDesk.goal(QUALITY, market), all, 1e-6, "the customers at the market price")
	var best: float = ApiDesk.income(ApiDesk.goal(QUALITY, market), market)
	for part: float in [0.5, 0.8, 1.1, 1.5]:
		check(ApiDesk.income(ApiDesk.goal(QUALITY, market * part), market * part) < best, "%.1f of it" % part)
	check(ApiDesk.goal(QUALITY, market * 0.5) > all, "a low price brings more customers")


func test_nobody_wants_a_bad_model() -> void:
	equal(ApiDesk.goal(49.0, 5.0), 0.0, "below the lowest quality")
	check(ApiDesk.goal(50.0, 5.0) > 0.0, "at the lowest quality")
	equal(ApiDesk.goal(60.0, 0.0), 0.0, "no price")


func test_it_opens_at_the_market_price() -> void:
	var desk: ApiDesk = ApiDesk.new()
	equal(desk.demand(ApiDesk.NOON), 0.0, "a closed API")
	desk.open(QUALITY)
	near(desk.price, ApiDesk.market_price(QUALITY), 0.006, "the price")
	near(desk.demand(ApiDesk.NOON), ApiDesk.START, 1e-6, "the first customers")
	desk.price = 7.0
	desk.is_open = false
	desk.open(QUALITY)
	equal(desk.price, 7.0, "the price of the player stays")


func test_answered_requests_bring_customers() -> void:
	var desk: ApiDesk = _desk()
	near(desk.next_reach(QUALITY, 1.0), ApiDesk.START * (1.0 + ApiDesk.GROWTH), 0.01, "the market price")
	desk.price = ApiDesk.market_price(QUALITY) * 0.8
	near(desk.next_reach(QUALITY, 1.0), ApiDesk.START * (1.0 + ApiDesk.GROWTH / 0.64), 0.01, "a low price brings them faster")
	desk.price = ApiDesk.market_price(QUALITY) * 0.1
	near(desk.next_reach(QUALITY, 1.0), ApiDesk.START * (1.0 + ApiDesk.GROWTH * ApiDesk.FASTEST), 0.01, "but not faster than this")
	desk.price = ApiDesk.market_price(QUALITY) * 1.1
	near(desk.next_reach(QUALITY, 1.0), ApiDesk.START * (1.0 + ApiDesk.GROWTH / 1.21), 0.01, "a high price slower")


func test_requests_with_no_answer_stop_and_then_lose_customers() -> void:
	var desk: ApiDesk = _desk()
	near(desk.next_reach(QUALITY, 0.8), ApiDesk.START, 1e-9, "nobody new")
	near(desk.next_reach(QUALITY, 0.5), ApiDesk.START * 0.97, 1e-9, "they leave")
	for hour: int in ApiDesk.DAY:
		desk.record(hour, desk.demand(hour) * 0.5, 100.0, 1.0)
	near(desk.answered(), 0.5, 1e-9, "half of the requests")
	check(desk.end_day(QUALITY), "the first bad day tells the player")
	check(not desk.end_day(QUALITY), "the second one does not")
	check(desk.reach < ApiDesk.START * 0.97, "but they go on leaving")


func test_too_many_customers_for_the_price_go_away() -> void:
	var desk: ApiDesk = _desk()
	desk.reach = 6000.0
	var goal: float = ApiDesk.goal(QUALITY, desk.price)
	near(desk.next_reach(QUALITY, 1.0), 6000.0 - (6000.0 - goal) * ApiDesk.FALL, 1.0, "a part of the gap")
	desk.is_open = false
	near(desk.next_reach(QUALITY, 1.0), 4800.0, 1e-6, "a closed API")
	for day: int in 60:
		desk.reach = desk.next_reach(QUALITY, 1.0)
	equal(desk.reach, 0.0, "nobody is left")
	desk.is_open = true
	check(desk.next_reach(QUALITY, 1.0) >= ApiDesk.START, "it starts again")


func test_the_customers_never_pass_the_goal() -> void:
	var desk: ApiDesk = _desk()
	for day: int in 1200:
		desk.reach = desk.next_reach(QUALITY, 1.0)
	near(desk.reach, ApiDesk.goal(QUALITY, desk.price), 0.01, "all that want it")


func test_a_save_keeps_the_desk() -> void:
	var desk: ApiDesk = _desk()
	for hour: int in ApiDesk.DAY:
		desk.record(hour, 10.0 + hour, 100.0, 0.5)
	equal(ApiDesk.from_dict(desk.to_dict()).to_dict(), desk.to_dict(), "the same")
	equal(ApiDesk.from_dict(null).to_dict(), ApiDesk.new().to_dict(), "an older save")
	for bad: Array in [["price", -1.0], ["price", 0.0], ["reach", "x"], ["served", [1.0]], ["paid", "x"], ["open", 1]]:
		var d: Dictionary = desk.to_dict()
		d[bad[0]] = bad[1]
		check(not ApiDesk.from_dict(d).is_open, "%s = %s" % bad)


func _desk() -> ApiDesk:
	var desk: ApiDesk = ApiDesk.new()
	desk.open(QUALITY)
	desk.price = ApiDesk.market_price(QUALITY)
	return desk
