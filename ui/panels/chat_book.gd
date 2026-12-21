class_name ChatBook
extends RefCounted
## The questions that a player can ask a model, and the answers for each range of quality.
## A bad question adds one line to `errors` and does not enter the book.

var errors: PackedStringArray = PackedStringArray()

## id -> the text of the question, in the order of the file
var _questions: Dictionary[String, String] = {}
## id -> the lowest quality of a range -> the answers
var _answers: Dictionary[String, Dictionary] = {}
## `id/range` -> the answers that the player saw in this round. The last one is the newest.
var _seen: Dictionary[String, Array] = {}


static func from_text(json: String) -> ChatBook:
	var book: ChatBook = ChatBook.new()
	book._read(json)
	return book


func ids() -> Array[String]:
	return _questions.keys()


## An empty text if no question has this id.
func question(id: String) -> String:
	return _questions.get(id, "")


## An answer for this quality. No answer repeats until each answer of the range came.
func answer(id: String, quality: float, rng: RandomNumberGenerator) -> String:
	if not _answers.has(id):
		return ""
	var ranges: Dictionary = _answers[id]
	var best: int = -1
	for low: int in ranges:
		if low <= maxf(quality, 0.0) and low > best:
			best = low
	if best < 0:
		best = ranges.keys().min()
	var all: Array = ranges[best]
	var key: String = "%s/%d" % [id, best]
	var seen: Array = _seen.get(key, [])
	var left: Array = all.filter(func(text: String) -> bool: return not text in seen)
	if left.is_empty():
		var last: String = seen[-1]
		seen = []
		left = all.duplicate()
		if left.size() > 1:
			left.erase(last)
	var text: String = left[rng.randi_range(0, left.size() - 1)]
	seen.append(text)
	_seen[key] = seen
	return text


## The answers that the player saw, for a save.
func to_dict() -> Dictionary:
	return _seen.duplicate(true)


## Data that is not valid is ignored.
func restore(d: Dictionary) -> void:
	_seen.clear()
	for id: String in _answers:
		for low: int in _answers[id]:
			var key: String = "%s/%d" % [id, low]
			var saved: Variant = d.get(key)
			if not saved is Array:
				continue
			var kept: Array = []
			for text: Variant in saved:
				if text is String and text in _answers[id][low] and not text in kept:
					kept.append(text)
			if not kept.is_empty():
				_seen[key] = kept


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	var list: Variant = parser.data.get("questions") if parser.data is Dictionary else null
	if not list is Array:
		errors.append("the file has no list of questions")
		return
	for entry: Variant in list:
		var problem: String = _problem(entry)
		if not problem.is_empty():
			errors.append(problem)
			continue
		var ranges: Dictionary = {}
		for low: String in entry["answers"]:
			ranges[low.to_int()] = entry["answers"][low]
		_questions[entry["id"]] = entry["text"]
		_answers[entry["id"]] = ranges


func _problem(entry: Variant) -> String:
	if not entry is Dictionary or not entry.get("id") is String or not entry.get("text") is String:
		return "a question has no id or no text"
	if _questions.has(entry["id"]):
		return "question %s: a second question has this id" % entry["id"]
	var ranges: Variant = entry.get("answers")
	if not ranges is Dictionary or ranges.is_empty():
		return "question %s: no answers" % entry["id"]
	for low: Variant in ranges:
		if not (low is String and low.is_valid_int()):
			return "question %s: the range %s is not a number" % [entry["id"], low]
		var list: Variant = ranges[low]
		if not list is Array or list.is_empty() or not list.all(
				func(text: Variant) -> bool: return text is String and text != ""):
			return "question %s: the range %s has no good list of answers" % [entry["id"], low]
	return ""
