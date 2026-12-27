extends TestCase
## The day and the night shift of the racks in the hall.


func test_the_night_comes_from_the_curve_of_the_api() -> void:
	equal([ShiftPlan.night_start(), ShiftPlan.night_end(), ShiftPlan.night_hours()], [21, 8, 11], "the hours")
	for hour: int in ApiDesk.DAY:
		equal(ShiftPlan.is_night(hour), hour >= 21 or hour < 8, "the hour %d" % hour)
		equal(ShiftPlan.is_change(hour), hour == 21 or hour == 8, "a change at %d" % hour)
		check(not ShiftPlan.is_night(hour) or ApiDesk.curve(hour) < ApiDesk.MIDDLE, "few requests at %d" % hour)
