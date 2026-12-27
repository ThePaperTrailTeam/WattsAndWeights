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


func test_the_chart_takes_other_words_and_units() -> void:
	var chart: DayChart = DayChart.new()
	chart.size = Vector2(DayChart.SIDE + DayChart.RIGHT + 240.0, 130.0)
	chart.words = "All: %s kW, servers: %s kW, contract: %s kW"
	chart.unit = 1000.0
	var values: Array[PackedFloat64Array] = []
	for value: float in [42000.0, 30000.0, 50000.0]:
		var list: PackedFloat64Array = PackedFloat64Array()
		list.resize(24)
		list.fill(value)
		values.append(list)
	chart.show_day(values[0], values[1], values[2], 13)
	equal(chart._get_tooltip(Vector2(DayChart.SIDE + 5.0, 10.0)),
			"Today, 00:00\nAll: 42 kW, servers: 30 kW, contract: 50 kW", "kilowatts")
	chart.free()
