extends TestCase
## The companies of the file, and one company alone.

const GOOD: Dictionary = {
	"id": "acme", "name": "Acme", "model": "Bot", "leader": "Kim", "about": "It is a test.",
	"cash": 300, "tflops": 3.0, "sales": 0.55, "risk": 0.9, "price": 1.0, "boast": 0, "weeks": 6,
	"is_open": false, "is_friend": false,
	"partner": {"key": "train_speed", "factor": 1.1, "fame": 0, "trust": 0, "text": "Good."},
}


func test_the_companies_of_the_game_are_valid() -> void:
	var catalog: RivalCatalog = RivalCatalog.standard()
	equal(catalog.errors, PackedStringArray(), "no error")
	check(catalog.all().size() > 1, "some companies")
	equal(catalog.all().filter(func(one: RivalCatalog.Company) -> bool: return one.is_friend).size(), 1, "one friend")


func test_a_bad_company_does_not_enter() -> void:
	for change: Array in [["id", ""], ["name", 7], ["cash", -1.0], ["tflops", 0.0], ["sales", 2.0], ["weeks", null],
			["is_open", "yes"], ["partner", {}], ["partner", {"key": "candy", "factor": 1.0, "fame": 0, "trust": 0, "text": "x"}]]:
		var bad: Dictionary = GOOD.duplicate(true)
		bad[change[0]] = change[1]
		var catalog: RivalCatalog = RivalCatalog.from_text(JSON.stringify([bad]))
		equal([catalog.all().size(), catalog.errors.size()], [0, 1], "%s = %s" % change)
	var twice: RivalCatalog = RivalCatalog.from_text(JSON.stringify([GOOD, GOOD]))
	equal([twice.all().size(), twice.errors.size()], [1, 1], "the same id two times")
	equal(RivalCatalog.from_text("{").errors.size(), 1, "no JSON")
	equal(RivalCatalog.from_text("[7]").errors.size(), 1, "no company")


func test_a_company_trains_with_the_formulas_of_the_player() -> void:
	var size: float = Rival.best_size(100.0, 1000.0)
	near(ModelMath.train_hours(size, 20.0 * size, 100.0), 1000.0, 0.01, "the run fills the time")
	var here: float = ModelMath.loss(size, 20.0 * size, 1.0)
	for other: float in [0.8, 1.25]:
		check(ModelMath.loss(size * other, 20.0 * size / other, 1.0) > here, "another size at the same time is worse")


func test_a_company_grows_and_releases() -> void:
	var one: Rival = _rival({})
	var first: float = one.quality
	check(first > 0.0, "it is older than the garage")
	var releases: int = 0
	for week: int in 60:
		releases += int(one.week(week * 7, 1.0, 0.0) == "release")
	check(releases >= 5 and releases <= 10, "about one release each six weeks: %d" % releases)
	equal(one.version, releases + 1, "each one has a number")
	check(one.quality > first and one.tflops > 3.0, "better, with more cards")


func test_a_town_gives_a_company_only_so_much_power() -> void:
	var one: Rival = _rival({"tflops": Rival.MOST_TFLOPS - 1.0})
	one.cash = 1e9
	one.week(0, 1.0, 0.0)
	near(one.tflops, Rival.MOST_TFLOPS, 0.001, "it buys no more cards than it can run")
	check(one.cash > 9e8, "it keeps the money")
	one.week(365, 1.0, 0.0)
	near(one.tflops, Rival.MOST_TFLOPS / Rival.PRICE_AFTER_YEAR, 0.001, "newer cards need less power")
	one.tflops = 1e6
	one.week(372, 1.0, 0.0)
	equal(one.tflops, 1e6, "the cards of a closed company stay")


func test_trouble_costs_users_and_debt_closes_a_company() -> void:
	var one: Rival = _rival({})
	var same: Rival = _rival({})
	equal([one.week(7, 0.0, 0.0), same.week(7, 1.0, 0.0)], ["trouble", ""], "a bad week")
	near(one.users, same.users * (1.0 - Rival.TROUBLE_COST), 1e-6, "the users")
	check(one.cash < same.cash, "the money")
	one.cash = -1e9
	var seen: String = ""
	for week: int in Rival.WEEKS_OF_DEBT + 1:
		seen = one.week(7, 1.0, 0.0)
	equal([seen, one.is_closed, one.users], ["closed", true, 0.0], "closed")
	equal(one.week(7, 1.0, 0.0), "", "and it does nothing after that")


func test_the_friend_waits_for_the_player() -> void:
	var friend: Rival = _rival({"is_friend": true, "tflops": 50.0})
	equal([friend.quality, friend.version], [0.0, 0], "the friend starts from nothing")
	for week: int in 30:
		friend.week(week * 7, 0.0, 10.0)
	equal(friend.version, 1, "one model, and then the friend waits")
	friend.cash = -1e9
	for week: int in 30:
		friend.week(week * 7, 0.0, 10.0)
	check(not friend.is_closed, "never bankrupt")


func _rival(changes: Dictionary) -> Rival:
	return Rival.create(RivalCatalog.from_text(JSON.stringify([GOOD.merged(changes, true)])).all()[0])
