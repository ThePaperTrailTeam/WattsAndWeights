extends TestCase
## Tests of the prices of the parts through the years.


func test_all_prices_are_usual_in_the_first_months() -> void:
	for part: Part in Catalog.load_dir("res://data/parts").all():
		near(PriceCurve.factor(part, "2020-01-01"), 1.0, 1e-9, part.id)
		near(PriceCurve.factor(part, "2020-09-17"), 1.0, 1e-9, part.id)


func test_an_old_part_gets_cheaper() -> void:
	near(PriceCurve.of_age("2017-01-01", "2020-12-01"), 1.0, 1e-9, "the first year")
	near(PriceCurve.of_age("2017-01-01", "2022-12-31"), 0.8, 0.01, "two years later")
	near(PriceCurve.of_age("2022-12-31", "2022-12-31"), 1.0, 1e-9, "a new part")
	near(PriceCurve.of_age("2017-01-01", "2040-01-01"), PriceCurve.LEAST, 1e-9, "the least")


func test_cards_are_rare_in_2021() -> void:
	var card: Part = TestParts.make("gpu")
	near(PriceCurve.of_rare_time(card, "2021-04-01"), 1.45, 1e-9, "the top")
	var before: float = PriceCurve.of_rare_time(card, "2020-12-01")
	check(before > 1.1 and before < 1.4, "it rises slowly")
	near(PriceCurve.of_rare_time(card, "2022-06-01"), 1.0, 1e-9, "it is over")
	near(PriceCurve.of_rare_time(TestParts.make("cpu"), "2021-04-01"), 1.0, 1e-9, "a different type")
	near(PriceCurve.of_rare_time(TestParts.make("gpu", {"fans": 0}), "2021-04-01"), 1.0, 1e-9, "a card for data centers")


func test_nobody_earns_money_with_the_same_part_in_one_shop() -> void:
	var s: GameState = _state()
	check(PriceCurve.MOST * GameState.SELL_SHARE < 1.0, "the largest price")
	check(PriceCurve.MOST * (GameState.SELL_SHARE * 1.02) < 1.0, "with the program that sells better")
	for time: Dictionary in PriceCurve.RARE:
		check(1.0 + time["adds"] <= PriceCurve.MOST, "the top is below the limit")
	check(s.sell_share() <= GameState.SELL_SHARE * 1.02, "no other help")


func test_the_shop_and_the_sale_use_the_price_of_the_day() -> void:
	var s: GameState = _state()
	s.hour = _hour("2021-04-01") - 1
	s.step_hour()
	near(s.catalog.find("gpu").price, 145.0, 1e-9, "the shop")
	check(PriceCurve.text(s.catalog.find("gpu")).contains("45 percent above"), PriceCurve.text(s.catalog.find("gpu")))
	equal(PriceCurve.text(s.catalog.find("cpu")), "", "no difference")
	s.inventory.append("gpu")
	var cash: float = s.cash
	equal(s.sell_part("gpu"), "", "a sale")
	near(s.cash - cash, 145.0 * s.sell_share(), 1e-6, "the sale")


## Two games with one catalog are possible for a short time, while a save loads.
func test_each_game_has_its_own_prices() -> void:
	var late: GameState = _state()
	late.hour = _hour("2021-04-01")
	PriceCurve.update(late)
	near(late.catalog.find("gpu").price, 145.0, 1e-9, "the late game")
	var data: Dictionary = late.to_dict()
	GameState.create(late.catalog, 3)
	near(late.catalog.find("gpu").price, 100.0, 1e-9, "a new game")
	check(GameState.from_dict(data, late.catalog, late.item_catalog) != null, "the late game loads")
	near(late.catalog.find("gpu").price, 145.0, 1e-9, "its price")


func _hour(date: String) -> int:
	return int(PriceCurve._days("2020-01-01", date)) * 24


func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": "2020-06-01"}))
	return GameState.create(catalog, 7)
