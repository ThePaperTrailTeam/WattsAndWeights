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


## Its income minus its cost in one hour, with all rates of now. `step` pays the same money.
func profit_per_hour(_state: GameState) -> float:
	return 0.0


## Adds the mail of an event to `state.mailbox`, if the event has one. It gets the events of all areas. The values
## of a mail are texts and whole numbers only, because a save with another value does not load.
func mail(_state: GameState, _event: Dictionary) -> void:
	pass
