extends TestCase
## The internet of the garage: the lines, the fees, the outages, and the ports.

const SEED: int = 77


## The outages are a pure function, so nothing in a game can move them.
func test_each_outage_is_in_its_own_part_of_the_time() -> void:
	var line: LinePlan = LinePlan.from_dict(TestLines.line("a", {
		"outage_days": 2, "outage_low": 5, "outage_high": 23}))
	var starts: Dictionary[int, bool] = {}
	var lengths: Dictionary[int, bool] = {}
	for part: int in 500:
		var time: Vector2i = Internet.outage(line, SEED, part * 48)
		equal(Internet.outage(line, SEED, part * 48 + 47), time, "each hour of the part has the same one")
		check(time.x >= part * 48 and time.y <= part * 48 + 48, "%s in part %d" % [time, part])
		starts[time.x % 48] = true
		lengths[time.y - time.x] = true
	check(starts.size() > 30, "many hours: %d" % starts.size())
	equal([lengths.keys().min(), lengths.keys().max()], [5, 23], "the shortest and the longest")
	equal(Internet.outage(LinePlan.from_dict(TestLines.line("b")), SEED, 9), Vector2i.ZERO, "no outage")


func test_a_line_with_no_game() -> void:
	var net: Internet = Internet.create(TestLines.three())
	equal([net.plan_id, net.users(), net.is_out()], ["small", 10.0, false], "the first line")
	net.ordered_id = "large"
	equal(net.step(7, SEED, 8), [] as Array[Dictionary], "07:00")
	equal(net.step(8, SEED, 8).size(), 1, "08:00")
	equal(net.users(), 50.0, "the new line")
