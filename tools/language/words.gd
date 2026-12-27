extends SceneTree
## Finds each English text of the game, and writes the ones that a language does not have yet.
##
##     godot --headless --path . --script tools/language/words.gd -- sq missing.json
##
## The file gets the texts by their place: the code, and each file of the data. A translator fills in the values and
## puts them into `data/languages/sq.json`. The tool also prints the keys of the language that the game does not use.

const FOLDERS: Array[String] = ["res://sim", "res://ui"]
## The fields of the data with words for the player. All other fields are ids and numbers.
const FIELDS: Array[String] = ["name", "text", "title", "subject", "body", "from", "headline", "about", "label", "line",
		"lines", "words", "note", "detail", "result", "effect", "question", "story", "joke", "description", "answer", "reason"]
## The names of real parts and of files with no words for the player.
const NOT: Array[String] = ["parts", "languages", "sources.json"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		print("Give the code of a language and a file for the result.")
		quit(1)
		return
	var language: Language = Language.read(args[0])
	if language == null:
		print("There is no language %s." % args[0])
		quit(1)
		return
	var have: Dictionary = (JSON.parse_string(DataFiles.text(Language.FOLDER.path_join(args[0] + ".json"))) as Dictionary)["words"]
	var all: Dictionary[String, String] = every_text()
	var missing: Dictionary = {}
	var count: int = 0
	var words: int = 0
	for text: String in all:
		if have.has(text):
			continue
		(missing.get_or_add(all[text], {}) as Dictionary)[text] = ""
		count += 1
		words += text.split(" ", false).size()
	var out: FileAccess = FileAccess.open(args[1], FileAccess.WRITE)
	out.store_string(JSON.stringify(missing, "\t", false))
	for place: String in missing:
		print("%5d  %s" % [missing[place].size(), place])
	print("%d of %d texts have no words yet (%d words)." % [count, all.size(), words])
	var unused: Array = have.keys().filter(func(key: String) -> bool: return not all.has(key))
	print("%d keys are not in the game." % unused.size())
	for key: String in unused.slice(0, 20):
		print("  ", key)
	quit()


## Each text with the place where it is.
static func every_text() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for folder: String in FOLDERS:
		for file: String in _files(folder, ".gd"):
			for text: String in of_code(FileAccess.get_file_as_string(file)):
				if not found.has(text):
					found[text] = file.trim_prefix("res://")
	for file: String in _files(DataFiles.DATA, ".json"):
		if NOT.any(func(name: String) -> bool: return file.trim_prefix(DataFiles.DATA + "/").begins_with(name)):
			continue
		var texts: Array[String] = []
		_of_data(JSON.parse_string(FileAccess.get_file_as_string(file)), "", texts)
		for text: String in texts:
			if not found.has(text):
				found[text] = file.trim_prefix("res://")
	return found


## The texts of one script that look like words for a player. Two strings with a plus between them are one text.
static func of_code(code: String) -> Array[String]:
	var string: String = "\"(?:[^\"\\\\\\n]|\\\\.)*\""
	var comment: RegEx = RegEx.create_from_string("(?m)^\\s*(#|class_name|extends|const [A-Z_]+: String = \"(res|user):).*$")
	var literal: RegEx = RegEx.create_from_string("&?%s(?:\\s*\\+\\s*\\\\?\\s*%s)*" % [string, string])
	var one: RegEx = RegEx.create_from_string(string)
	var made: Array[String] = []
	for found: RegExMatch in literal.search_all(comment.sub(code, "", true)):
		if found.get_string().begins_with("&"):
			continue
		var text: String = ""
		for part: RegExMatch in one.search_all(found.get_string()):
			text += part.get_string().trim_prefix("\"").trim_suffix("\"").c_unescape()
		var before: String = code.substr(maxi(0, code.find(found.get_string()) - 24), mini(24, code.find(found.get_string())))
		if is_words(text) and not (before.contains("print(") or before.contains("push_") or before.contains("assert(")):
			made.append(text)
	return made


static func is_words(text: String) -> bool:
	if text.contains("://") or text.contains("\t") or text.contains("{\"") or text.contains(";") and text.contains("uniform"):
		return false
	var core: String = RegEx.create_from_string("%[-+0-9.]*[sdf]|\\{[a-z_]+\\}").sub(text, "", true)
	if RegEx.create_from_string("[A-Za-z]{2}").search(core) == null:
		return false
	if core.contains(" "):
		return RegEx.create_from_string("[a-z]{2}").search(core) != null
	# One word: a word for the player starts with a capital letter, and it is no name of a class or a node.
	return RegEx.create_from_string("^[A-Z][a-z]+[.:!?]?$").search(core) != null


static func _of_data(data: Variant, field: String, texts: Array[String]) -> void:
	if data is Dictionary:
		for key: Variant in data:
			_of_data(data[key], str(key) if not str(key).is_empty() else field, texts)
	elif data is Array:
		for one: Variant in data:
			_of_data(one, field, texts)
	elif data is String and (FIELDS.has(field) or (data as String).contains(" ")) and is_words(data):
		texts.append(data)


static func _files(folder: String, end: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(end):
			found.append(folder.path_join(file))
	for name: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(name), end))
	return found
