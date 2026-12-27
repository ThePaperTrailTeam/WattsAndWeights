class_name ChatBook
extends RefCounted
## The questions that a player can ask a model, and the answers for each range of quality.
## A bad question adds one line to `errors` and does not enter the book.

var errors: PackedStringArray = PackedStringArray()

## id -> the text of the question, in the order of the file
var _questions: Dictionary[String, String] = {}
## id -> the lowest quality of a range -> the answers
var _answers: Dictionary[String, Dictionary] = {}
## id -> the score of the model that the answer needs. A question with no score needs the quality.
var _scores: Dictionary[String, String] = {}
## A personality -> `before` and `after`: the sentences around an answer.
var _moods: Dictionary[String, Dictionary] = {}
## A type of a model that does not write -> the lowest quality of a range -> what it makes.
var _types: Dictionary[String, Dictionary] = {}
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


## An answer of this model. The score that fits the question decides how good it is, and the personality puts its own
## words around it.
func answer_of(id: String, model: AiModel, rng: RandomNumberGenerator) -> String:
	if _types.has(model.recipe.type):
		var ranges: Dictionary = _types[model.recipe.type]
		var all: Array = ranges[_range_of(ranges, model.quality)]
		return all[rng.randi_range(0, all.size() - 1)]
	var text: String = answer(id, model.quality if not _scores.has(id) else model.score(_scores[id]), rng)
	if not _moods.has(model.card.mood) or text.is_empty():
		return text
	var place: String = "before" if rng.randf() < 0.5 else "after"
	var words: Array = _moods[model.card.mood][place]
	var extra: String = words[rng.randi_range(0, words.size() - 1)]
	return "%s %s" % ([extra, text] if place == "before" else [text, extra])


## The personalities and the types that have texts.
func moods() -> Array[String]:
	return _moods.keys()


func types() -> Array[String]:
	return _types.keys()


static func _range_of(ranges: Dictionary, quality: float) -> int:
	var best: int = -1
	for low: int in ranges:
		if low <= maxf(quality, 0.0) and low > best:
			best = low
	return best if best >= 0 else ranges.keys().min()


## An answer for this quality. No answer repeats until each answer of the range came.
func answer(id: String, quality: float, rng: RandomNumberGenerator) -> String:
	if not _answers.has(id):
		return ""
	var ranges: Dictionary = _answers[id]
	var best: int = _range_of(ranges, quality)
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
		_questions[entry["id"]] = entry["text"]
		_answers[entry["id"]] = _ranges(entry["answers"])
		if entry.has("score"):
			_scores[entry["id"]] = entry["score"]
	_read_extras(parser.data)


## The personalities and the types. A file with no such part is correct.
func _read_extras(data: Dictionary) -> void:
	var some: Variant = data.get("moods", {})
	for mood: Variant in (some as Dictionary if some is Dictionary else {}):
		var entry: Variant = some[mood]
		if ModelCard.MOODS.has(mood) and entry is Dictionary and _is_texts(entry.get("before")) and _is_texts(entry.get("after")):
			_moods[mood] = entry
		else:
			errors.append("the personality %s is not correct" % mood)
	some = data.get("types", {})
	for type: Variant in (some as Dictionary if some is Dictionary else {}):
		var problem: String = _range_problem("type %s" % type, some[type])
		if problem.is_empty() and ModelType.exists(type):
			_types[type] = _ranges(some[type])
		else:
			errors.append(problem if not problem.is_empty() else "there is no type %s" % type)


static func _ranges(entry: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for low: String in entry:
		made[low.to_int()] = entry[low]
	return made


static func _is_texts(list: Variant) -> bool:
	return list is Array and not list.is_empty() and list.all(func(text: Variant) -> bool: return text is String and text != "")


func _problem(entry: Variant) -> String:
	if not entry is Dictionary or not entry.get("id") is String or not entry.get("text") is String:
		return "a question has no id or no text"
	if _questions.has(entry["id"]):
		return "question %s: a second question has this id" % entry["id"]
	if entry.has("score") and not Scores.ALL.has(entry["score"]):
		return "question %s: there is no score %s" % [entry["id"], entry["score"]]
	return _range_problem("question %s" % entry["id"], entry.get("answers"))


func _range_problem(name: String, ranges: Variant) -> String:
	if not ranges is Dictionary or ranges.is_empty():
		return "%s: no answers" % name
	for low: Variant in ranges:
		if not (low is String and low.is_valid_int()):
			return "%s: the range %s is not a number" % [name, low]
		if not _is_texts(ranges[low]):
			return "%s: the range %s has no good list of answers" % [name, low]
	return ""
