extends TestCase
## The difficulty, the free game, and the challenges.

const DAY: int = 24


func test_the_story_starts_as_before() -> void:
	var plain: GameState = GameState.create(_catalog(), 7)
	var same: GameState = GameState.create(_catalog(), 7, null, null, GameSetup.new())
	equal(same.to_dict(), plain.to_dict(), "the same game")
	check(plain.rules().has_story(), "it has the story")


func test_each_difficulty_changes_the_world() -> void:
	var growth: Array[float] = []
	for level: String in GameSetup.DIFFICULTIES:
		var setup: GameSetup = GameSetup.new()
		setup.difficulty = level
		growth.append(_game(setup).effect("user_growth"))
	check(growth[0] > growth[1] and growth[1] > growth[2], str(growth))
	for level: String in HouseRules.EFFECTS:
		for key: String in HouseRules.EFFECTS[level]:
			check(GameState.EFFECTS.has(key), "%s is an effect" % key)


func test_a_free_game_starts_in_its_year_with_its_things() -> void:
	var setup: GameSetup = GameSetup.new()
	setup.kind = GameSetup.SANDBOX
	setup.year = 2023
	setup.cash = 1000000.0
	setup.place = Site.HALL
	setup.has_faults = false
	var s: GameState = _game(setup)
	equal(s.iso_date(), "2023-01-01", "the date")
	near(s.cash, 1000000.0, 1e-6, "the cash")
	check(s.has_office() and s.has_hall(), "the places")
	near(s.effect("fault_rate"), 0.0, 1e-9, "no dead parts")
	check(s.rivals().list.any(func(rival: Rival) -> bool: return rival.version > 1), "the rivals did not wait")
	equal(s.mailbox.mails().size(), 0, "no old mail")
	for hour: int in 40 * DAY:
		s.step_hour()
	check(not s.mailbox.mails().any(func(mail: Dictionary) -> bool: return str(mail["key"]).begins_with("story")), "no story")
	check(not s.story().is_waiting(), "Robin asks nothing")


func test_each_challenge_has_its_start_and_its_rule() -> void:
	for id: String in HouseRules.CHALLENGES:
		var s: GameState = _game(GameSetup.of_challenge(id))
		equal(s.hour, int(HouseRules.CHALLENGES[id]["start"]) * DAY, id)
		near(s.cash, HouseRules.CHALLENGES[id]["cash"], 1e-6, id)
	var circuit: GameState = _game(GameSetup.of_challenge("one_circuit"))
	circuit.cash = 1e6
	check(circuit.item_problem(HouseRules.CIRCUIT).contains("one circuit"), "no second circuit")
	circuit.is_office_offered = true
	check(circuit.move_problem().contains("garage"), "no office")
	check(not Goals.of(circuit).has("circuit"), "no goal that nobody can reach")
	var cards: GameState = _game(GameSetup.of_challenge("serious_cards"))
	equal([cards.rules().day_of(cards.hour), cards.rules().day_of(cards.hour + 24)], [1, 2], "the days of the company")
	cards.cash = 1e6
	check(cards.buy_problem("play").contains("no cards for players"), "a card for players")
	equal(cards.buy_problem("work"), "", "a card for work")
	equal(_game(GameSetup.new()).rules().part_problem(cards.catalog.find("play")), "", "the story permits all")


func test_the_sun_pays_in_summer() -> void:
	var s: GameState = _game(GameSetup.of_challenge("sun"))
	var found: Array[float] = []
	for day: int in [172, 350]:
		s.hour = day * DAY
		s.rules().step(s)
		found.append(s.effect("power_price"))
	check(found[0] < 0.5 and found[1] > 2.0, str(found))


func test_a_challenge_ends_with_its_goal_or_with_its_date() -> void:
	var s: GameState = _game(GameSetup.of_challenge("small_budget"))
	s.hour = 100 * DAY
	s.rules().step(s)
	equal(s.endings().ended, "", "not yet")
	for day: int in range(93, 100):
		s.ledger.add(day, "income", s.rules().goal() + 1.0)
	s.rules().step(s)
	equal([s.endings().ended, s.rules().result], ["challenge_won", "won"], "won")
	equal(s.endings().go_on(s), "", "the company goes on")
	s.rules().step(s)
	equal(s.endings().ended, "", "one time")
	s = _game(GameSetup.of_challenge("small_budget"))
	s.hour = s.rules().until
	s.rules().step(s)
	equal(s.endings().ended, "challenge_lost", "too late")


func test_the_rules_are_in_the_save() -> void:
	var s: GameState = _game(GameSetup.of_challenge("sun"))
	var next: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(next.rules().to_dict(), s.rules().to_dict(), "the rules")
	near(next.effect("power_price"), s.effect("power_price"), 1e-9, "the month")
	next.rules().read({"kind": "challenge", "difficulty": "normal", "challenge": "boat", "has_faults": true, "until": 1, "result": ""}, next)
	equal(next.rules().challenge, "sun", "a bad save changes nothing")


func _game(setup: GameSetup) -> GameState:
	return GameState.create(_catalog(), 7, null, null, setup)


func _catalog() -> Catalog:
	var made: Catalog = Catalog.new()
	made.add(TestParts.make("gpu", {"id": "play", "name": "GeForce RTX 1", "launch": "2019-01-31"}))
	made.add(TestParts.make("gpu", {"id": "work", "name": "RTX A1", "launch": "2019-01-31"}))
	return made
