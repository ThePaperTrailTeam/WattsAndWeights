class_name PaperRuler
extends Control
## One line of a page with a value from 0 to 1: its name, a ruler that a pen drew, the
## mark of a red pen at the value, and the value as a number. The left key and the right
## key move the mark by one step, and the pointer puts it at a place.

## The player moved the mark.
signal value_changed(value: float)

const LETTER: int = 15
const HIGH: float = 38.0

var caption: String = "":
	set(new_caption):
		caption = new_caption
		queue_redraw()

## The way of one push of an arrow key. The mark is always on a step.
var step: float = 0.05
## The value, from 0 to 1.
var value: float = 0.0:
	set(new_value):
		var next: float = clampf(snappedf(new_value, step), 0.0, 1.0)
		if next != value:
			value = next
			queue_redraw()
			if not _is_silent:
				value_changed.emit(value)

var _is_dragging: bool = false
var _is_silent: bool = false


func _init(text: String = "") -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0.0, HIGH)
	mouse_entered.connect(func() -> void: PaperChoice.take_keyboard(self))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	caption = text


## Puts the mark at a value, and tells nothing.
func set_value_no_signal(new_value: float) -> void:
	_is_silent = true
	value = new_value
	_is_silent = false


## The ruler: from its left end to its right end, at the height of its line.
func ruler() -> Rect2:
	var from: float = maxf(size.x * 0.36, 96.0)
	return Rect2(from, size.y / 2.0 + 4.0, maxf(size.x - from - 52.0, 20.0), 0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging = button.pressed
			if button.pressed:
				_put(button.position.x)
			accept_event()
	elif event is InputEventMouseMotion and _is_dragging:
		_put((event as InputEventMouseMotion).position.x)
		accept_event()
	elif event.is_action_pressed("ui_left", true):
		value -= step
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		value += step
		accept_event()


func _put(x: float) -> void:
	var line: Rect2 = ruler()
	value = clampf((x - line.position.x) / line.size.x, 0.0, 1.0)


func _draw() -> void:
	var item: RID = get_canvas_item()
	var px: int = TextSize.px(LETTER)
	var base: float = size.y / 2.0 + float(px) * 0.36
	var wide: float = ArtFonts.sans_medium().get_string_size(Language.of(caption), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	if has_focus():
		PaperArt.marker(item, Rect2(2.0, base - float(px) * 1.02, wide + 14.0, float(px) * 1.4), PaperTheme.MARKER)
	draw_string(ArtFonts.sans_medium(), Vector2(8.0, base), Language.of(caption), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, PaperTheme.INK)
	var line: Rect2 = ruler()
	var y: float = line.position.y
	# A hand drew the line: it is not exactly level.
	draw_line(Vector2(line.position.x, y), Vector2(line.end.x, y + 0.8), PaperTheme.INK, 1.3, true)
	for tick: int in 11:
		var x: float = lerpf(line.position.x, line.end.x, float(tick) / 10.0)
		draw_line(Vector2(x, y + 0.08 * float(tick)), Vector2(x, y - (9.0 if tick % 5 == 0 else 5.0)), PaperTheme.INK, 1.0, true)
	var mark: float = lerpf(line.position.x, line.end.x, value)
	draw_colored_polygon(PackedVector2Array([Vector2(mark - 5.0, y - 20.0), Vector2(mark + 5.5, y - 19.4), Vector2(mark + 0.4, y - 2.0)]), PaperTheme.BAD)
	draw_string(ArtFonts.typed_bold(), Vector2(line.end.x + 14.0, base), "%d" % roundi(value * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, PaperTheme.INK)
