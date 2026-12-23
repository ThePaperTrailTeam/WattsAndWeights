class_name MusicLayers
extends RefCounted
## How loud each layer of the garage music is. The pad always plays. A different layer comes in
## when the profit for each second reaches its limit, and it goes out far below this limit, so a
## small swing does not switch it on and off. It has no node and no player.

const NAMES: Array[String] = ["pad", "bass", "keys", "drums"]
## The profit for each second at 1x, as the status bar shows it, at which a layer comes in.
## 0.5 is a first PC with some users, 2 is the goal of $20 each day, and 5 is the goal of $50.
const LIMITS: Array[float] = [-INF, 0.5, 2.0, 5.0]
## A layer goes out below this part of its limit.
const KEEP: float = 0.6
## The real seconds of a full fade.
const FADE: float = 6.0

## The gain of each layer now, from 0 to 1.
var levels: Array[float] = [0.0, 0.0, 0.0, 0.0]

var _is_on: Array[bool] = [true, false, false, false]


## Selects the layers for this profit.
func choose(per_second: float) -> void:
	for index: int in range(1, NAMES.size()):
		_is_on[index] = per_second >= LIMITS[index] * (KEEP if _is_on[index] else 1.0)


## Moves each gain one step to its goal. The speed of the game does not change the fade.
func advance(delta: float) -> void:
	for index: int in levels.size():
		levels[index] = move_toward(levels[index], 1.0 if _is_on[index] else 0.0, delta / FADE)


## Silence. The layers that are on fade in again with `advance`.
func silence() -> void:
	levels.fill(0.0)


## The names of the layers that are on.
func names() -> Array[String]:
	var found: Array[String] = []
	for index: int in NAMES.size():
		if _is_on[index]:
			found.append(NAMES[index])
	return found
