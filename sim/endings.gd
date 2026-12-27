class_name Endings
extends GameArea
## The ends of the story. With the hall, the player can choose one of `LIST` when its checks are done. The last run
## takes `RUN_DAYS` days, and it ends `safe` or `unsafe`. The board and a debt end a game with no choice.
## `HouseRules` gives the ends of a challenge. After an end of `GOES_ON`, the player can continue the same company. The screen stops the time while `ended` has
## a text. Events: `ending` with `ending`; `last_run` with `cost` and `until`.

const DAY: int = 24
const HOUR: int = 9
## The ends that the player chooses, in the order of the screen. `run` starts the last run.
const LIST: Array[String] = ["leader", "public", "open", "sale", "run", "home"]
## All ends that a game can have.
const ALL: Array[String] = ["leader", "public", "open", "sale", "safe", "unsafe", "home", "voted_out", "closed", "challenge_won", "challenge_lost"]
const GOES_ON: Array[String] = ["leader", "public", "open", "safe", "challenge_won", "challenge_lost"]
const TOP_DAYS: int = 30
const LEADER_FAME: float = 70.0
const LEADER_PROFIT: float = 10000.0
const PUBLIC_PROFIT: float = 8000.0
const PUBLIC_FAME: float = 50.0
const PUBLIC_TRUST: float = 55.0
const OPEN_MODELS: int = 3
const OPEN_TRUST: float = 75.0
const OPEN_PROFIT: float = 3000.0
const SALE_PROFIT: float = 4000.0
## Omnivast pays this many times the worth of the company.
const SALE_FACTOR: float = 1.5
const HOME_CASH: float = 50000.0
const RUN_QUALITY: float = 65.0
const RUN_RESEARCH: Array[String] = ["thinking", "scaling"]
const RUN_LEAST: float = 150000.0
const RUN_PROFIT_DAYS: float = 20.0
const RUN_DAYS: int = 90
## The last run needs a part of all PCs, so fewer users have a place.
const RUN_USERS: float = 0.7
## The two things that keep the last run safe.
const SAFE_RESEARCH: String = "red_team"
const SAFE_TRUST: float = 70.0


## One thing that an end needs: how much is done, and how much is needed.
class Check:
	var key: String
	var now: float
	var need: float

	static func make(new_key: String, new_now: float, new_need: float) -> Check:
		var one: Check = Check.new()
		one.key = new_key
		one.now = new_now
		one.need = new_need
		return one

	func is_done() -> bool:
		return now >= need


## The end that shows now, or an empty text. `ended_hour` is its hour.
var ended: String = ""
var ended_hour: int = 0
## The ends after which the player continued.
var seen: Array[String] = []
## The days in one line with the best model of all companies.
var top_days: int = 0
## The hour in which the last run ends, or 0.
var run_until: int = 0


func key() -> String:
	return "endings"


func effect(name: String) -> float:
	return RUN_USERS if name == "serve_users" and run_until > 0 else 1.0


func is_final() -> bool:
	return not ended.is_empty() and not GOES_ON.has(ended)


func step(state: GameState) -> void:
	if not ended.is_empty():
		return
	if state.investors().voted_out > 0:
		_end(state, "voted_out")
	elif state.rescue().closed > 0:
		_end(state, "closed")
	elif run_until > 0 and state.hour >= run_until:
		run_until = 0
		_end(state, "safe" if is_safe(state) else "unsafe")
	elif state.hour % DAY == HOUR:
		var mine: float = state._live_quality()
		var is_best: bool = mine > 0.0 and state.rivals().list.all(func(rival: Rival) -> bool:
			return rival.is_closed or rival.quality < mine)
		top_days = top_days + 1 if is_best else 0


static func run_cost(state: GameState) -> float:
	return maxf(RUN_LEAST, snappedf(maxf(state.daily_profit(), 0.0) * RUN_PROFIT_DAYS, 1000.0))


## What Omnivast pays, and the part of it that belongs to the player.
static func sale_price(state: GameState) -> float:
	return snappedf(Investors.worth(state) * SALE_FACTOR, 1000.0)


