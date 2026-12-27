class_name EventBook
extends RefCounted
## The events of the world from `data/events.json`: when one can happen, what makes it probable, and the answers of
## the player. The last answer is always free, because the company takes it when the player says nothing.

const FILE: String = "res://data/events.json"
const KINDS: Array[String] = ["hardware", "market", "world", "company", "funny"]
## A cause makes its event more probable. `WorldEvents.is_true` tests each one.
const CAUSES: Array[String] = ["dust", "hot", "used", "famous", "low_trust", "bad_data"]
const MOST_ANSWERS: int = 3
const EVENT_KEYS: Array[String] = ["id", "kind", "name", "text", "needs", "cause", "weight", "attack", "answers"]
const NEED_KEYS: Array[String] = [
	"users", "machines", "staff", "quality", "place", "not_place", "from", "to", "months",
]
const ANSWER_KEYS: Array[String] = [
	"text", "note", "cost", "cost_days", "gain_days", "trust", "fame", "users", "line_hours", "effects", "days",
]


class Answer:
	var text: String
	## What happens, for the player.
	var note: String
	## The price is the larger one of these dollars and of the profit of `cost_days`.
	var cost: float = 0.0
	var cost_days: float = 0.0
	## The profit of this many days comes in, or goes away for a number below 0.
	var gain_days: float = 0.0
	var trust: float = 0.0
	var fame: float = 0.0
	## The part of the subscribers that comes or goes.
	var users: float = 0.0
	var line_hours: int = 0
	## The keys of `GameState.EFFECTS` with their factors, for this many days.
	var effects: Dictionary[String, float] = {}
	var days: int = 0

	func is_free() -> bool:
		return cost == 0.0 and cost_days == 0.0


class Event:
	var id: String
	var kind: String
	var name: String
	var text: String
	## See `WorldEvents.can_happen`.
	var needs: Dictionary = {}
	## One of `CAUSES`, or empty, and its text.
	var cause: String = ""
	var cause_text: String = ""
	var weight: float = 1.0
	## An attack of people on the company.
	var is_attack: bool = false
	var answers: Array[Answer] = []

	## True if the text has the name of this thing, for example `{model}`.
	func names(thing: String) -> bool:
		if (name + text).contains(thing):
			return true
		return answers.any(func(one: Answer) -> bool: return (one.text + one.note).contains(thing))


## Why an entry of the file is not in the list.
var errors: PackedStringArray = PackedStringArray()
var events: Array[Event] = []

static var _standard: EventBook = null


static func standard() -> EventBook:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> EventBook:
	var book: EventBook = EventBook.new()
	var data: Variant = JSON.parse_string(json)
	if not data is Array:
		book.errors.append("the file is not a list of events")
		return book
	for entry: Variant in data:
		var one: Event = _event(entry) if entry is Dictionary else null
		if one == null or book.find(one.id) != null:
			book.errors.append("event %s has a bad value" % [entry.get("id", "?") if entry is Dictionary else "?"])
		else:
			book.events.append(one)
	return book


## Null if no event has this id.
func find(id: String) -> Event:
	for one: Event in events:
		if one.id == id:
			return one
	return null


## Null if a value is absent, wrong, or not known.
static func _event(d: Dictionary) -> Event:
	var read: SaveReader = SaveReader.new()
	var one: Event = Event.new()
	one.id = read.text(d, "id")
	one.kind = read.text(d, "kind")
	one.name = read.text(d, "name")
	one.text = read.text(d, "text")
	if d.has("needs"):
		one.needs = read.dictionary(d, "needs")
	if d.has("cause"):
		var cause: Dictionary = read.dictionary(d, "cause")
		one.cause = read.text(cause, "when")
		one.cause_text = read.text(cause, "text")
		read.ok = read.ok and CAUSES.has(one.cause) and not one.cause_text.is_empty()
	if d.has("weight"):
		one.weight = read.number(d, "weight", 0.1, 10.0)
	if d.has("attack"):
		one.is_attack = read.flag(d, "attack")
	for entry: Dictionary in read.dictionaries(d, "answers"):
		one.answers.append(_answer(entry, read))
	var is_good: bool = read.ok and _knows(d, EVENT_KEYS) and _are_needs(one.needs) and KINDS.has(one.kind) \
			and not one.id.is_empty() and not one.name.is_empty() and not one.text.is_empty() \
			and one.answers.size() >= 1 and one.answers.size() <= MOST_ANSWERS and one.answers[-1].is_free()
	return one if is_good else null


static func _answer(d: Dictionary, read: SaveReader) -> Answer:
	var one: Answer = Answer.new()
	one.text = read.text(d, "text")
	one.note = read.text(d, "note")
	one.cost = _number(d, "cost", 0.0, 1e6, read)
	one.cost_days = _number(d, "cost_days", 0.0, 10.0, read)
	one.gain_days = _number(d, "gain_days", -10.0, 10.0, read)
	one.trust = _number(d, "trust", -30.0, 30.0, read)
	one.fame = _number(d, "fame", -30.0, 30.0, read)
	one.users = _number(d, "users", -0.5, 0.5, read)
	one.line_hours = int(_number(d, "line_hours", 0.0, 22.0, read))
	one.days = int(_number(d, "days", 0.0, 120.0, read))
	if d.has("effects"):
		var effects: Dictionary = read.dictionary(d, "effects")
		for key: String in effects:
			read.ok = read.ok and GameState.EFFECTS.has(key)
			one.effects[key] = read.number(effects, key, 0.1, 5.0)
	read.ok = read.ok and _knows(d, ANSWER_KEYS) and one.effects.is_empty() == (one.days == 0) \
			and not one.text.is_empty() and not one.note.is_empty()
	return one


static func _number(d: Dictionary, key: String, low: float, high: float, read: SaveReader) -> float:
	return read.number(d, key, low, high) if d.has(key) else 0.0


static func _knows(d: Dictionary, keys: Array[String]) -> bool:
	return d.keys().all(func(key: Variant) -> bool: return keys.has(key))


static func _are_needs(needs: Dictionary) -> bool:
	if not _knows(needs, NEED_KEYS):
		return false
	var read: SaveReader = SaveReader.new()
	for key: String in needs:
		match key:
			"users", "machines", "staff", "quality":
				read.number(needs, key, 0.0, 1e6)
			"place", "not_place":
				read.ok = read.ok and [Site.OFFICE, Site.HALL].has(read.text(needs, key))
			"from", "to":
				read.ok = read.ok and read.text(needs, key).length() == 10
			"months":
				read.integers(needs, key, 1, 12)
	return read.ok
