class_name Language
extends Translation
## The words of one language. The game makes each text in English, and the engine asks this class for the words of
## a text just before it draws it. So the rules, the saves, and the tests only know English.
##
## A file in `data/languages` has a key for each English text, as it stands in the code or in the data, with its
## places: `"%s users pay now": "{1} përdorues paguajnë tani"`. `{1}` is the first place, and the order can change.
## A text that no key fits is looked up line by line, and then sentence by sentence. What is still not found stays English.

const FOLDER: String = DataFiles.DATA + "/languages"
const ENGLISH: String = "en"
## The texts that a language keeps ready. Prices and times make new texts all the time.
const MOST_READY: int = 4000
## A place in a place in a place. A deeper text is a mistake.
const DEEPEST: int = 4

static var active: Language
## True in the tool that looks for texts with no words. Then `missing` has them.
static var is_collecting: bool = false
static var missing: Dictionary[String, bool] = {}
static var _place: RegEx = RegEx.create_from_string("%%|%[-+0-9.]*[sdf]|\\{[a-z_]+\\}")
static var _letter: RegEx = RegEx.create_from_string("[A-Za-z]{2}")
static var _sentence: RegEx = RegEx.create_from_string("[^.!?]+(?:[.!?]+(?!\\s|$)[^.!?]*)*[.!?]*\\s*")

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
	var regex: RegEx

	func fit(text: String) -> RegExMatch:
		if not text.contains(piece):
			return null
		if regex == null:
			regex = RegEx.create_from_string(Language.regex_of(key))
		return regex.search(text)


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


func add(key: String, words: String) -> void:
	var places: Array[RegExMatch] = _place.search_all(key)
	if places.is_empty():
		_exact[key] = words
		return
	var shape: Shape = Shape.new()
	shape.key = key
	shape.words = words
	var at: int = 0
	for place: RegExMatch in places + ([null] as Array[RegExMatch]):
		var piece: String = key.substr(at, (key.length() if place == null else place.get_start()) - at)
		at = 0 if place == null else place.get_end()
		shape.weight += piece.length()
		if piece.length() > shape.piece.length():
			shape.piece = piece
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
	if _exact.has(text):
		return _exact[text]
	if _letter.search(text) == null or depth > DEEPEST:
		return text
	for word: String in [text.get_slice(" ", 0), ""]:
		for shape: Shape in _shapes.get(word, []):
			var found: RegExMatch = shape.fit(text)
			if found != null:
				return _filled(shape, found, depth)
	var parts: PackedStringArray = _pieces(text)
	if parts.size() < 2:
		if is_collecting:
			missing[text] = true
		return text
	var made: String = ""
	for part: String in parts:
		var core: String = part.strip_edges()
		made += part if core.is_empty() else part.replace(core, _find(core, depth + 1))
	return made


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