static func is_safe(state: GameState) -> bool:
	return safety(state).all(func(check: Check) -> bool: return check.is_done())


static func safety(state: GameState) -> Array[Check]:
	return [_research(state, SAFE_RESEARCH), Check.make("trust", state.standing().trust, SAFE_TRUST)]


func checks(state: GameState, id: String) -> Array[Check]:
	var profit: float = state.daily_profit()
	var fame: float = state.standing().fame
	var trust: float = state.standing().trust
	match id:
		"leader":
			return [Check.make("top_days", top_days, TOP_DAYS), Check.make("fame", fame, LEADER_FAME), Check.make("profit", profit, LEADER_PROFIT)]
		"public":
			return [Check.make("profit", profit, PUBLIC_PROFIT), Check.make("fame", fame, PUBLIC_FAME),
				Check.make("trust", trust, PUBLIC_TRUST), Check.make("part", state.investors().own_part(), Investors.CONTROL)]
		"open":
			return [Check.make("opened", state.rivals().opened.size(), OPEN_MODELS), Check.make("trust", trust, OPEN_TRUST),
				Check.make("profit", profit, OPEN_PROFIT)]
		"sale":
			return [Check.make("profit", profit, SALE_PROFIT)]
		"run":
			var list: Array[Check] = [Check.make("quality", state._live_quality(), RUN_QUALITY)]
			for topic: String in RUN_RESEARCH:
				list.append(_research(state, topic))
			list.append(Check.make("cash", state.cash, run_cost(state)))
			return list
		"home":
			return [Check.make("cash", state.cash, HOME_CASH), Check.make("no_debt", 1.0 if state.bank.debt <= 0.0 else 0.0, 1.0)]
	return []


static func _research(state: GameState, topic: String) -> Check:
	return Check.make(topic, 1.0 if state.lab().done.has(topic) else 0.0, 1.0)


func problem(state: GameState, id: String) -> String:
	if not LIST.has(id):
		return "There is no such end."
	if not ended.is_empty():
		return "The story has its end."
	if not state.has_hall():
		return "This needs the hall."
	if seen.has(id) or (id == "run" and seen.has("safe")):
		return "You did this."
	if run_until > 0:
		return "The last run is in work until %s." % GameState.date_of(run_until)
	for check: Check in checks(state, id):
		if not check.is_done():
			return "Not all of it is done."
	return ""


func choose(state: GameState, id: String) -> String:
	var reason: String = problem(state, id)
	if not reason.is_empty():
		return reason
	if id == "run":
		var cost: float = run_cost(state)
		state._pay("last_run", -cost)
		run_until = state.hour + RUN_DAYS * DAY
		state._events.append({"type": "last_run", "cost": roundi(cost), "until": GameState.date_of(run_until)})
	else:
		_end(state, id)
	return state._done()


## The player continues the same company after a good end.
func go_on(state: GameState) -> String:
	if ended.is_empty() or is_final():
		return "This is the last page."
	seen.append(ended)
	ended = ""
	return state._done()


func _end(state: GameState, id: String) -> void:
	ended = id
	ended_hour = state.hour
	state._events.append({"type": "ending", "ending": id})


func to_dict() -> Dictionary:
	return {"ended": ended, "ended_hour": ended_hour, "seen": seen.duplicate(), "top_days": top_days, "run_until": run_until}


func read(data: Dictionary, state: GameState) -> void:
	if data.is_empty():
		return
	var reader: SaveReader = SaveReader.new()
	var end: String = reader.text(data, "ended")
	var end_hour: int = reader.integer(data, "ended_hour", 0, state.hour)
	var days: int = reader.integer(data, "top_days", 0, state.hour)
	var until: int = reader.integer(data, "run_until", 0, state.hour + RUN_DAYS * DAY)
	var ids: Variant = data.get("seen")
	if not reader.ok or not (end.is_empty() or ALL.has(end)):
		return
	ended = end
	ended_hour = end_hour
	top_days = days
	run_until = until
	seen.clear()
	if ids is Array:
		for id: Variant in ids:
			if id is String and GOES_ON.has(id) and not seen.has(id):
				seen.append(id)
