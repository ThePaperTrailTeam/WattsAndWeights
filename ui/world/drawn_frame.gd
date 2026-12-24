class_name DrawnFrame
extends RefCounted
## The rule for each owner of a viewport: a step that needs a picture waits until the engine drew it.
##
## The engine does not draw a frame in each turn of `_process`. While the window goes to the full
## screen, while it is minimized, and while a different window covers it, the game runs and
## nothing draws. `SubViewport.UPDATE_ONCE` is only a wish for the next frame that the engine
## draws. An owner that counts turns takes the next step too early: its pictures are empty, and
## a 3D picture that gets too small before its frame can stop the program.
##
## So an owner calls `ask` when it wants a picture, and it goes on only if `is_drawn` is true.

## The size of a viewport that does not draw. It keeps no video memory.
const IDLE_SIZE: Vector2i = Vector2i(2, 2)
## With no screen, nothing draws at all, and no step waits.
const NO_SCREEN: int = -1

## A test gives its own number of drawn frames here: `func() -> int`.
static var counter: Callable = Callable()

var _asked: int = NO_SCREEN


## The frames that the engine drew since the start.
static func count() -> int:
	if counter.is_valid():
		return counter.call()
	return NO_SCREEN if DisplayServer.get_name() == "headless" else Engine.get_frames_drawn()


## A viewport that does not draw gets small. The order is important: a wish for a picture that
## still waits must go first, or the engine draws the 3D world into the small size.
static func rest(view: SubViewport) -> void:
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.size = IDLE_SIZE


## Something needs the next frame that the engine draws.
func ask() -> void:
	_asked = count()


## True if the engine drew this number of frames after `ask`, or if nobody asked.
func is_drawn(frames: int = 1) -> bool:
	return _asked == NO_SCREEN or count() == NO_SCREEN or count() - _asked >= frames
