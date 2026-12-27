class_name GoalWords
extends RefCounted
## The goals in words, for the program and for the line of the guide. All
## functions are static.


## A money goal from this size has no cents, so that the text fits into its column.
const LARGE: float = 1000.0


## How much is done, such as `1 of 2`, `$4.10 of $20`, or `$2,144 of $10,000`.
static func progress(id: String, state: GameState) -> String:
	var now: Vector2 = Goals.progress(id, state)
	if id.begins_with("day_"):
		# The sum goes down to the full dollar, so that it never shows a goal as done too early.
		var sum: float = now.x if now.y < LARGE else floorf(now.x)
		return "%s of %s" % [UiKit.money(sum) if now.y < LARGE else UiKit.money(sum).trim_suffix(".00"), UiKit.money(now.y).trim_suffix(".00")]
	return "%s of %s" % [UiKit.count(floori(now.x)), UiKit.count(roundi(now.y))]


## The share that is done, from 0 to 1.
static func share(id: String, state: GameState) -> float:
	var now: Vector2 = Goals.progress(id, state)
	return clampf(now.x / now.y, 0.0, 1.0)


## The first goal that is not done or an empty text.
static func next(state: GameState) -> String:
	for id: String in Goals.of(state):
		if not state.goals_done.has(id):
			return id
	return ""
