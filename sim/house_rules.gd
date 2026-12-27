class_name HouseRules
extends GameArea
## The rules that the player selected for this game (`GameSetup`): how hard the world is, a free game, or a challenge.
## A challenge has its own start, one rule, and one goal until a date. A free game and a challenge have no story.
## The end of a challenge is `challenge_won` or `challenge_lost` of `Endings`.

const DAY: int = 24
const EFFECTS: Dictionary[String, Dictionary] = {
	"easy": {"user_growth": 1.1, "power_price": 0.85, "fault_rate": 0.6, "case_risk": 0.5, "attack_risk": 0.5},
	"normal": {},
	"hard": {"user_growth": 0.92, "power_price": 1.15, "fault_rate": 1.4, "case_risk": 1.4, "attack_risk": 1.5},
}
## Each challenge: the day of its start, its cash, its goal in dollars of profit each day, and its days.
const CHALLENGES: Dictionary[String, Dictionary] = {
	"one_circuit": {"start": 0, "cash": GameState.START_CASH, "profit": 300.0, "days": 365},
	"small_budget": {"start": 0, "cash": 600.0, "profit": 300.0, "days": 300},
	"sun": {"start": 60, "cash": GameState.START_CASH, "profit": 400.0, "days": 365},
	"shortage": {"start": 396, "cash": 1000.0, "profit": 300.0, "days": 365},
	"serious_cards": {"start": 700, "cash": 3000.0, "profit": 300.0, "days": 365},
}
## The makers sell these cards to players. The words are in the names of all of them.
const PLAY_CARDS: Array[String] = ["GeForce", "Radeon RX", "Arc "]
const CIRCUIT: String = "garage_circuit"
## The list of the used parts needs these last days to have the parts of its date.
const USED_DAYS: int = 30
## The price of the power with panels on the roof, for each month: the sun pays in summer, and the winter is long.
const SUN: Array[float] = [2.4, 1.9, 1.2, 0.7, 0.4, 0.25, 0.25, 0.35, 0.7, 1.3, 2.0, 2.5]

var kind: String = GameSetup.CAMPAIGN
var difficulty: String = "normal"
var challenge: String = ""
var has_faults: bool = true
## The hour in which the challenge ends.
var until: int = 0
## Empty, `won`, or `lost`.
var result: String = ""
var _month: int = 0


func key() -> String:
	return "rules"


func has_story() -> bool:
	return kind == GameSetup.CAMPAIGN


func effect(name: String) -> float:
	if name == "fault_rate" and not has_faults:
		return 0.0
	var factor: float = EFFECTS[difficulty].get(name, 1.0)
	return factor * SUN[_month] if name == "power_price" and challenge == "sun" else factor


## Uses the selection on a state that `GameState.create` made a moment ago.
func start(state: GameState, setup: GameSetup) -> void:
	kind = setup.kind
	difficulty = setup.difficulty
	if kind == GameSetup.CAMPAIGN:
		return
	var days: int = GameSetup.days_to(setup.year)
	var cash: float = setup.cash
	if kind == GameSetup.CHALLENGE:
		challenge = setup.challenge
		difficulty = "normal"
		days = CHALLENGES[challenge]["start"]
		cash = CHALLENGES[challenge]["cash"]
		until = (days + int(CHALLENGES[challenge]["days"])) * DAY
	else:
		has_faults = setup.has_faults
	_let_the_world_run(state, days)
	if kind == GameSetup.SANDBOX and setup.place != Site.GARAGE:
		state.is_office_offered = true
		SiteRules.open_office(state)
		if setup.place == Site.HALL:
			state.is_hall_offered = true
			SiteRules.open_hall(state)
	state.cash = cash
	state.ledger = Ledger.new()
	state.mailbox = Mailbox.create(state.rng.seed)
	_read_month(state)
	state._events.clear()
	PriceCurve.update(state)


## The rivals and the world go on until the first day. The company is not there yet, so nothing of it changes.
func _let_the_world_run(state: GameState, days: int) -> void:
	state.cash = 0.0
	for hour: int in days * DAY:
		state.hour = hour
		if hour >= (days - USED_DAYS) * DAY:
			state.used().step(state)
		state.rivals().step(state)
		state.events().step(state)
		state._events.clear()
	state.hour = days * DAY
	state.internet.since = state.hour
	state._story = GameState.STORY_DAYS.size()


func step(state: GameState) -> void:
	if state.hour % DAY != 0:
		return
	_read_month(state)
	if kind != GameSetup.CHALLENGE or not result.is_empty():
		return
	if state.daily_profit() >= goal():
		result = "won"
	elif state.hour >= until:
		result = "lost"
	if not result.is_empty():
		state.endings()._end(state, "challenge_" + result)


## The first hour of the company. A challenge can begin later than January 2020.
func first_hour() -> int:
	return 0 if challenge.is_empty() else int(CHALLENGES[challenge]["start"]) * 24


## The number of a day of the company. The first one is 1.
func day_of(hour: int) -> int:
	return (hour - first_hour()) / 24 + 1


func goal() -> float:
	return CHALLENGES[challenge]["profit"] if not challenge.is_empty() else 0.0


func _read_month(state: GameState) -> void:
	_month = state.iso_date().split("-")[1].to_int() - 1


## Why this challenge does not permit a part, or an empty text.
func part_problem(part: Part) -> String:
	if challenge == "serious_cards" and part.type == "gpu" and PLAY_CARDS.any(func(word: String) -> bool: return part.real_name.contains(word)):
		return "This challenge permits no cards for players. %s has too much fun in it." % part.name
	return ""


func item_problem(id: String) -> String:
	return "This challenge permits one circuit." if challenge == "one_circuit" and id == CIRCUIT else ""


func move_problem() -> String:
	return "This challenge stays in the garage." if challenge == "one_circuit" else ""


func to_dict() -> Dictionary:
	return {"kind": kind, "difficulty": difficulty, "challenge": challenge, "has_faults": has_faults, "until": until, "result": result}


func read(data: Dictionary, state: GameState) -> void:
	_read_month(state)
	if data.is_empty():
		return
	var reader: SaveReader = SaveReader.new()
	var new_kind: String = reader.text(data, "kind")
	var level: String = reader.text(data, "difficulty")
	var id: String = reader.text(data, "challenge")
	var faults: bool = reader.flag(data, "has_faults")
	var end: int = reader.integer(data, "until", 0, GameState.MAX_COUNT)
	var how: String = reader.text(data, "result")
	if not reader.ok or not GameSetup.KINDS.has(new_kind) or not GameSetup.DIFFICULTIES.has(level) \
			or (new_kind == GameSetup.CHALLENGE) != CHALLENGES.has(id) or how not in ["", "won", "lost"]:
		return
	kind = new_kind
	difficulty = level
	challenge = id
	has_faults = faults
	until = end
	result = how
