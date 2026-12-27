class_name Language
extends Translation
## The words of one language. The game makes each text in English, and the engine asks this class for the words of
## a text just before it draws it. So the rules, the saves, and the tests only know English.
##
## A file in `data/languages` has a key for each English text, as it stands in the code or in the data, with its
## places: `"%s users pay now": "{1} përdorues paguajnë tani"`. `{1}` is the first place, and the order can change.
## A text that no key fits is looked up in groups of lines or sentences, then at its commas and colons. What is still not found
## stays English.

const FOLDER: String = DataFiles.DATA + "/languages"
const ENGLISH: String = "en"
## The texts that a language keeps ready. Prices and times make new texts all the time.
const MOST_READY: int = 4000
## A place in a place in a place. A deeper text is a mistake.
const DEEPEST: int = 4
## A key with fewer letters of its own than this ("%s of %s") fits too many texts, so the game tries it last.
const WEAK: int = 7
## The letters that a place for a number counts for, when more than one key fits.
const NUMBER: int = 4
## An unknown piece between two commas is a name if it has this many words at most.
const NAME_WORDS: int = 3

static var active: Language
## True in the tool that looks for texts with no words. Then `missing` has them.
static var is_collecting: bool = false
static var missing: Dictionary[String, bool] = {}
static var _place: RegEx = RegEx.create_from_string("%%|%[-+0-9.]*[sdf]|\\{[a-z_]+\\}")
static var _letter: RegEx = RegEx.create_from_string("[A-Za-z]{2}")
static var _sentence: RegEx = RegEx.create_from_string("[^.!?]+(?:[.!?]+(?!\\s|$)[^.!?]*)*[.!?]*\\s*")
static var _new_sentence: RegEx = RegEx.create_from_string("\\n|(?<!Dr|Mr|St)[.!?][\"')]?\\s+\\S")

## The name of the language in its own words.
var title: String = ""
var _exact: Dictionary[String, String] = {}
## The keys with places, by their first word. The ones that start with a place are in the empty word.
var _shapes: Dictionary[String, Array] = {}
var _ready_texts: Dictionary[String, String] = {}


## One English text with places in it.
class Shape:
	extends RefCounted
	var key: String
	## The longest piece with no place in it. A text with no such piece does not fit.
	var piece: String
	var words: String
	var weight: int = 0
	var is_weak: bool = false
	## The places that can hold many sentences: a place after a full sentence, with nothing more in its line.
	var open_places: Array[int] = []
	var regex: RegEx

	## Null if the text does not fit. A place in a sentence never holds the start of the next sentence.
	func fit(text: String) -> RegExMatch:
		if not text.contains(piece):
			return null
		if regex == null:
			regex = RegEx.create_from_string(Language.regex_of(key))
		var found: RegExMatch = regex.search(text)
		if found == null:
			return null
		for index: int in range(1, found.get_group_count() + 1):
			if not open_places.has(index) and Language._new_sentence.search(found.get_string(index)) != null:
				return null
		return found


## The codes of all languages, with English first.
static func codes() -> Array[String]:
	var found: Array[String] = [ENGLISH]
	for file: String in DataFiles.names(FOLDER):
		found.append(file.get_basename())
	return found


static func title_of(code: String) -> String:
	if code == ENGLISH:
		return "English"
	var made: Language = read(code)
	return code if made == null or made.title.is_empty() else made.title


## Null if there is no correct file for this language.
static func read(code: String) -> Language:
	if not codes().has(code) or code == ENGLISH:
		return null
	var data: Variant = JSON.parse_string(DataFiles.text(FOLDER.path_join(code + ".json")))
	if not data is Dictionary or not data.get("words") is Dictionary:
		return null
	var made: Language = Language.new()
	made.locale = code
	made.title = str(data.get("title", ""))
	for key: Variant in data["words"]:
		if data["words"][key] is String and not (data["words"][key] as String).is_empty():
			made.add(str(key), data["words"][key])
	return made


