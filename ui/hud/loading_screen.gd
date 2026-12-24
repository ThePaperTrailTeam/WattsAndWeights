class_name LoadingScreen
extends Control
## A dark screen with the name of the game. It covers the first second, while the 3D room
## draws its pictures. The time of the game waits behind it.

const FADE: float = 0.25
## The game starts after this time, also with a room that is not ready. The first
## start on a computer is slow, because the graphics card compiles its programs.
const MOST_SECONDS: float = 20.0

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


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	ink.box(Rect2(Vector2.ZERO, size), Tone.NIGHT_0)
	var middle: Vector2 = (size / 2.0).round()
	ink.text_center(ArtFonts.head(), middle, "WATTS & WEIGHTS", 40, Tone.BONE)
	ink.text_center(ArtFonts.sans_medium(), middle + Vector2(0.0, 30.0), "The lights warm up.", 15,
			Tone.TINT)
