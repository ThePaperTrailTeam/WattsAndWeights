class_name DataFiles
extends RefCounted
## Reads the data files of the game, with the changes of the mods of the player. Each reader of a file in `res://data`
## uses this class. A mod is a folder with a copy of the tree of `data`, such as `mods/more_cards/parts/gpu.json`,
## and each of its files has only the things that are new or different. `docs/mods.md` has the rules for a player.
##
## A mod has data only. The game never runs a script or loads a scene from its folder.

const DATA: String = "res://data"
const FOLDER: String = "user://mods"
## An entry with this field set to true goes away.
const REMOVE: String = "remove"
## A larger file is a mistake, or it wants to stop the game.
const MOST_BYTES: int = 4 * 1024 * 1024

## The names of the mods that are in use, in the order in which the game reads them.
static var mods: Array[String] = []
## What is wrong with the files of the mods.
static var problems: Array[String] = []
static var _folder: String = ""


## Finds the mods. A later mod wins, and the names give the order. `is_on` is false if the player wants no mods.
static func open(folder: String = FOLDER, is_on: bool = true) -> void:
	mods.clear()
	problems.clear()
	_folder = folder
	if not is_on or not DirAccess.dir_exists_absolute(folder):
		return
	var found: PackedStringArray = DirAccess.get_directories_at(folder)
	found.sort()
	for name: String in found:
		if not name.begins_with("."):
			mods.append(name)


## The text of one file of the game with the changes of all mods in it.
static func text(path: String) -> String:
	var base: String = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var data: Variant = null
	var is_changed: bool = false
	for mod: String in mods:
		var file: String = _path(mod, path)
		if not FileAccess.file_exists(file):
			continue
		var change: Variant = _read(file)
		if change == null:
			continue
		if not is_changed:
			data = JSON.parse_string(base) if not base.is_empty() else null
			is_changed = true
		if data != null and typeof(change) != typeof(data):
			problems.append("%s: the file must be %s" % [_short(file), "a list" if data is Array else "an object"])
			continue
		data = merged(data, change)
	return JSON.stringify(data, "", false, true) if is_changed and data != null else base


## The names of the files in one folder of the data, with the new files of the mods.
static func names(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var places: PackedStringArray = PackedStringArray([folder])
	for mod: String in mods:
		places.append(_path(mod, folder))
	for place: String in places:
		if DirAccess.dir_exists_absolute(place):
			for name: String in DirAccess.get_files_at(place):
				if name.ends_with(".json") and not found.has(name):
					found.append(name)
	found.sort()
	return found


## `change` on top of `base`. An object gets each key of the change. A list of things with an `id` gets each thing of
## the change, and a thing with an id that is there already gets only the new fields. Each other value takes the
## place of the old one.
static func merged(base: Variant, change: Variant) -> Variant:
	if base is Dictionary and change is Dictionary:
		var made: Dictionary = (base as Dictionary).duplicate()
		for key: Variant in change:
			if change[key] is Dictionary and change[key].get(REMOVE) is bool and change[key][REMOVE]:
				made.erase(key)
			else:
				made[key] = merged(made.get(key), change[key])
		return made
	if base is Array and change is Array and _has_ids(base) and _has_ids(change):
		var list: Array = (base as Array).duplicate()
		for entry: Dictionary in change:
			var at: int = list.find_custom(func(one: Dictionary) -> bool: return one["id"] == entry["id"])
			if entry.get(REMOVE) is bool and entry[REMOVE]:
				if at >= 0:
					list.remove_at(at)
			elif at >= 0:
				list[at] = merged(list[at], entry)
			else:
				list.append(entry)
		return list
	return change


static func _has_ids(list: Array) -> bool:
	return list.all(func(one: Variant) -> bool: return one is Dictionary and one.get("id") is String)


## Null if the file is not correct. Then `problems` has the reason.
static func _read(file: String) -> Variant:
	var opened: FileAccess = FileAccess.open(file, FileAccess.READ)
	if opened == null:
		problems.append("%s: %s" % [_short(file), error_string(FileAccess.get_open_error())])
		return null
	if opened.get_length() > MOST_BYTES:
		problems.append("%s: the file is too large" % _short(file))
		return null
	var parser: JSON = JSON.new()
	if parser.parse(opened.get_as_text()) != OK:
		problems.append("%s, line %d: %s" % [_short(file), parser.get_error_line() + 1, parser.get_error_message()])
		return null
	if not (parser.data is Dictionary or parser.data is Array):
		problems.append("%s: the file must be a list or an object" % _short(file))
		return null
	return parser.data


static func _path(mod: String, path: String) -> String:
	return _folder.path_join(mod).path_join(path.trim_prefix(DATA).trim_prefix("/"))


static func _short(file: String) -> String:
	return file.trim_prefix(_folder).trim_prefix("/")