## Shows the game in this language from now on.
static func use(code: String) -> void:
	if (ENGLISH if active == null else active.locale) == code:
		return
	if active != null:
		TranslationServer.remove_translation(active)
	active = read(code)
	if active != null:
		TranslationServer.add_translation(active)
	TranslationServer.set_locale(ENGLISH if active == null else active.locale)


## The words for a text that the game draws itself. The engine translates the text of a control alone.
static func of(text: String) -> String:
	return text if active == null else active.words_of(text)


## False for a text that has no key of its own, such as the text of a license. Only its pieces can have words.
static func has_own_words(text: String) -> bool:
	return active != null and active._exact.has(text)


func add(text: String, meaning: String) -> void:
	# The game puts a space at the edge of a text to join it to the next one.
	var key: String = text.strip_edges()
	var words: String = meaning.strip_edges()
	var places: Array[RegExMatch] = _place.search_all(key)
	if places.is_empty():
		_exact[key] = words
		return
	var shape: Shape = Shape.new()
	shape.key = key
	shape.words = words
	var letters: int = 0
	var at: int = 0
	for place: RegExMatch in places + ([null] as Array[RegExMatch]):
		var piece: String = key.substr(at, (key.length() if place == null else place.get_start()) - at)
		at = 0 if place == null else place.get_end()
		shape.weight += piece.length()
		# A place for a number takes fewer texts than a place for words.
		if place != null and place.get_string()[-1] in "df":
			shape.weight += NUMBER
		letters += piece.replace(" ", "").length()
		if piece.length() > shape.piece.length():
			shape.piece = piece
	for index: int in places.size():
		var before: String = key.left(places[index].get_start()).strip_edges()
		var after: String = key.substr(places[index].get_end()).left(1)
		if (before.is_empty() or before.right(1) in ".!?:") and (after.is_empty() or after == "\n"):
			shape.open_places.append(index + 1)
	shape.is_weak = letters < WEAK
	var start: String = key.left(places[0].get_start())
	var word: String = start.get_slice(" ", 0) if start.contains(" ") else ""
	var list: Array = _shapes.get_or_add(word, [])
	# The text with the most letters of its own fits best.
	list.insert(list.bsearch_custom(shape, func(a: Shape, b: Shape) -> bool: return a.weight > b.weight), shape)


func _get_message(source: StringName, _context: StringName) -> StringName:
	return StringName(words_of(String(source)))


func words_of(text: String) -> String:
	if _ready_texts.has(text):
		return _ready_texts[text]
	if _letter.search(text) == null:
		return text
	if _ready_texts.size() >= MOST_READY:
		_ready_texts.clear()
	_ready_texts[text] = _find(text, 0)
	return _ready_texts[text]


func _find(text: String, depth: int) -> String:
	var core: String = text.strip_edges()
	if core != text:
		return text if core.is_empty() else text.replace(core, _find(core, depth))
	if _exact.has(text):
		return _exact[text]
	if _letter.search(text) == null or depth > DEEPEST:
		return text
	if text.begins_with("[i]") and text.ends_with("[/i]"):
		return "[i]%s[/i]" % _find(text.trim_prefix("[i]").trim_suffix("[/i]"), depth + 1)
	var made: String = _shaped(text, depth, false)
	if not made.is_empty():
		return made
	var parts: PackedStringArray = _pieces(text)
	if parts.size() > 1:
		return _joined(parts, depth)
	made = _in_other_form(text, depth)
	if made.is_empty():
		made = _in_a_list(text, depth, 0)
	if made.is_empty():
		made = _shaped(text, depth, true)
	if made.is_empty():
		made = _in_a_list(text, depth, NAME_WORDS)
	if made.is_empty():
		if is_collecting:
			missing[text] = true
		return text
	return made


## The words of the best key that fits the full text, or an empty text.
func _shaped(text: String, depth: int, is_weak: bool) -> String:
	for word: String in [text.get_slice(" ", 0), ""]:
		for shape: Shape in _shapes.get(word, []):
			var found: RegExMatch = shape.fit(text) if shape.is_weak == is_weak else null
			if found != null:
				return _filled(shape, found, depth)
	return ""


