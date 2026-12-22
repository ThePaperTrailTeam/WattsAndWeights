class_name SpeedSign
extends Control
## A small sign in the corner that shows a new speed for a moment. During a pause it stays.

const PLACE: Rect2 = Rect2(16.0, 14.0, 132.0, 46.0)
## The seconds that a new speed shows, and the last part of them in which it fades.
const SECONDS: float = 1.4
const FADE: float = 0.4
const GROUND: Color = Color(Tone.NIGHT_0, 0.86)

## The index in `SimClock.SPEEDS` that the sign knows, or -1.
var speed: int = -1

var _left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = PLACE.position
	size = PLACE.size
	visible = false


## Shows the speed if it is new. The first speed of a game shows only if it is a pause.
func show_speed(index: int) -> void:
	if index == speed:
		return
	var is_first: bool = speed < 0
	speed = index
	_left = 0.0 if is_first else SECONDS
	modulate.a = 1.0
	visible = is_paused() or not is_first
	queue_redraw()


func is_paused() -> bool:
	return speed == 0


## The words of the sign.
func text() -> String:
	return "Paused" if is_paused() else "Speed %s" % StatusBar.SPEED_NAMES[maxi(speed, 1)]


func _process(delta: float) -> void:
	if not visible or is_paused():
		return
	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	visible = _left > 0.0


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	var high: float = size.y if is_paused() else 28.0
	ink.box(Rect2(0.0, 0.0, size.x, high), GROUND)
	if is_paused():
		for x: float in [12.0, 19.0]:
			ink.box(Rect2(x, 9.0, 4.0, 13.0), Tone.BONE)
		ink.text(ArtFonts.sans_medium(), Vector2(12.0, 38.0), "Space continues", 12, Tone.BONE)
	else:
		for x: float in [11.0, 18.0]:
			ink.fill(PackedVector2Array([Vector2(x, 9.0), Vector2(x + 7.0, 14.5), Vector2(x, 20.0)]),
					Tone.BONE)
	ink.text(ArtFonts.sans_bold(), Vector2(33.0, 20.0), text(), 14, Tone.BONE)
