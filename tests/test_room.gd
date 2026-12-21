extends TestCase

const TYPES: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu",
]

# ---------------------------------------------------------------- places

func test_the_shelves_have_eight_places_that_do_not_overlap() -> void:
	equal(RoomPlan.place_count(), GameState.MAX_MACHINES, "one place for each machine")
	for a: int in RoomPlan.place_count():
		check(RoomPlan.RACK.encloses(RoomPlan.place(a)), "place %d is on the shelves" % a)
		check(not RoomPlan.tag(a).intersects(RoomPlan.place(a)), "tag %d is below its place" % a)
		for b: int in range(a + 1, RoomPlan.place_count()):
			check(not RoomPlan.place(a).intersects(RoomPlan.place(b)), "places %d and %d" % [a, b])
			check(not RoomPlan.tag(a).intersects(RoomPlan.tag(b)), "tags %d and %d" % [a, b])


func test_the_right_third_of_the_room_has_no_machine() -> void:
	var limit: float = RoomPlan.BLOCK.x * 2.0 / 3.0
	for index: int in RoomPlan.place_count():
		check(RoomPlan.place(index).end.x <= limit, "place %d" % index)
	check(RoomPlan.BENCH.end.x <= limit and RoomPlan.BREAKER.end.x <= limit, "the things to click")


func test_a_wide_room_shows_more_wall_on_the_two_sides() -> void:
	equal(RoomPlan.origin(Vector2(1280.0, 664.0)), Vector2.ZERO, "16:9")
	equal(RoomPlan.origin(Vector2(1728.0, 664.0)), Vector2(224.0, 0.0), "3840 x 1600")
	equal(RoomPlan.origin(Vector2(1280.0, 904.0)), Vector2(0.0, 240.0), "4:3 has more wall above")


func test_the_day_has_light_and_the_night_has_none() -> void:
	equal(RoomPlan.daylight(0.0), 0.0, "midnight")
	equal(RoomPlan.daylight(12.0), 1.0, "noon")
	equal(RoomPlan.daylight(36.0), 1.0, "noon of the next day")
	check(RoomPlan.daylight(7.0) > 0.0 and RoomPlan.daylight(7.0) < 1.0, "the morning")
