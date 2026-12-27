extends TestCase
## The power of the hall: the contract, the water cooling, the second line, and the generator.

const SEED: int = 7


func test_the_air_units_do_not_trip_the_breaker_in_a_leak() -> void:
	var power: HallPower = HallPower.new()
	power.has_water = true
	power.leak_until = 5
	near(power.cooled(45000.0, 58400.0) * power.draw(), 5000.0, 0.001, "only the power that is left")
	equal(power.cooled(51000.0, 58400.0), 0.0, "no power is left")


func test_the_water_has_no_leak_in_its_first_days() -> void:
	var power: HallPower = HallPower.new()
	power.has_water = true
	var time: Vector2i = HallPower.leak(SEED, 3 * HallPower.LEAK_DAYS * 24)
	power.water_since = time.x - 24
	equal(power.step(time.x, SEED).size(), 0, "one day after the water came")
	power.water_since = 0
	equal(power.step(time.x, SEED)[0]["type"], "water_leak", "later")


func test_each_kind_of_cut_comes() -> void:
	var harbor: int = 0
	for index: int in 400:
		var hour: int = index * FaultBook.CUT_DAYS * 24
		var time: Vector2i = HallPower.cut(SEED, hour)
		var short: Vector2i = FaultBook.cut(SEED, hour, Site.HALL)
		var is_long: bool = HallPower.is_harbor_cut(SEED, time.x)
		harbor += int(is_long)
		equal(time.y - short.y, HallPower.HARBOR_HOURS if is_long else 0, "the hours")
	check(harbor > 70 and harbor < 130, "one of four cuts: %d of 400" % harbor)
