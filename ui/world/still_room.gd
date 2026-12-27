@abstract
class_name StillRoom
extends Control
## A room of the stage: the still view of its 3D world, and the things that draw in 2D above it. The
## stage has one room in the tree at a time: `GarageRoom`, or a `WorkRoom`.

## False with the setting for less motion: the view does not walk, and nothing turns.
var motion: bool = true:
	set(value):
		motion = value
		_redraw_live()

## True while a message waits on the computer: a light on the monitor pulses slowly. The owner sets it.
var is_waiting: bool = false:
	set(value):
		is_waiting = value
		_redraw_live()

## True while the system itself fills the glass of the monitor. The stage sets it.
var has_system: bool = false:
	set(value):
		has_system = value
		_redraw_live()


@abstract func still() -> StillView


## The 3D world of the room.
@abstract func world() -> StillWorld


## Shows a game.
@abstract func bind(state: GameState) -> void


## Shows the state again.
@abstract func refresh() -> void


## Ends each move at once.
@abstract func settle() -> void


## Draws the 2D things of the room again, after the view changed.
@abstract func repaint() -> void


## How much power the lamps have that the weights of the still view do not tell, from 0 to 1.
func lamp_power() -> float:
	return 1.0


@abstract func set_clock_speed(speed: float) -> void


## Draws the 2D things that move again.
@abstract func _redraw_live() -> void


## Turns the click areas and the labels of the full room on or off.
func set_active(_is_on: bool) -> void:
	pass


## Turns the click area of the note on or off.
func set_note_active(_is_on: bool) -> void:
	pass


## Uses the colors of `LampLook` of now.
func use_lamps() -> void:
	still().world.use_lamps()
	still().refresh()


## Uses the low or the high light quality.
func set_low_quality(is_low: bool) -> void:
	if still().is_low != is_low:
		still().is_low = is_low
		still().refresh()
