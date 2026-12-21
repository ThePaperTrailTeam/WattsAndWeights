extends TestCase
## Tests for `SimClock`: real seconds to game hours, speeds, and pause.


func test_one_day_is_ten_seconds() -> void:
	var clock: SimClock = SimClock.new()
	var hours: int = 0
	for i: int in 600:
		hours += clock.advance(1.0 / 60.0)
	check(absi(hours - 24) <= 1, "24 hours in 10 seconds at 1x, got %d" % hours)


func test_a_fraction_of_an_hour_is_kept() -> void:
	var clock: SimClock = SimClock.new()
	# At 1x, 0.1 real second is 0.24 game hours. The fifth call makes 1.2 hours.
	for i: int in 4:
		equal(clock.advance(0.1), 0, "under one hour, call %d" % i)
	equal(clock.advance(0.1), 1, "1.2 hours gives 1 hour and keeps 0.2")
	equal(clock.advance(0.1), 0, "0.44 hours is not a whole hour")


func test_wake_from_sleep() -> void:
	var clock: SimClock = SimClock.new()
	clock.select(6)
	# One frame of 3600 s is limited to MAX_FRAME, so it is at most 60 hours at 100x.
	check(clock.advance(3600.0) <= 60, "one frame is at most 0.25 s at 100x")


func test_a_negative_delta_is_zero() -> void:
	var clock: SimClock = SimClock.new()
	equal(clock.advance(-5.0), 0, "negative delta gives no time")


func test_a_delta_that_is_not_finite_is_zero() -> void:
	var clock: SimClock = SimClock.new()
	equal(clock.advance(INF), 0, "infinite delta gives no time")
	equal(clock.advance(NAN), 0, "NaN delta gives no time")


func test_pause_gives_no_time() -> void:
	var clock: SimClock = SimClock.new()
	clock.select(4)
	clock.toggle_pause()
	equal(clock.speed(), 0.0, "paused speed")
	equal(clock.advance(0.2), 0, "paused gives no hours")


func test_pause_returns_to_the_last_speed() -> void:
	var clock: SimClock = SimClock.new()
	clock.select(4)
	clock.toggle_pause()
	clock.toggle_pause()
	equal(clock.speed(), 10.0, "old speed")


func test_pause_returns_to_one_x_when_nothing_was_set() -> void:
	var clock: SimClock = SimClock.new()
	clock.toggle_pause()
	clock.toggle_pause()
	equal(clock.speed(), 1.0, "default speed is 1x")


func test_select_during_pause_runs_at_that_speed() -> void:
	var clock: SimClock = SimClock.new()
	clock.toggle_pause()
	clock.select(3)
	equal(clock.speed(), 3.0, "selected speed")
	var hours: int = 0
	for i: int in 4:
		hours += clock.advance(SimClock.MAX_FRAME)
	equal(hours, 7, "3x for 1 s is 7.2 hours")


func test_select_limits_the_index() -> void:
	var clock: SimClock = SimClock.new()
	clock.select(99)
	equal(clock.index, SimClock.SPEEDS.size() - 1, "high index is limited")
	equal(clock.speed(), 100.0, "fastest speed")
	clock.select(-3)
	equal(clock.index, 0, "low index is limited")
	equal(clock.speed(), 0.0, "lowest speed is paused")
