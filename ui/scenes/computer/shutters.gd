class_name Shutters
extends RefCounted
## The colors and the plain shapes of Shutters 99, the system of the work computer.
## It has the gray bevels of a PC from about 2000. Its own things are the name, the mark of
## a window shutter with one loose slat, and the wallpaper of a closed shutter.

const GRAY: Color = Color("c6c3b8")
const GRAY_HIGH: Color = Color("d8d5ca")
const LIGHT: Color = Color("f6f3e8")
const SHADOW: Color = Color("8a877d")
const DARK: Color = Color("22231f")
const TEXT: Color = Color("14151a")
const FIELD: Color = Color("fbf9f1")
const WALL: Color = Color("35706f")
const WALL_LOW: Color = Color("2c6362")
## The glass of a screen that has no power.
const GLASS_OFF: Color = Color("0d1116")
const NAME: String = "Shutters 99"


## A part that stands out: a button, a window, a bar.
static func raised(ink: Ink, rect: Rect2, face: Color = GRAY) -> void:
	ink.box(rect, DARK)
	ink.box(Rect2(rect.position, rect.size - Vector2(1.0, 1.0)), LIGHT)
	ink.box(Rect2(rect.position + Vector2(1.0, 1.0), rect.size - Vector2(2.0, 2.0)), SHADOW)
	ink.box(Rect2(rect.position + Vector2(1.0, 1.0), rect.size - Vector2(3.0, 3.0)), face)


## A part that lies low: a field, a list, a button that is down.
static func sunken(ink: Ink, rect: Rect2, face: Color = FIELD) -> void:
	ink.box(rect, LIGHT)
	ink.box(Rect2(rect.position, rect.size - Vector2(1.0, 1.0)), SHADOW)
	ink.box(Rect2(rect.position + Vector2(1.0, 1.0), rect.size - Vector2(2.0, 2.0)), GRAY)
	ink.box(Rect2(rect.position + Vector2(1.0, 1.0), rect.size - Vector2(3.0, 3.0)), DARK)
	ink.box(Rect2(rect.position + Vector2(2.0, 2.0), rect.size - Vector2(4.0, 4.0)), face)


## The plain face of a button.
static func button(ink: Ink, rect: Rect2, is_down: bool, is_hovered: bool = false) -> void:
	if is_down:
		sunken(ink, rect, GRAY_HIGH)
	else:
		raised(ink, rect, GRAY_HIGH if is_hovered else GRAY)


## The mark of the system: a window shutter. One slat came loose.
static func mark(ink: Ink, at: Vector2, side: float) -> void:
	var unit: float = side / 14.0
	ink.box(Rect2(at, Vector2(side * 0.8, side)), DARK)
	ink.box(Rect2(at + Vector2(unit, unit), Vector2(side * 0.8 - unit * 2.0, side - unit * 2.0)),
			LIGHT)
	var left: float = at.x + unit * 2.0
	var right: float = at.x + side * 0.8 - unit * 2.0
	for slat: int in 4:
		var y: float = at.y + unit * (2.0 + float(slat) * 2.9)
		if slat == 2:
			ink.fill(PackedVector2Array([
				Vector2(left, y), Vector2(right, y + unit * 2.2),
				Vector2(right, y + unit * 4.0), Vector2(left, y + unit * 1.8),
			]), Tone.SPOT)
		else:
			ink.box(Rect2(left, y, right - left, unit * 1.8), Tone.SPOT)
