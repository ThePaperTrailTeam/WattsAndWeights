class_name WorldEvents
extends GameArea
## The events of the world. From time to time one event comes. Its cause in the company makes it more probable. Some
## events only happen, and the others wait for an answer of the player. Each answer can change values for some days.
## Its events are `world_event` (`id`, `name`, `text`, `asks`, and `cause`) and `world_answer` (`id`, `name`, and
## `note`).

const DAY: int = 24
## An event comes in the morning.
const HOUR: int = 9
const FIRST_DAY: int = 12
## The least number of days between two events, by the largest place of the company, and the chance of each day after.
const GAPS: Dictionary[String, int] = {Site.GARAGE: 10, Site.OFFICE: 7, Site.HALL: 5}
const CHANCE: float = 0.2
## The same event does not come again in this time.
const AGAIN_DAYS: int = 120
## A cause multiplies the weight of its event by this number.
const CAUSE_WEIGHT: float = 3.0
## The player has this time for an answer.
const ANSWER_HOURS: int = 72
const MOST_HISTORY: int = 40
const HOT_C: float = 32.0
const FAMOUS: float = 45.0
const LOW_TRUST: float = 50.0
const BAD_DATA: float = 0.3
## A loss takes this part of the cash or less.
const MOST_LOSS: float = 0.5


## An event that came.
class Happened:
	var id: String
	var hour: int
	## The hour in which the last answer counts, or 0 when there is an answer.
	var until: int = 0
	## The number of the answer, or -1.
	var answer: int = -1
	var by_cause: bool = false
	## The names in its texts: `machine`, `model`, `rival`.
	var names: Dictionary[String, String] = {}
	## The hour in which the effects of the answer end.
	var ends: int = 0
	## What the answer cost, as a number below 0.
	var money: float = 0.0


## All events that the game remembers, with the last one at the end.
var history: Array[Happened] = []
var book: EventBook = EventBook.standard()
var _factors: Dictionary[String, float] = {}


func key() -> String:
	return "events"


func effect(name: String) -> float:
	return _factors.get(name, 1.0)


func step(state: GameState) -> void:
	for one: Happened in history:
		if one.ends > 0 and state.hour >= one.ends:
			one.ends = 0
			_change(state)
		if one.until > 0 and state.hour >= one.until:
			_answer(state, one, book.find(one.id).answers.size() - 1)
	if state.hour % DAY == HOUR:
		_new_day(state)


## The events that wait for an answer.
func open() -> Array[Happened]:
	return history.filter(func(one: Happened) -> bool: return one.until > 0)


## The events whose effects count now.
func active() -> Array[Happened]:
	return history.filter(func(one: Happened) -> bool: return one.ends > 0)


func text_of(one: Happened, text: String) -> String:
	return text.format(one.names)


## The dollars of an answer now, or 0.
func cost_of(state: GameState, answer: EventBook.Answer) -> float:
	return 0.0 if answer.is_free() else Rivals._price(state, answer.cost_days, answer.cost)


func answer_problem(state: GameState, id: String, number: int) -> String:
	var one: Happened = _open(id)
	if one == null:
		return "This is over."
	var answers: Array[EventBook.Answer] = book.find(id).answers
	if number < 0 or number >= answers.size():
		return "There is no such answer."
	var cost: float = cost_of(state, answers[number])
	return state._price_text("This answer", cost) if cost > state.cash else ""


func answer(state: GameState, id: String, number: int) -> String:
	var problem: String = answer_problem(state, id, number)
	if not problem.is_empty():
		return problem
	_answer(state, _open(id), number)
	return state._done()


func _open(id: String) -> Happened:
	for one: Happened in open():
		if one.id == id:
			return one
	return null


