extends TestCase
## The limit of a time test. It stays as it is on the computer of a player.


func test_only_a_slow_runner_gets_more_time() -> void:
	var name: String = "TEST_TIME_FACTOR"
	var before: String = OS.get_environment(name)
	for pair: Array in [["", 16.0], ["6", 96.0], ["0.5", 16.0], ["text", 16.0]]:
		OS.set_environment(name, pair[0])
		equal(time_limit(16.0), pair[1], "the limit with the factor \"%s\"" % pair[0])
	if before.is_empty():
		OS.unset_environment(name)
	else:
		OS.set_environment(name, before)
