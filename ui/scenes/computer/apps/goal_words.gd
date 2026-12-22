class_name GoalWords
extends RefCounted
## The goals of the garage in words, for the program and for the line of the guide. All
## functions are static.

const REPAIRS: String = "repairs_3"


## How much is done, such as `1 of 2` or `$4.10 of $20`.
static func progress(id: String, state: GameState) -> String:
	var now: Vector2 = Goals.progress(id, state)
	if id.begins_with("day_"):
		return "%s of %s" % [UiKit.money(now.x), UiKit.money(now.y).trim_suffix(".00")]
	return "%s of %s" % [UiKit.count(floori(now.x)), UiKit.count(roundi(now.y))]


## The share that is done, from 0 to 1.
static func share(id: String, state: GameState) -> float:
	var now: Vector2 = Goals.progress(id, state)
	return clampf(now.x / now.y, 0.0, 1.0)


## The first goal that is not done and that the player can reach, or an empty text.
static func next(state: GameState, can_repair: bool) -> String:
	for id: String in Goals.LIST:
		if not state.goals_done.has(id) and (can_repair or id != REPAIRS):
			return id
	return ""
