class_name SpeedSign
extends Control
## A small sign in the corner that shows a new speed for a moment. During a pause it stays.
## Beside it, one line gives a short answer to the player, or a warning that stays.

const SIZE: Vector2 = Vector2(132.0, 46.0)
const PLACE: Vector2 = Vector2(16.0, 14.0)
## The line stands beside the letter of the way back.
const LINE_AT: Vector2 = Vector2(244.0, 6.0)
const LINE_HIGH: float = 28.0
## The seconds that a new speed shows, and the last part of them in which it fades.
const SECONDS: float = 1.4
const FADE: float = 0.4
const GROUND: Color = Color(Tone.NIGHT_0, 0.86)

## The index in `SimClock.SPEEDS` that the sign knows, or -1.
var speed: int = -1
## A text that stays until the owner takes it away, or an empty text.
var warning: String = "":
	set(value):
		if value != warning:
			warning = value
			_line.queue_redraw()

var _left: float = 0.0
var _answer: String = ""
var _answer_left: float = 0.0
var _sign: StatusBar.Value
var _line: StatusBar.Value


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sign = _part(_paint_sign)
	_sign.size = SIZE
	_sign.position = PLACE
	_sign.visible = false
	_line = _part(_paint_line)
	_line.position = LINE_AT
	_line.size = Vector2(700.0, LINE_HIGH)


func _part(paint: Callable) -> StatusBar.Value:
	var made: StatusBar.Value = StatusBar.Value.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.paint = paint
	add_child(made)
	return made


## At the computer, the screen is where the sign stands in the other places.
func stand_at(place: String) -> void:
	_sign.position = PLACE if place != "computer" else Vector2(size.x - SIZE.x - 16.0, size.y - 160.0)


## Shows a short answer for some seconds.
func say(text: String) -> void:
	_answer = OsNotices.split(text)[0]
	_answer_left = OsNotices.seconds_for(_answer)
	_line.queue_redraw()


## The text of the line. An answer is above a warning for its time.
func line() -> String:
	return warning if _answer.is_empty() else _answer


func is_shown() -> bool:
	return _sign.visible


## Shows the speed if it is new. The first speed of a game shows only if it is a pause.
func show_speed(index: int) -> void:
	if index == speed:
		return
	var is_first: bool = speed < 0
	speed = index
	_left = 0.0 if is_first else SECONDS
	_sign.modulate.a = 1.0
	_sign.visible = is_paused() or not is_first
	_sign.queue_redraw()


func is_paused() -> bool:
	return speed == 0


## The words of the sign.
func text() -> String:
	return "Paused" if is_paused() else "Speed %s" % StatusBar.SPEED_NAMES[maxi(speed, 1)]


func _process(delta: float) -> void:
	if not _answer.is_empty():
		_answer_left -= delta
		if _answer_left <= 0.0:
			_answer = ""
			_line.queue_redraw()
	if not _sign.visible or is_paused():
		return
	_left -= delta
	_sign.modulate.a = clampf(_left / FADE, 0.0, 1.0)
	_sign.visible = _left > 0.0


func _paint_line(ink: Ink) -> void:
	if line().is_empty():
		return
	var wide: float = Ink.width_of(ArtFonts.sans_bold(), line(), 14)
	ink.box(Rect2(0.0, 0.0, wide + 44.0, LINE_HIGH), GROUND)
	Shutters.warning(ink, Vector2(10.0, 6.0), 15.0, Tone.SPOT)
	ink.text(ArtFonts.sans_bold(), Vector2(34.0, 19.0), line(), 14, Tone.BONE)


func _paint_sign(ink: Ink) -> void:
	var high: float = SIZE.y if is_paused() else 28.0
	ink.box(Rect2(0.0, 0.0, SIZE.x, high), GROUND)
	if is_paused():
		for x: float in [12.0, 19.0]:
			ink.box(Rect2(x, 9.0, 4.0, 13.0), Tone.BONE)
		ink.text(ArtFonts.sans_medium(), Vector2(12.0, 38.0), "Space continues", 12, Tone.BONE)
	else:
		for x: float in [11.0, 18.0]:
			ink.fill(PackedVector2Array([Vector2(x, 9.0), Vector2(x + 7.0, 14.5), Vector2(x, 20.0)]),
					Tone.BONE)
	ink.text(ArtFonts.sans_bold(), Vector2(33.0, 20.0), text(), 14, Tone.BONE)
