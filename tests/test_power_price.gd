extends TestCase
## Tests of the price of electricity by the hour and by the season.


func test_the_mean_of_a_year_is_the_usual_price() -> void:
	var sum: float = 0.0
	for hour: int in 24 * 1461:
		sum += PowerPrice.factor(hour)
	near(sum / (24.0 * 1461.0), 1.0, 0.0001, "four years")


func test_the_evening_costs_more_than_the_night_and_january_more_than_july() -> void:
	check(PowerPrice.of_hour(18) > PowerPrice.of_hour(12) and PowerPrice.of_hour(12) > PowerPrice.of_hour(5), "the day")
	check(PowerPrice.of_season(24 * 15) > PowerPrice.of_season(24 * 197), "the year")


func test_the_garage_has_one_price_and_the_office_has_24() -> void:
	var s: GameState = GameState.create(Catalog.new(), 1)
	s.cash = 9000.0
	for hour: int in 24:
		s.hour = hour
		near(s.power_factor(), 1.0, 0.0, "the garage")
	s.open_office()
	s.hour = 18
	check(s.power_factor() > 1.2, "the office in the evening")
	s._set_rates(1000.0, 0.0)
	near(s.cost_per_hour, s.electricity(1000.0) * s.power_factor(), 1e-9, "the bill")
	s.hour = 5
	check(s.power_factor() < 0.9, "the office at night")
