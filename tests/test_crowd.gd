extends TestCase
## The six groups of users.


func test_a_usual_company_has_the_usual_users() -> void:
	var sum: float = 0.0
	for group: Crowd.Group in Crowd.all():
		sum += group.share
		equal(Crowd.factor(group, 1.0, Standing.START_TRUST, Standing.START_FAME), 1.0, group.name)
	near(sum, 1.0, 1e-9, "all users are in a group")
	for ratio: float in [0.5, 1.0, 1.6]:
		equal(Crowd.wanted(ratio, 1.0, Standing.START_TRUST, Standing.START_FAME), 1.0, "at the price %s" % ratio)
		near(Array(Crowd.parts(ratio)).reduce(func(a: float, b: float) -> float: return a + b), 1.0, 1e-9, "the parts")


func test_a_high_price_sends_the_students_away_first() -> void:
	check(Crowd.parts(1.5)[0] < Crowd.parts(1.0)[0], "fewer students")
	check(Crowd.parts(1.5)[-1] > Crowd.parts(1.0)[-1], "more large companies")


func test_the_quality_counts_beside_the_market() -> void:
	equal(Crowd.quality_factor(50.0, 50.0, 900), 1.0, "a usual model")
	equal(Crowd.quality_factor(50.0 - Crowd.USUAL, 50.0, 900), 1.0, "a little behind")
	equal(Crowd.quality_factor(20.0, 50.0, 0), 1.0, "people forgive in the first year")
	check(Crowd.quality_factor(20.0, 50.0, 900) < 1.0, "and not later")
	near(Crowd.quality_factor(70.0, 50.0, 900), 1.0 + 8.0 * Crowd.PER_POINT, 1e-9, "a better model")
	equal([Crowd.quality_factor(0.0, 100.0, 900), Crowd.quality_factor(100.0, 0.0, 900)],
			[Crowd.FEWEST, Crowd.MOST], "the limits")


func test_trust_and_fame_change_the_users() -> void:
	check(Crowd.wanted(1.0, 1.0, 100.0, 10.0) > 1.0, "trust")
	check(Crowd.wanted(1.0, 1.0, 10.0, 10.0) < 0.8, "no trust")
	check(Crowd.wanted(1.0, 1.0, 60.0, 60.0) > 1.1, "fame")
	check(Crowd.factor(Crowd.all()[-1], 1.0, 20.0, 10.0) < Crowd.factor(Crowd.all()[0], 1.0, 20.0, 10.0),
			"a large company looks more at the trust than a student")