func _answer(state: GameState, one: Happened, number: int) -> void:
	var event: EventBook.Event = book.find(one.id)
	var chosen: EventBook.Answer = event.answers[number]
	one.until = 0
	one.answer = number
	one.money = -cost_of(state, chosen)
	if chosen.gain_days > 0.0:
		one.money += Rivals._price(state, chosen.gain_days, 20.0)
	elif chosen.gain_days < 0.0:
		one.money -= minf(Rivals._price(state, -chosen.gain_days, 40.0), maxf(state.cash, 0.0) * MOST_LOSS)
	if one.money != 0.0:
		state._pay("events", one.money)
	var name: String = text_of(one, event.name)
	if chosen.trust != 0.0:
		state.standing().add_trust(state, chosen.trust, name + ".")
	if chosen.fame != 0.0:
		state.standing().add_fame(state, chosen.fame, name + ".")
	state.users *= 1.0 + chosen.users
	if chosen.line_hours > 0:
		state.internet.cut(state.hour, chosen.line_hours, state._events)
	if chosen.days > 0:
		one.ends = state.hour + chosen.days * DAY
		_change(state)
	if event.answers.size() > 1:
		state._events.append({"type": "world_answer", "id": one.id, "name": name, "note": text_of(one, chosen.note)})


## Reads the effects again. A run keeps its progress, but its speed is different now.
func _change(state: GameState) -> void:
	_count()
	for run: TrainingRun in state.runs:
		TrainingRules._read_run(state, run)


func _count() -> void:
	_factors.clear()
	for one: Happened in active():
		var effects: Dictionary[String, float] = book.find(one.id).answers[one.answer].effects
		for name: String in effects:
			_factors[name] = _factors.get(name, 1.0) * effects[name]


# ---------------------------------------------------------------- the choice of an event

static func gap(state: GameState) -> int:
	return GAPS[Site.HALL if state.has_hall() else Site.OFFICE if state.has_office() else Site.GARAGE]


func _new_day(state: GameState) -> void:
	var day: int = state.hour / DAY
	if day < FIRST_DAY or not open().is_empty():
		return
	if not history.is_empty() and state.hour - history[-1].hour < gap(state) * DAY:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("events %d %d" % [state.rng.seed, day])
	if rng.randf() >= CHANCE:
		return
	var total: float = 0.0
	var found: Dictionary[EventBook.Event, float] = {}
	for event: EventBook.Event in book.events:
		if can_happen(state, event):
			found[event] = weight_of(state, event)
			total += found[event]
	var left: float = rng.randf() * total
	for event: EventBook.Event in found:
		left -= found[event]
		if left <= 0.0:
			begin_event(state, event, rng)
			return


func can_happen(state: GameState, event: EventBook.Event) -> bool:
	for one: Happened in history:
		if one.id == event.id and state.hour - one.hour < AGAIN_DAYS * DAY:
			return false
	var needs: Dictionary = event.needs
	var date: String = state.iso_date()
	if event.names("{model}") and state.live_model() == null:
		return false
	if event.names("{machine}") and state.machines.is_empty():
		return false
	if event.names("{rival}") and _rivals(state).is_empty():
		return false
	if event.answers.any(func(one: EventBook.Answer) -> bool: return one.line_hours > 0) and state.internet.is_out():
		return false
	return state.paying_users() >= needs.get("users", 0.0) and state.machines.size() >= needs.get("machines", 0) \
			and state.staff.size() >= needs.get("staff", 0) and _quality(state) >= needs.get("quality", 0.0) \
			and (not needs.has("place") or state.find_site(needs["place"]) != null) \
			and (not needs.has("not_place") or state.find_site(needs["not_place"]) == null) \
			and date >= needs.get("from", "") and date <= needs.get("to", "9999") \
			and (not needs.has("months") or needs["months"].has(float(date.substr(5, 2).to_int())))


static func weight_of(state: GameState, event: EventBook.Event) -> float:
	return event.weight * (CAUSE_WEIGHT if is_true(state, event.cause) else 1.0) \
			* (state.effect("attack_risk") if event.is_attack else 1.0)


