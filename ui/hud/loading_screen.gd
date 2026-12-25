class_name LoadingScreen
extends Control
## A flat picture of the closed door. It covers the start, while the 3D room draws its pictures. The
## picture has the size and the place of the live door, so the change to the live door does not jump.
## The time of the game waits behind it.
##
## The first start on a computer is slow, because the graphics card compiles its programs. Then a second
## line of text says so. The first line is in the picture, because the engine draws the same file before
## the first script runs. `tools/door_picture.gd` makes the picture.

const FADE: float = 0.25
## The size of the picture of the door. It is wide, so that it fills each window up to 32:9.
const PICTURE_SIZE: Vector2i = Vector2i(3888, 1080)
const PICTURE: Texture2D = preload("res://assets/start/door.png")
## The line in the picture. It must be true for each start.
const LINE: String = "The game prepares the garage."
const FIRST_LINE: String = "The first start takes longer."
## The size of the letters in a window that is 720 units high, and the places of the two lines as a part
## of the height of the window. The ground in front of the door is dark and empty there.
const LETTER: float = 17.0
const LINE_AT: float = 0.945
const FIRST_LINE_AT: float = 0.978
## The game starts after this time, also with a room that is not ready. The first
## start on a computer is slow, because the graphics card compiles its programs.
const MOST_SECONDS: float = 20.0

## True if the cache of the engine was empty at the start of the program. The first scene sets it.
static var is_first_start: bool = false

var _seconds: float = 0.0
var _frame: DrawnFrame = DrawnFrame.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(queue_redraw)


func open() -> void:
	_seconds = 0.0
	modulate.a = 1.0
	visible = true


## Moves the screen by one frame. It fades when the room is ready. While the engine draws nothing,
## the room makes no pictures, so the time stands.
func advance(delta: float, is_ready: bool) -> void:
	if not visible or not _frame.is_drawn():
		return
	_frame.ask()
	_seconds += delta
	if is_ready or _seconds > MOST_SECONDS:
		modulate.a -= delta / FADE
		visible = modulate.a > 0.0


## True until the room is ready. During the fade, the game already works.
func is_waiting() -> bool:
	return visible and modulate.a >= 1.0


## The place of the picture in a window. The camera of the door keeps its angle from the top to the
## bottom, so the picture keeps the height of the window, and its middle is the middle of the window.
static func picture_rect(window: Vector2) -> Rect2:
	var wide: float = window.y * float(PICTURE_SIZE.x) / float(PICTURE_SIZE.y)
	return Rect2((window.x - wide) / 2.0, 0.0, wide, window.y)


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	var place: Rect2 = picture_rect(size)
	if place.position.x > 0.0:
		# Only a very wide window has space at the sides. No color is below the picture, because two
		# layers make the change to the live door dark.
		ink.box(Rect2(0.0, 0.0, place.position.x, size.y), Tone.NIGHT_0)
		ink.box(Rect2(place.end.x, 0.0, size.x - place.end.x, size.y), Tone.NIGHT_0)
	draw_texture_rect(PICTURE, place, false)
	if is_first_start:
		write(self, FIRST_LINE, FIRST_LINE_AT, size)


## Writes one of the two lines in a window. The tool uses it for the line in the picture.
static func write(item: CanvasItem, text: String, at: float, window: Vector2) -> void:
	var letter: int = roundi(LETTER * window.y / 720.0)
	Ink.new(item).text_center(ArtFonts.sans_medium(), Vector2(window.x / 2.0, window.y * at).round(), text, letter, Tone.BONE)
