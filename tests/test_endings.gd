extends TestCase
## The ends of the story: the checks, the choice, the last run, the bad ends, the save, and the screens.

const DAY: int = 24


func test_each_end_needs_the_hall() -> void:
	var s: GameState = GameState.create(Catalog.new(), 7)
	for id: String in Endings.LIST:
		check(not s.endings().checks(s, id).is_empty(), "%s has checks" % id)
		equal(s.endings().problem(s, id), "This needs the hall.", id)
	check(not s.endings().problem(s, "boat").is_empty(), "an unknown end")


func test_the_best_model_counts_the_days_in_one_line() -> void:
	var s: GameState = _state()
	_live(s, 99.0)
	for day: int in Endings.TOP_DAYS:
		_day(s, day)
	equal(s.endings().top_days, Endings.TOP_DAYS, "the days")
	s.models[0].quality = 1.0
	_day(s, 31)
	equal(s.endings().top_days, 0, "a better company starts it again")


func test_the_leader_can_continue() -> void:
	var s: GameState = _state()
	s.endings().top_days = Endings.TOP_DAYS
	s.standing().fame = Endings.LEADER_FAME
	_earn(s, Endings.LEADER_PROFIT - 100.0)
	check(not s.endings().choose(s, "leader").is_empty(), "too little profit")
	_earn(s, Endings.LEADER_PROFIT + 100.0)
	equal(s.endings().choose(s, "leader"), "", "the end")
	equal([s.endings().ended, s.endings().is_final()], ["leader", false], "the page")
	check(not s.endings().choose(s, "home").is_empty(), "one end at a time")
	equal(s.endings().go_on(s), "", "continue")
	check(not s.endings().problem(s, "leader").is_empty(), "not two times")
	check(not s.endings().go_on(s).is_empty(), "no page is open")


func test_the_public_company_and_the_open_lab() -> void:
	var s: GameState = _state()
	_earn(s, Endings.PUBLIC_PROFIT + 100.0)
	s.standing().fame = Endings.PUBLIC_FAME
	s.standing().trust = Endings.OPEN_TRUST
	equal(s.endings().problem(s, "public"), "", "ready")
	s.investors().add_partner(Story.OWNER)
	s.investors().share_of(Story.OWNER).part = 0.6
	check(not s.endings().problem(s, "public").is_empty(), "the player needs a half")
	check(not s.endings().problem(s, "open").is_empty(), "no open model")
	s.rivals().opened.assign([1, 2, 3])
	equal(s.endings().problem(s, "open"), "", "three open models")


func test_a_sale_and_the_way_home_are_final() -> void:
	for id: String in ["sale", "home"]:
		var s: GameState = _state()
		_earn(s, Endings.SALE_PROFIT + 100.0)
		s.cash = Endings.HOME_CASH
		equal(s.endings().choose(s, id), "", id)
		check(s.endings().is_final() and not s.endings().go_on(s).is_empty(), "%s is the last page" % id)


func test_the_last_run_ends_well_only_with_both_things() -> void:
	for row: Array in [[true, 80.0, "safe"], [false, 80.0, "unsafe"], [true, 20.0, "unsafe"]]:
		var s: GameState = _state()
		_live(s, Endings.RUN_QUALITY)
		s.lab().done.assign(Endings.RUN_RESEARCH + ([Endings.SAFE_RESEARCH] if row[0] else []))
		s.cash = Endings.RUN_LEAST
		var before: float = s.effect("serve_users")
		equal(s.endings().choose(s, "run"), "", "the start")
		near(s.cash, 0.0, 1e-6, "the price")
		near(s.effect("serve_users") / before, Endings.RUN_USERS, 1e-9, "fewer places")
		check(not s.endings().problem(s, "home").is_empty(), "nobody leaves during the run")
		s.standing().trust = row[1]
		s.hour = s.endings().run_until - 1
		s.endings().step(s)
		equal(s.endings().ended, "", "one more hour")
		s.hour += 1
		s.endings().step(s)
		equal(s.endings().ended, row[2], str(row))


func test_the_board_and_the_debt_end_the_game() -> void:
	var s: GameState = _state()
	s.investors().voted_out = s.hour
	s.endings().step(s)
	equal([s.endings().ended, s.endings().is_final()], ["voted_out", true], "the board")
	s = _state()
	s.rescue().closed = s.hour
	s.endings().step(s)
	equal([s.endings().ended, s.endings().is_final()], ["closed", true], "the debt")


func test_the_ends_are_in_the_save() -> void:
	var s: GameState = _state()
	s.endings().read({"ended": "safe", "ended_hour": 5, "seen": ["leader", "boat"], "top_days": 4, "run_until": 0}, s)
	equal([s.endings().ended, s.endings().seen], ["safe", ["leader"]], "read")
	var next: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(next.endings().to_dict(), s.endings().to_dict(), "the same")
	next.endings().read({"ended": "boat", "ended_hour": 5, "top_days": 4, "run_until": 0}, next)
	equal(next.endings().ended, "safe", "a bad save changes nothing")


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	TestParts.no_events(s)
	s.open_office()
	s.open_hall()
	s.hour = 100 * DAY + Endings.HOUR
	return s


func _day(s: GameState, day: int) -> void:
	s.hour = (100 + day) * DAY + Endings.HOUR
	s.endings().step(s)


func _earn(s: GameState, profit: float) -> void:
	for day: int in range(s.hour / DAY - GameState.PROFIT_DAYS, s.hour / DAY):
		s.ledger.add(day, "income", profit - s.ledger.day_total(day, "income"))


func _live(s: GameState, quality: float) -> void:
	var model: AiModel = AiModel.new()
	model.id = 1
	model.name = "Test"
	model.quality = quality
	s.models.append(model)
	s.live_model_id = 1
