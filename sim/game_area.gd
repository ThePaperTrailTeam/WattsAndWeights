class_name GameArea
extends RefCounted
## The common form of an area that has its own data. Each area extends this class and changes the functions that it
## needs. `GameState.areas` holds one object of each area.
## An area gets the state in each call and does not keep it. Two objects that hold each other are never freed.
## Its events go into `state._events`, and its money goes through `state._pay`.


## One new object of each area of the game, in the order of the hour step.
static func all() -> Array[GameArea]:
	return []


## The hour of this area. It comes after the contracts and the API, and before the users.
func step(_state: GameState) -> void:
	pass
