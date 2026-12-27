class_name DayChart
extends Control
## The 24 hours of a day: one bar for each hour, in two parts, and a line for the room. For the API, the lower
## part is the requests that got an answer, the upper part is the ones that got none, and the line is the
## room of the hall. The hours after now are the ones of yesterday.

const SIDE: float = 58.0
const RIGHT: float = 6.0
const TOP: float = 12.0
const FOOT: float = 20.0
## A label stands below each of these hours.
const LABEL_HOURS: int = 3
## The part of the color that a bar of yesterday keeps.
const OLD: float = 0.45

## The text of a chart with no values.
var empty: String = "The first requests show here."
## The words for one hour, with the texts of its bar, of the lower part, and of the line.
var words: String = "Wanted: %s users\nGot an answer: %s users\nRoom: %s users"
## The number of a value on the chart is the value divided by this.
var unit: float = 1.0
## The color of the upper part of a bar. A color that nobody sees gives the one of a bad thing.
var rest_color: Color = Color.TRANSPARENT
var wanted: PackedFloat64Array = PackedFloat64Array()
var served: PackedFloat64Array = PackedFloat64Array()
var room: PackedFloat64Array = PackedFloat64Array()
## The last hour of the day that has a value of today, or -1 at midnight.
var last_hour: int = -1


func _init() -> void:
	custom_minimum_size = Vector2(300.0, 130.0)
	resized.connect(queue_redraw)


## The three lists have 24 values each. `new_last` is the last hour that is over today.
func show_day(new_wanted: PackedFloat64Array, new_served: PackedFloat64Array, new_room: PackedFloat64Array,
		new_last: int) -> void:
	wanted = new_wanted
	served = new_served
	room = new_room
	last_hour = new_last
	queue_redraw()


## The highest value of the chart, at least 1. The line of a room far above the bars is not in it.
func highest() -> float:
	var top: float = 1.0
	for value: float in wanted:
		top = maxf(top, value)
	var line: float = 0.0
	for value: float in room:
		line = maxf(line, value)
	return maxf(top, minf(line, top * 1.5)) * 1.05


## The hour of the bar at this place, or -1.
func hour_at(x: float) -> int:
	if wanted.is_empty() or x < SIDE or x >= size.x - RIGHT:
		return -1
	return clampi(floori((x - SIDE) / _step()), 0, wanted.size() - 1)


func _get_tooltip(at: Vector2) -> String:
	var hour: int = hour_at(at.x)
	if hour < 0:
		return ""
	return "%s, %02d:00\n" % ["Today" if hour <= last_hour else "Yesterday", hour] \
			+ words % [_number(wanted[hour]), _number(served[hour]), _number(room[hour])]


func _number(value: float) -> String:
	return UiKit.count(roundi(value / unit))


func _step() -> float:
	return (size.x - SIDE - RIGHT) / float(maxi(wanted.size(), 1))


func _draw() -> void:
	get_theme_stylebox("panel", "Well").draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	var text: Color = get_theme_color("font_color", "Label")
	if ApiDesk.sum(wanted) <= 0.0:
		draw_string(get_theme_font("font", "Label"), Vector2(0.0, size.y / 2.0), Language.of(empty),
				HORIZONTAL_ALIGNMENT_CENTER, size.x, TextSize.px(14), text)
		return
	var rest: Color = rest_color if rest_color.a > 0.0 else get_theme_color("font_color", "BadLabel")
	var blue: Color = (get_theme_stylebox("selected", "Tree") as OsBevel).face
	var font: Font = get_theme_font("font", "NumberLabel")
	var small: int = TextSize.px(12)
	var most: float = highest()
	var high: float = size.y - TOP - FOOT
	var ground: float = TOP + high
	var step: float = _step()
	draw_rect(Rect2(SIDE, ground, size.x - SIDE - RIGHT, 1.0), text)
	for part: float in [1.0, 0.5, 0.0]:
		draw_string(font, Vector2(4.0, ground - high * part + 4.0), _number(most * part),
				HORIZONTAL_ALIGNMENT_RIGHT, SIDE - 10.0, small, text)
	for hour: int in wanted.size():
		var x: float = SIDE + float(hour) * step
		var fade: float = 1.0 if hour <= last_hour else OLD
		var good: float = high * served[hour] / most
		var all: float = high * wanted[hour] / most
		draw_rect(Rect2(x + 1.0, ground - good, step - 2.0, good), Color(blue, fade))
		if all - good >= 0.5:
			draw_rect(Rect2(x + 1.0, ground - all, step - 2.0, all - good), Color(rest, fade))
		if hour % LABEL_HOURS == 0:
			draw_string(font, Vector2(x, size.y - 5.0), "%02d" % hour, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small, text)
	for hour: int in wanted.size():
		if room[hour] <= 0.0:
			continue
		var y: float = maxf(ground - high * room[hour] / most, TOP - 6.0)
		draw_rect(Rect2(SIDE + float(hour) * step, y - 1.0, step, 2.0), text)
