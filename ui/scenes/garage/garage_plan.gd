class_name GaragePlan
extends RefCounted
## The steps of the light in the garage, and a number that looks random. All functions are
## static. `GarageLayout` has the places of the things.

## The hours at which the light changes when the game runs fast: night, dawn, morning,
## afternoon, dusk.
const KEY_HOURS: Array[int] = [1, 6, 10, 14, 18]


## The index in `KEY_HOURS` of the step of light that an hour belongs to.
static func key_index(hour: int) -> int:
	var time: int = posmod(hour, 24)
	if time >= 5 and time < 8:
		return 1
	if time >= 8 and time < 12:
		return 2
	if time >= 12 and time < 17:
		return 3
	if time >= 17 and time < 21:
		return 4
	return 0


## A number from 0 to 1 that is always the same for the same two numbers.
static func chance(a: int, b: int) -> float:
	var value: int = (a * 73856093) ^ (b * 19349663)
	value = (value ^ (value >> 13)) * 1274126177
	return float(absi(value) % 1000) / 1000.0
