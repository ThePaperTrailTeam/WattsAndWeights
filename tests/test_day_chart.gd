extends TestCase
## The chart of the 24 hours of the API.


func test_the_chart_finds_its_hours() -> void:
	var chart: DayChart = DayChart.new()
	chart.size = Vector2(DayChart.SIDE + DayChart.RIGHT + 240.0, 130.0)
	equal(chart.hour_at(100.0), -1, "no values")
	var list: PackedFloat64Array = PackedFloat64Array()
	for hour: int in 24:
		list.append(float(hour))
	chart.show_day(list, list, list, 13)
	equal([chart.hour_at(10.0), chart.hour_at(DayChart.SIDE + 5.0), chart.hour_at(DayChart.SIDE + 235.0)], [-1, 0, 23], "hours")
	check(chart._get_tooltip(Vector2(DayChart.SIDE + 135.0, 10.0)).begins_with("Today, 13:00"), "today")
	check(chart._get_tooltip(Vector2(DayChart.SIDE + 145.0, 10.0)).begins_with("Yesterday, 14:00"), "yesterday")
	var big: PackedFloat64Array = list.duplicate()
	big.fill(9000.0)
	chart.show_day(list, list, big, 13)
	check(chart.highest() < 40.0, "a large room does not make the bars small")
	chart.free()
