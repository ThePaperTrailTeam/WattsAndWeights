extends TestCase
## The places of the company: the garage and the office. Each one has its own power and heat.


func test_the_cooling_takes_the_heat_and_draws_power() -> void:
	var office: Site = Site.office()
	near(office.office_temperature(5000.0), 30.0, 0.0001, "with no cooling")
	equal(office.cooling_watts(5000.0), 0.0, "no power for it")
	office.rack(1).has_cooling = true
	near(office.office_temperature(5000.0), 20.0, 0.0001, "one unit takes all of it")
	near(office.cooling_watts(5000.0), 2000.0, 0.0001, "and draws 40 percent")
	near(office.office_temperature(8300.0), 22.0, 0.0001, "above its limit, the room gets warmer")
	near(office.cooling_watts(8300.0), 2920.0, 0.0001, "its highest power")
	office.breaker_on = false
	equal(office.cooling_watts(5000.0), 0.0, "with no power, it stands still")