## The words for many lines or sentences. One key can hold some of them, so the longest group comes first.
func _joined(parts: PackedStringArray, depth: int) -> String:
	var made: String = ""
	var at: int = 0
	while at < parts.size():
		var end: int = parts.size() - (1 if at == 0 else 0)
		var group: String = ""
		while end > at + 1:
			var text: String = "".join(parts.slice(at, end))
			var core: String = text.strip_edges()
			group = _exact.get(core, "")
			if group.is_empty():
				group = _shaped(core, depth + 1, false)
			if not group.is_empty():
				group = text.replace(core, group)
				break
			end -= 1
		made += _find(parts[at], depth + 1) if group.is_empty() else group
		at = maxi(end, at + 1)
	return made


## The words of the same text with a full stop at the end, in capital letters, or with a different first letter.
func _in_other_form(text: String, depth: int) -> String:
	if text.ends_with("."):
		var core: String = text.trim_suffix(".")
		var made: String = _find(core, depth + 1)
		return "" if made == core else made + "."
	if text == text.to_upper():
		return _exact.get(text.left(1) + text.substr(1).to_lower(), "").to_upper()
	var first: String = text.left(1)
	if first == first.to_lower():
		return _exact.get(first.to_upper() + text.substr(1), "").to_lower()
	var words: String = _known(first.to_lower() + text.substr(1), depth)
	return words.left(1).to_upper() + words.substr(1)


func _known(text: String, depth: int) -> String:
	var words: String = _exact.get(text, "")
	return _shaped(text, depth + 1, false) if words.is_empty() else words


## The words for a list such as "Mixed precision, 10 points", or an empty text if a piece of it is not known. A piece
## with few words can be a name, and it stays.
func _in_a_list(text: String, depth: int, name_words: int) -> String:
	var between: String = ", " if text.contains(", ") else ": "
	var parts: PackedStringArray = text.split(between)
	if parts.size() < 2:
		return ""
	var known: int = 0
	for index: int in parts.size():
		var words: String = _known(parts[index], depth)
		if words.is_empty() and name_words > 0:
			words = _shaped(parts[index], depth + 1, true)
		if words.is_empty() and between == ", " and parts[index].contains(": "):
			words = _in_a_list(parts[index], depth + 1, name_words)
		if not words.is_empty():
			known += 1
			parts[index] = words
		elif _letter.search(parts[index]) != null and parts[index].split(" ", false).size() > name_words:
			return ""
	return "" if known == 0 else between.join(parts)


func _filled(shape: Shape, found: RegExMatch, depth: int) -> String:
	var made: String = shape.words
	# The last place first, and each one time only: a value can have braces in it.
	var values: Dictionary[String, String] = {}
	for index: int in range(1, found.get_group_count() + 1):
		values["{%d}" % index] = _find(found.get_string(index), depth + 1)
	var result: String = ""
	var at: int = 0
	while at < made.length():
		var end: int = made.find("}", at) if made[at] == "{" else -1
		var place: String = made.substr(at, end - at + 1) if end > at else ""
		result += values.get(place, made[at])
		at += place.length() if values.has(place) else 1
	return result


## The lines of a text, or the sentences of one line.
static func _pieces(text: String) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	if text.contains("\n"):
		for line: String in text.split("\n"):
			parts.append(line + "\n")
		parts[-1] = parts[-1].trim_suffix("\n")
		return parts
	for found: RegExMatch in _sentence.search_all(text):
		parts.append(found.get_string())
	return parts if "".join(parts) == text else PackedStringArray([text])


## The regular expression for a text with places. A number place only takes a number.
static func regex_of(key: String) -> String:
	var made: String = "^"
	var at: int = 0
	for place: RegExMatch in _place.search_all(key):
		made += _escaped(key.substr(at, place.get_start() - at))
		var mark: String = place.get_string()
		made += "%" if mark == "%%" else "([-+]?[0-9][0-9.,]*)" if mark[-1] in "df" else "((?s).*?)"
		at = place.get_end()
	return made + _escaped(key.substr(at)) + "$"


static func _escaped(text: String) -> String:
	var made: String = ""
	for letter: String in text:
		made += ("\\" + letter) if letter in "\\^$.|?*+()[]{}" else letter
	return made
