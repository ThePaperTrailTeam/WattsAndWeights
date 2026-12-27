class_name TextDeck
extends RefCounted
## Event texts. A text is a fact, then one joke. A bad entry adds one line to `errors`.
## A joke is dry or absurd. About one in three is absurd.

const KINDS: Array[String] = ["dry", "absurd"]
const ABSURD_SHARE: float = 1.0 / 3.0

var errors: PackedStringArray = PackedStringArray()

## key -> {"fact": String, "dry": Array[String], "absurd": Array[String]}
var _entries: Dictionary = {}
## key -> kind -> the jokes that the player saw in this round
var _seen: Dictionary = {}
## key -> the last joke that was drawn
var _last: Dictionary = {}


static func from_text(json: String) -> TextDeck:
	var deck: TextDeck = TextDeck.new()
	deck._read(json)
	return deck


## The fact, a newline, and one joke. The text is empty for an unknown key.
## A field such as {name} gets its value from `values`.
func draw(key: String, values: Dictionary, rng: RandomNumberGenerator) -> String:
	if not _entries.has(key):
		return ""
	var entry: Dictionary = _entries[key]
	var text: String = PartNames.in_text(_fill(entry["fact"], values))
	var kind: String = _choose_kind(entry, rng)
	if kind.is_empty():
		return text
	var joke: String = _pick(key, kind, entry[kind], rng)
	return text + "\n" + PartNames.in_text(_fill(joke, values))


## The data that a save keeps: the jokes that the player saw.
func to_dict() -> Dictionary:
	return {"seen": _seen.duplicate(true), "last": _last.duplicate()}


## Data that is not valid is ignored. A joke that is not in the deck is ignored.
func restore(d: Dictionary) -> void:
	_seen = {}
	_last = {}
	var seen: Variant = d.get("seen")
	if seen is Dictionary:
		for key: Variant in seen:
			if key is String and _entries.has(key) and seen[key] is Dictionary:
				_restore_seen(key, seen[key])
	var last: Variant = d.get("last")
	if last is Dictionary:
		for key: Variant in last:
			if key is String and _entries.has(key) and last[key] is String and _has_joke(key, last[key]):
				_last[key] = last[key]


func _restore_seen(key: String, saved: Dictionary) -> void:
	for kind: String in KINDS:
		var list: Variant = saved.get(kind)
		if not list is Array:
			continue
		var kept: Array[String] = []
		for joke: Variant in list:
			if joke is String and joke in _entries[key][kind] and not joke in kept:
				kept.append(joke)
		if not kept.is_empty():
			_kind_seen(key, kind).assign(kept)


func _has_joke(key: String, joke: String) -> bool:
	return joke in _entries[key]["dry"] or joke in _entries[key]["absurd"]


## An empty text when the entry has no joke.
func _choose_kind(entry: Dictionary, rng: RandomNumberGenerator) -> String:
	var has_dry: bool = not entry["dry"].is_empty()
	var has_absurd: bool = not entry["absurd"].is_empty()
	if has_dry and has_absurd:
		return "absurd" if rng.randf() < ABSURD_SHARE else "dry"
	if has_dry:
		return "dry"
	if has_absurd:
		return "absurd"
	return ""


## Draws from the jokes that are not used. When none is left, the round starts again.
## The new round does not start with the last joke if there is another one.
func _pick(key: String, kind: String, jokes: Array, rng: RandomNumberGenerator) -> String:
	var used: Array = _kind_seen(key, kind)
	var left: Array = jokes.filter(func(joke: String) -> bool: return not joke in used)
	if left.is_empty():
		used.clear()
		left = jokes.duplicate()
		if left.size() > 1:
			left.erase(_last.get(key, ""))
	var joke: String = left[rng.randi_range(0, left.size() - 1)]
	used.append(joke)
	_last[key] = joke
	return joke


func _kind_seen(key: String, kind: String) -> Array:
	if not _seen.has(key):
		_seen[key] = {}
	if not _seen[key].has(kind):
		var list: Array[String] = []
		_seen[key][kind] = list
	return _seen[key][kind]


## A field with no value stays in the text, and adds one line to `errors`.
func _fill(text: String, values: Dictionary) -> String:
	var pattern: RegEx = RegEx.create_from_string("\\{(\\w+)\\}")
	var shown: Dictionary = Money.in_text(values)
	var result: String = ""
	var from: int = 0
	for found: RegExMatch in pattern.search_all(text):
		result += text.substr(from, found.get_start() - from)
		var name: String = found.get_string(1)
		if shown.has(name):
			result += str(shown[name])
		else:
			result += found.get_string()
			errors.append("a text needs the value %s" % name)
		from = found.get_end()
	return result + text.substr(from)


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	if not parser.data is Dictionary:
		errors.append("the file is not an object of texts")
		return
	for key: Variant in parser.data:
		var problem: String = _entry_problem(parser.data[key])
		if problem.is_empty():
			_add(str(key), parser.data[key])
		else:
			errors.append("text %s: %s" % [key, problem])


func _entry_problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return "the entry is not an object"
	if not entry.get("fact") is String or entry["fact"] == "":
		return "fact is absent or is not a text"
	for kind: String in KINDS:
		var list: Variant = entry.get(kind)
		if not list is Array or not list.all(
				func(joke: Variant) -> bool: return joke is String and joke != ""):
			return "%s is absent or is not a list of texts" % kind
	return ""


func _add(key: String, entry: Dictionary) -> void:
	var dry: Array[String] = []
	dry.assign(entry["dry"])
	var absurd: Array[String] = []
	absurd.assign(entry["absurd"])
	_entries[key] = {"fact": entry["fact"], "dry": dry, "absurd": absurd}
