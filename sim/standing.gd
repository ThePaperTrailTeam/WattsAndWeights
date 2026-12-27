class_name Standing
extends GameArea
## What people think of the company: `fame` is how many know it, and `trust` is how many believe it. Both go
## from 0 to 100. The other areas change them with `add_fame` and `add_trust`, and read them for their own rules.
## Without news, the trust goes back slowly to the value of a new company, and the fame to the value for its users.

const LEAST: float = 0.0
const MOST: float = 100.0
const START_FAME: float = 10.0
const START_TRUST: float = 60.0
## The part of the way back that they go in one day.
const FADE: float = 0.01
## Users talk. Up to this many change nothing, and ten times as many give this much fame.
const TALK_USERS: float = 500.0
const TALK_FAME: float = 30.0
## The fame that the users alone can give.
const MOST_TALK: float = 60.0
## The newest reasons, for the player to read.
const MAX_REASONS: int = 20


class Reason:
	## The hour of the game.
	var hour: int
	## `fame` or `trust`.
	var of: String
	var amount: float
	var text: String


var fame: float = START_FAME
var trust: float = START_TRUST
## The newest one is the last.
var reasons: Array[Reason] = []


## `text` is a short sentence for the player, such as "The model is free for all."
func add_fame(state: GameState, amount: float, text: String) -> void:
	var before: float = fame
	fame = clampf(fame + amount, LEAST, MOST)
	_note(state, "fame", fame - before, text)


func add_trust(state: GameState, amount: float, text: String) -> void:
	var before: float = trust
	trust = clampf(trust + amount, LEAST, MOST)
	_note(state, "trust", trust - before, text)


## A small change of each day, with no reason in the list.
func add_quietly(of: String, amount: float) -> void:
	if of == "fame":
		fame = clampf(fame + amount, LEAST, MOST)
	else:
		trust = clampf(trust + amount, LEAST, MOST)


## The fame that a company with this many users has without news.
static func resting_fame(users: float) -> float:
	return minf(START_FAME + TALK_FAME * maxf(log(maxf(users, 1.0) / TALK_USERS) / log(10.0), 0.0), MOST_TALK)


func key() -> String:
	return "standing"


func step(state: GameState) -> void:
	if state.hour % 24 == 0:
		fame += (resting_fame(state.served_users()) - fame) * FADE
		trust += (START_TRUST - trust) * FADE


func to_dict() -> Dictionary:
	var list: Array = []
	for one: Reason in reasons:
		list.append({"hour": one.hour, "of": one.of, "amount": one.amount, "text": one.text})
	return {"fame": fame, "trust": trust, "reasons": list}


func read(data: Dictionary, state: GameState) -> void:
	fame = _value(data.get("fame"), START_FAME)
	trust = _value(data.get("trust"), START_TRUST)
	reasons.clear()
	var list: Variant = data.get("reasons")
	if not list is Array:
		return
	for entry: Variant in list:
		var one: Reason = _reason(entry, state.hour)
		if one != null and reasons.size() < MAX_REASONS:
			reasons.append(one)


func _note(state: GameState, of: String, amount: float, text: String) -> void:
	if amount == 0.0:
		return
	var one: Reason = Reason.new()
	one.hour = state.hour
	one.of = of
	one.amount = amount
	one.text = text
	reasons.append(one)
	if reasons.size() > MAX_REASONS:
		reasons.pop_front()


static func _value(value: Variant, normal: float) -> float:
	if not (value is float or value is int) or not is_finite(value):
		return normal
	return clampf(value, LEAST, MOST)


static func _reason(entry: Variant, now: int) -> Reason:
	if not entry is Dictionary:
		return null
	var at: Variant = entry.get("hour")
	var of: Variant = entry.get("of")
	var amount: Variant = entry.get("amount")
	var text: Variant = entry.get("text")
	if not (at is int and at >= 0 and at <= now and of in ["fame", "trust"] and text is String):
		return null
	if not (amount is float or amount is int) or not is_finite(amount):
		return null
	var one: Reason = Reason.new()
	one.hour = at
	one.of = of
	one.amount = clampf(amount, -MOST, MOST)
	one.text = text
	return one
