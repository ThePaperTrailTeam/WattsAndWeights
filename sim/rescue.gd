class_name Rescue
extends GameArea
## A company with less than no cash has 30 days. Each hour below zero takes one of them away, and each hour above it
## gives one back. The player can sell parts, take a loan, or sign the offer of a hard investor. With no hour
## left, a company that is only a garage gets help from the mother of the player, one time. Each other one closes.
## Events: `rescue_start` with `until`; `rescue_done`; `rescue_mom` with `cash`; `company_closed` with `cash`.

const DAY: int = 24
const HOURS: int = 30 * DAY
## The first hours are no reason for a letter. A bill can take the cash below zero for a night.
const QUIET: int = DAY
## What the mother leaves on the table after she paid the debt.
const MOM_CASH: float = 200.0

var left: int = HOURS
## True from the first letter until the cash is back.
var is_on: bool = false
var had_mom: bool = false
## The hour in which the company closed, or 0.
var closed: int = 0


func key() -> String:
	return "rescue"


func step(state: GameState) -> void:
	if closed > 0:
		return
	if state.cash >= 0.0:
		left = mini(left + 1, HOURS)
		if is_on:
			is_on = false
			state._events.append({"type": "rescue_done"})
		return
	left -= 1
	if left <= 0:
		_end(state)
	elif not is_on and left <= HOURS - QUIET:
		is_on = true
		state._events.append({"type": "rescue_start", "until": until_text(state)})
		state.investors().offer_rescue(state, state.hour + left)


## The date on which the company closes if the cash stays below zero.
func until_text(state: GameState) -> String:
	return GameState.date_of(state.hour + left)


func _end(state: GameState) -> void:
	var debt: float = -state.cash
	is_on = false
	if state.has_office() or had_mom:
		left = 0
		closed = state.hour
		state._events.append({"type": "company_closed", "cash": roundi(debt)})
		return
	had_mom = true
	left = HOURS
	state._pay("events", debt + MOM_CASH)
	state._events.append({"type": "rescue_mom", "cash": roundi(debt)})


func mail(state: GameState, event: Dictionary) -> void:
	match event["type"]:
		"rescue_start":
			state.mailbox.add("rescue_start" if state.has_office() else "rescue_garage", {"until": event["until"]}, state.hour)
		"rescue_mom":
			state.mailbox.add("rescue_mom", {"cash": event["cash"]}, state.hour)


func to_dict() -> Dictionary:
	return {"left": left, "is_on": is_on, "had_mom": had_mom, "closed": closed}


func read(data: Dictionary, state: GameState) -> void:
	if data.is_empty():
		return
	var reader: SaveReader = SaveReader.new()
	var hours: int = reader.integer(data, "left", 0, HOURS)
	var is_told: bool = reader.flag(data, "is_on")
	var mom: bool = reader.flag(data, "had_mom")
	var end: int = reader.integer(data, "closed", 0, state.hour)
	if reader.ok:
		left = hours
		is_on = is_told
		had_mom = mom
		closed = end
