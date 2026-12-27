class_name PartNames
extends RefCounted
## The names of the parts and of their makers: the real ones, or the invented ones of `FILE`. The rules always
## read `Part.real_name`, so the setting changes only what the player reads.

const FILE: String = "res://data/text/invented_names.json"

static var is_invented: bool = false
static var _words: Dictionary = {}


static func of_part(name: String) -> String:
	if not is_invented:
		return name
	var words: PackedStringArray = name.split(" ")
	var known: Dictionary = _read()["names"]
	for index: int in words.size():
		words[index] = known.get(words[index], words[index])
	return " ".join(words)


static func of_maker(maker: String) -> String:
	return _read()["makers"].get(maker, maker) if is_invented else maker


## A text of the game that can have a real name in it. Only the words that have no other meaning change here.
static func in_text(text: String) -> String:
	if not is_invented:
		return text
	var read: Dictionary = _read()
	for word: String in read["texts"]:
		text = text.replace(word, read["names"].get(word, read["makers"].get(word, word)))
	return text


static func _read() -> Dictionary:
	if _words.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		_words = data if data is Dictionary else {"makers": {}, "names": {}, "texts": []}
	return _words
