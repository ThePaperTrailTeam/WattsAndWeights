class_name PaperValue
extends Control
## One line of a page with a value from a short list: its name at the left, and the
## value between two small arrows at the right. The left key and the right key change the
## value, and a click on an arrow changes it also.

## The player selected a different value.
signal value_chosen(value: Variant)

const LETTER: int = 15
const HIGH: float = 34.0
## The width of the area of one arrow.
const ARROW: float = 26.0
## The part of the line for the value and its arrows.
const VALUE_PART: float = 0.54

var caption: String = "":
	set(value):
		caption = value
		queue_redraw()
## The values, and the text of each one.
var values: Array = []
var texts: PackedStringArray = PackedStringArray()
var index: int = 0:
	set(value):
		index = clampi(value, 0, maxi(values.size() - 1, 0))
		queue_redraw()


func _init(text: String = "") -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0.0, HIGH)
	mouse_entered.connect(func() -> void: PaperChoice.take_keyboard(self))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	caption = text


## Gives the values with their texts, and the value that shows.
func set_values(new_values: Array, new_texts: PackedStringArray, value: Variant) -> void:
	values = new_values.duplicate()
	texts = new_texts.duplicate()
	index = maxi(values.find(value), 0)


## The value that shows.
func value() -> Variant:
	return values[index] if index < values.size() else null


## Goes to the next value (1) or to the value before (-1). The list has no end: after
## the last value, the first one comes.
func step(way: int) -> void:
	if values.size() < 2:
		return
	index = posmod(index + way, values.size())
	value_chosen.emit(value())


## The areas of the two arrows.
func arrow_rects() -> Array[Rect2]:
	var wide: float = _value_wide()
	return [Rect2(size.x - wide - 2.0 * ARROW, 0.0, ARROW, size.y), Rect2(size.x - ARROW, 0.0, ARROW, size.y)]


func _value_wide() -> float:
	# Each line of a page has the same width for its value, so the arrows are in two columns.
	return maxf(size.x * VALUE_PART - 2.0 * ARROW, 40.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			var areas: Array[Rect2] = arrow_rects()
			step(-1 if areas[0].has_point(button.position) else 1)
			accept_event()
	elif event.is_action_pressed("ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_accept"):
		step(1)
		accept_event()


func _draw() -> void:
	var item: RID = get_canvas_item()
	var px: int = TextSize.px(LETTER)
	var base: float = size.y / 2.0 + float(px) * 0.36
	var wide: float = ArtFonts.sans_medium().get_string_size(Language.of(caption), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	if has_focus():
		PaperArt.marker(item, Rect2(2.0, base - float(px) * 1.02, wide + 14.0, float(px) * 1.4), PaperTheme.MARKER)
	draw_string(ArtFonts.sans_medium(), Vector2(8.0, base), Language.of(caption), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, PaperTheme.INK)
	var areas: Array[Rect2] = arrow_rects()
	var text: String = Language.of(texts[index]) if index < texts.size() else ""
	var room: float = areas[1].position.x - areas[0].end.x
	draw_string(ArtFonts.typed_bold(), Vector2(areas[0].end.x, base), text, HORIZONTAL_ALIGNMENT_CENTER, room, px, PaperTheme.INK)
	# The two arrows are small strokes of a pen.
	var color: Color = PaperTheme.FOCUS if values.size() > 1 else PaperTheme.LINE
	for side: int in 2:
		var middle: Vector2 = areas[side].get_center()
		var way: float = -1.0 if side == 0 else 1.0
		draw_polyline(PackedVector2Array([middle + Vector2(-3.5 * way, -6.0), middle + Vector2(3.5 * way, 0.4), middle + Vector2(-3.0 * way, 6.5)]), color, 2.0, true)
	# A line below the value, as on a form.
	draw_line(Vector2(areas[0].end.x, base + 5.0), Vector2(areas[1].position.x, base + 5.6), PaperTheme.LINE, 1.0, true)