## True if this cause is in the company now.
static func is_true(state: GameState, cause: String) -> bool:
	match cause:
		"dust":
			return state.dust() != null and state.sites.any(
					func(site: Site) -> bool: return state.dust().of(site.id) >= Dust.TO_CLEAN)
		"hot":
			return state.sites.any(func(site: Site) -> bool: return state.temperature(site.id) >= HOT_C)
		"used":
			return state.machines.any(func(machine: Machine) -> bool: return not machine.used_parts.is_empty())
		"famous":
			return state.standing().fame >= FAMOUS
		"low_trust":
			return state.standing().trust < LOW_TRUST
		"bad_data":
			return state.live_model() != null and state.live_model().recipe.risk() >= BAD_DATA
	return false


## Starts this event now. An event with one answer does not wait for the player.
func begin_event(state: GameState, event: EventBook.Event, rng: RandomNumberGenerator) -> void:
	var one: Happened = Happened.new()
	one.id = event.id
	one.hour = state.hour
	one.by_cause = is_true(state, event.cause)
	if event.names("{machine}"):
		one.names["machine"] = state.machines[rng.randi_range(0, state.machines.size() - 1)].name
	if event.names("{model}"):
		one.names["model"] = state.live_model().name
	if event.names("{rival}"):
		var names: Array[String] = _rivals(state)
		one.names["rival"] = names[rng.randi_range(0, names.size() - 1)]
	history.append(one)
	_forget()
	var asks: bool = event.answers.size() > 1
	if asks:
		one.until = state.hour + ANSWER_HOURS
	state._events.append({
		"type": "world_event", "id": one.id, "name": text_of(one, event.name), "text": text_of(one, event.text),
		"asks": asks, "cause": event.cause_text if one.by_cause else "",
	})
	if not asks:
		_answer(state, one, 0)


## An old event without an effect goes away first.
func _forget() -> void:
	var number: int = 0
	while history.size() > MOST_HISTORY and number < history.size():
		if history[number].until == 0 and history[number].ends == 0:
			history.remove_at(number)
		else:
			number += 1


static func _quality(state: GameState) -> float:
	return 0.0 if state.live_model() == null else state.live_model().quality


## The names of the companies that sell a model.
static func _rivals(state: GameState) -> Array[String]:
	var names: Array[String] = []
	if state.rivals() != null:
		for rival: Rival in state.rivals().list:
			if not rival.is_closed and rival.version > 0:
				names.append(rival.company.name)
	return names


# ---------------------------------------------------------------- the save

func to_dict() -> Dictionary:
	var list: Array = []
	for one: Happened in history:
		list.append({
			"id": one.id, "hour": one.hour, "until": one.until, "answer": one.answer, "by_cause": one.by_cause,
			"names": one.names.duplicate(), "ends": one.ends, "money": one.money,
		})
	return {"history": list}


## An event that is not in the book any more is not in the save.
func read(data: Dictionary, state: GameState) -> void:
	history.clear()
	for entry: Dictionary in SaveReader.new().dictionaries(data, "history"):
		var one: Happened = _read_one(entry, state.hour)
		if one != null and history.size() < MOST_HISTORY:
			history.append(one)
	_count()


func _read_one(d: Dictionary, now: int) -> Happened:
	var reader: SaveReader = SaveReader.new()
	var one: Happened = Happened.new()
	one.id = reader.text(d, "id")
	var event: EventBook.Event = book.find(one.id)
	if event == null:
		return null
	one.hour = reader.integer(d, "hour", 0, now)
	one.until = reader.integer(d, "until", 0, now + ANSWER_HOURS)
	one.answer = reader.integer(d, "answer", -1, event.answers.size() - 1)
	one.by_cause = reader.flag(d, "by_cause")
	one.ends = reader.integer(d, "ends", 0, now + 120 * DAY)
	one.money = reader.number(d, "money", -GameState.MAX_MONEY, GameState.MAX_MONEY)
	var names: Dictionary = reader.dictionary(d, "names")
	for name: Variant in names:
		if name is String and names[name] is String:
			one.names[name] = names[name]
	# An event waits for its answer, or it has one.
	return one if reader.ok and (one.until > 0) == (one.answer < 0) and (one.ends == 0 or one.answer >= 0) else null
