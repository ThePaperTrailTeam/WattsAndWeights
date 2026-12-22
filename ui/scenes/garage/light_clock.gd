class_name LightClock
extends RefCounted
## The hour that the light of the garage shows. At a low speed it is the hour of the game.
## From 10x, a day of the game is one second or less, so the light moves in a few steps,
## in order, and each step stays for a moment. Thus the room does not flicker.

## From this speed, the light moves in steps.
const STEP_SPEED: float = 10.0
## The seconds that one step of light stays.
const HOLD: float = 0.6

## The hour that the light shows, from 0 to 23.
var hour: int = 0

var _since: float = HOLD


## Moves the clock. Returns true if the light changed.
func advance(delta: float, real_hour: int, speed: float) -> bool:
	_since += delta
	var before: int = hour
	if speed < STEP_SPEED:
		hour = posmod(real_hour, 24)
		return hour != before
	var shown: int = GaragePlan.key_index(hour)
	if shown == GaragePlan.key_index(real_hour) or _since < HOLD:
		return false
	hour = GaragePlan.KEY_HOURS[(shown + 1) % GaragePlan.KEY_HOURS.size()]
	_since = 0.0
	return true
