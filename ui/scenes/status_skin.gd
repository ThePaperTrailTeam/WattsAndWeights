class_name StatusSkin
extends RefCounted
## The look of the numbers on the task bar of Shutters 99. It draws only. `StatusBar` owns
## the places and the values. An item draws from its own top left corner.

## The base lines of the head and of the number, from the top of a value.
const HEAD_Y: float = 11.0
const NUMBER_Y: float = 28.5
const NUMBER_X: float = 8.0
const NUMBER_SIZE: int = 15
## The low field behind a number, and a key.
const FIELD_Y: float = 14.0
const FIELD_HIGH: float = 20.0
const KEY_Y: float = 7.0
const KEY_HIGH: float = 26.0


## What an item shows about the pointer and the keyboard.
class Look:
	var scheme: OsScheme = OsScheme.standard()
	var hovered: bool = false
	var pushed: bool = false
	var focused: bool = false


## One value: a small head and a number in a low field. `share` draws a scale beside the
## head, if it is zero or more. `is_bad` is for a warning only.
static func value(ink: Ink, look: Look, size: Vector2, head: String, number: String,
		share: float, is_bad: bool) -> void:
	Shutters.sunken(ink, Rect2(2.0, FIELD_Y, size.x - 4.0, FIELD_HIGH), look.scheme)
	ink.text(ArtFonts.sans_bold(), Vector2(NUMBER_X - 4.0, HEAD_Y), head, 11, look.scheme.text)
	if share >= 0.0:
		var scale: Rect2 = Rect2(NUMBER_X + 46.0, 4.0, size.x - NUMBER_X - 50.0, 6.0)
		ink.box(scale, look.scheme.field)
		ink.frame(scale, look.scheme.text, 1.0)
		ink.box(Rect2(scale.end.x - 13.0, scale.position.y, 13.0, scale.size.y), look.scheme.bad)
		ink.box(Rect2(scale.position, Vector2(scale.size.x * clampf(share, 0.0, 1.0),
				scale.size.y)), look.scheme.bad if is_bad else look.scheme.text)
	ink.text(ArtFonts.typed_bold(), Vector2(NUMBER_X, NUMBER_Y), number,
			fit(ArtFonts.typed_bold(), number, NUMBER_SIZE, size.x - NUMBER_X - 5.0),
			look.scheme.bad if is_bad else look.scheme.text)


static func speed(ink: Ink, look: Look, size: Vector2, name: String, is_on: bool) -> void:
	var move: float = _key(ink, look, size, is_on or look.pushed)
	var middle: float = size.x / 2.0 + move
	if name.is_empty():
		ink.icon("pause", Vector2(middle - 8.0, KEY_Y + 5.0 + move), 16.0, look.scheme.text)
	else:
		ink.text_center(ArtFonts.typed_bold(), Vector2(middle, KEY_Y + 17.0 + move), name, 12,
				look.scheme.text)


## The number of alerts. It is red only if one of them is a warning.
static func alert(ink: Ink, look: Look, size: Vector2, count: int, is_red: bool) -> void:
	var move: float = _key(ink, look, size, look.pushed)
	var text: String = str(mini(count, 99))
	if count > 0:
		Shutters.warning(ink, Vector2(6.0, KEY_Y + 5.0) + Vector2(move, move), 16.0,
				Tone.RED if is_red else Tone.SPOT)
	else:
		ink.icon("warning", Vector2(5.0, KEY_Y + 4.5), 17.0, look.scheme.text)
	ink.text(ArtFonts.sans_bold(), Vector2(27.0 + move, KEY_Y + 18.0 + move), text,
			fit(ArtFonts.sans_bold(), text, 13, size.x - 29.0), look.scheme.text)


## The largest font size, up to `size`, at which the text is not wider than `room`.
static func fit(font: Font, text: String, size: int, room: float) -> int:
	var used: int = size
	while used > 7 and Ink.width_of(font, text, used) > room:
		used -= 1
	return used


## A gray key. It returns the step of its text: a key that is down moves its text.
static func _key(ink: Ink, look: Look, size: Vector2, is_down: bool) -> float:
	var key: Rect2 = Rect2(0.0, KEY_Y, size.x, KEY_HIGH)
	Shutters.button(ink, key, is_down, look.hovered, look.scheme)
	if look.focused:
		Shutters.dots(ink, key.grow(-4.0), look.scheme.text)
	return 1.0 if is_down else 0.0
