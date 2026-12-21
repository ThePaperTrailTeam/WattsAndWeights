class_name SimClock
extends RefCounted
## Turns real seconds into game hours. It has no node and no scene.

## The speeds that the player can choose. Index 0 is paused.
const SPEEDS: Array[float] = [0.0, 0.5, 1.0, 3.0, 10.0, 30.0, 100.0]
## At 1x, one real second is this many game hours. One game day is 10 seconds.
const HOURS_PER_SECOND: float = 2.4
## The longest real time that one frame can add. A long pause in the OS adds no more.
const MAX_FRAME: float = 0.25

## The chosen speed, as an index in `SPEEDS`. The start is 1x.
var index: int = 2
## The last index that is not 0. `toggle_pause` returns to it.
var _last_running: int = 2
## The part of an hour that is not yet a whole hour.
var _fraction: float = 0.0


## Adds one frame of real time and returns the whole game hours that it gives.
## A negative or not finite `delta` counts as 0.
func advance(delta: float) -> int:
	if not is_finite(delta) or delta < 0.0:
		delta = 0.0
	delta = minf(delta, MAX_FRAME)
	_fraction += delta * HOURS_PER_SECOND * speed()
	var whole: int = int(floorf(_fraction))
	_fraction -= float(whole)
	return whole


## Chooses a speed. The index is limited to the valid range.
func select(new_index: int) -> void:
	index = clampi(new_index, 0, SPEEDS.size() - 1)
	if index != 0:
		_last_running = index


## Pauses the clock. Called again, it returns to the last speed that was not 0.
func toggle_pause() -> void:
	if index == 0:
		index = _last_running
	else:
		index = 0


## The game speed of the chosen index. 0 when paused.
func speed() -> float:
	return SPEEDS[clampi(index, 0, SPEEDS.size() - 1)]
