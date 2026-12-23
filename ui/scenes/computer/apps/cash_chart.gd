class_name CashChart
extends Control
## One bar for the cash at the end of each day. The bar of today has the spot color, and a
## bar below zero is red. The two lines are zero and the highest value.

const SIDE: float = 64.0
const WIDEST: float = 14.0

var bars: PackedFloat64Array = PackedFloat64Array()


func _init() -> void:
	custom_minimum_size = Vector2(200.0, 90.0)
	resized.connect(queue_redraw)


func show_bars(new_bars: PackedFloat64Array) -> void:
	bars = new_bars
	queue_redraw()


## The day of the bar at this place, as the number of days before today, or -1.
func bar_at(x: float) -> int:
	if bars.is_empty() or x < SIDE:
		return -1
	var index: int = floori((x - SIDE) / _step())
	return bars.size() - 1 - index if index < bars.size() else -1


func _get_tooltip(at: Vector2) -> String:
	var ago: int = bar_at(at.x)
	if ago < 0:
		return ""
	var when: String = "Now" if ago == 0 else (
			"Yesterday, at the end of the day" if ago == 1 else "%d days ago, at the end of the day" % ago)
	return "%s: %s" % [when, UiKit.cash(bars[bars.size() - 1 - ago])]


## The highest and the lowest value of the chart. Zero is always there.
func limits() -> Vector2:
	var high: float = 0.0
	var low: float = 0.0
	for value: float in bars:
		high = maxf(high, value)
		low = minf(low, value)
	return Vector2(low, high if high > low else low + 1.0)


func _step() -> float:
	return minf((size.x - SIDE - 6.0) / float(maxi(bars.size(), 1)), WIDEST)


func _draw() -> void:
	get_theme_stylebox("panel", "Well").draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	var text: Color = get_theme_color("font_color", "Label")
	var font: Font = get_theme_font("font", "NumberLabel")
	var span: Vector2 = limits()
	var top: float = 14.0
	var high: float = size.y - 26.0
	var zero: float = top + high * span.y / (span.y - span.x)
	var ground: Rect2 = Rect2(SIDE, top, size.x - SIDE - 6.0, high)
	draw_rect(Rect2(ground.position.x, zero, ground.size.x, 1.0), text)
	var marks: Array[float] = [span.y, 0.0]
	if span.x < 0.0:
		marks.append(span.x)
	for mark: float in marks:
		var y: float = top + high * (span.y - mark) / (span.y - span.x)
		draw_string(font, Vector2(4.0, y + 4.0), StatusBar.short_money(mark, 7),
				HORIZONTAL_ALIGNMENT_RIGHT, SIDE - 10.0, TextSize.px(12), text)
	var step: float = _step()
	var blue: Color = (get_theme_stylebox("selected", "Tree") as OsBevel).face
	for index: int in bars.size():
		var tall: float = high * absf(bars[index]) / (span.y - span.x)
		var color: Color = Tone.SPOT if index == bars.size() - 1 else blue
		if bars[index] < 0.0:
			color = get_theme_color("font_color", "BadLabel")
		draw_rect(Rect2(SIDE + float(index) * step, zero - tall if bars[index] >= 0.0 else zero,
				maxf(step - (1.0 if step < 6.0 else 3.0), 1.0), maxf(tall, 1.0)), color)
