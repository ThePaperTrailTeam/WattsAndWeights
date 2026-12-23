class_name SaveSlots
extends RefCounted
## The five places for a saved game. Each slot is a folder with the files of one `SaveStore`, and
## a small file with the name that the player gave it. It has no node.
##
## A version of the game before the slots had one save in the main folder. `open` copies it into
## slot 1, one time. The old files stay where they are, so nothing is lost if a step fails.

const COUNT: int = 5
const FOLDER: String = "slot_%d"
## A copy that is not complete has this name.
const NEW_FOLDER: String = "slot_%d.new"
const NAME_FILE: String = "slot.cfg"
## It says that slot 1 has the old save, so a slot that the player deletes stays empty.
const MARK_FILE: String = "slots.cfg"
const NAME_LETTERS: int = 24


## One line of the list.
class Info:
	extends RefCounted
	## From 1 to `COUNT`.
	var number: int = 0
	var name: String = ""
	## True if the slot has no file of a save.
	var is_empty: bool = true
	## True if the slot has a save that the game can read.
	var is_good: bool = false
	## Why the save is not good, or that only the backup is good, or an empty text.
	var reason: String = ""
	## The date in the game, such as `6 January 2020`.
	var date: String = ""
	var hour: int = 0
	var cash: float = 0.0
	var pcs: int = 0
	## Unix time in UTC.
	var saved_at: int = 0


## Why slot 1 does not have the old save, or an empty text.
var notice: String = ""

var _folder: String
## True if the old save could not move. Slot 1 is then the main folder itself.
var _is_old: bool = false


func _init(folder: String) -> void:
	_folder = folder


## Finds the slots, and brings the save of an older version into slot 1.
func open() -> void:
	notice = ""
	_is_old = false
	var old: SaveStore = SaveStore.new(_folder)
	if not old.has_files() or _is_marked() or store(1).has_files():
		return
	var problem: String = _copy_old()
	if problem.is_empty():
		_mark()
		return
	_is_old = true
	notice = "The game cannot move the old save into slot 1: %s. It uses the save where it is." % problem


## The store of a slot.
func store(number: int) -> SaveStore:
	return SaveStore.new(folder_of(number))


func folder_of(number: int) -> String:
	return _folder if number == 1 and _is_old else _folder.path_join(FOLDER % number)


func list() -> Array[Info]:
	var found: Array[Info] = []
	for number: int in range(1, COUNT + 1):
		found.append(look(number))
	return found


## Reads one slot, with no full load of its game.
func look(number: int) -> Info:
	var info: Info = Info.new()
	info.number = number
	info.name = _name(number)
	var files: SaveStore = store(number)
	info.is_empty = not files.has_files()
	if info.is_empty:
		return info
	var values: Dictionary = files.look()
	info.reason = files.notice
	info.is_good = not values.is_empty()
	if info.is_good:
		info.hour = values["hour"]
		info.date = GameState.date_of(info.hour)
		info.cash = values["cash"]
		info.pcs = values["pcs"]
		info.saved_at = values["saved_at"]
	return info


## The good slots, the newest one first.
func newest() -> Array[Info]:
	var good: Array[Info] = list().filter(func(info: Info) -> bool: return info.is_good)
	good.sort_custom(func(a: Info, b: Info) -> bool:
		return a.saved_at > b.saved_at if a.saved_at != b.saved_at else a.number < b.number)
	return good


## The first slot with no save, or 0.
func first_empty() -> int:
	for number: int in range(1, COUNT + 1):
		if not store(number).has_files():
			return number
	return 0


static func is_slot(number: int) -> bool:
	return number >= 1 and number <= COUNT


## Gives a slot a name. An empty name gives the usual one back. An empty text on success, or the
## reason.
func rename(number: int, name: String) -> String:
	if not is_slot(number):
		return "There is no slot %d." % number
	var error: Error = DirAccess.make_dir_recursive_absolute(folder_of(number))
	if error == OK:
		var file: ConfigFile = ConfigFile.new()
		file.set_value("slot", "name", name.strip_edges().left(NAME_LETTERS))
		error = file.save(folder_of(number).path_join(NAME_FILE))
	return "" if error == OK else "The game cannot write the name: %s." % error_string(error)


## Removes all files of a slot. Nothing brings them back, so a screen asks first.
func delete(number: int) -> String:
	if not is_slot(number):
		return "There is no slot %d." % number
	if number == 1 and _is_old:
		return "The old save is not in a slot yet, so the game cannot delete it."
	var folder: String = folder_of(number)
	if not DirAccess.dir_exists_absolute(folder):
		return ""
	return _remove(folder)


func _name(number: int) -> String:
	var file: ConfigFile = ConfigFile.new()
	if file.load(folder_of(number).path_join(NAME_FILE)) == OK:
		var name: Variant = file.get_value("slot", "name", "")
		if name is String and not (name as String).strip_edges().is_empty():
			return (name as String).strip_edges().left(NAME_LETTERS)
	return "Garage %d" % number


# ---------------------------------------------------------------- the old save

## Copies each file of the old save, compares the copies, and only then gives the folder its name.
func _copy_old() -> String:
	var target: String = _folder.path_join(NEW_FOLDER % 1)
	if DirAccess.dir_exists_absolute(target):
		var problem: String = _remove(target)
		if not problem.is_empty():
			return problem
	var error: Error = DirAccess.make_dir_recursive_absolute(target)
	if error != OK:
		return error_string(error)
	for file: String in DirAccess.get_files_at(_folder):
		if not file.begins_with("save."):
			continue
		var from: String = _folder.path_join(file)
		var to: String = target.path_join(file)
		error = DirAccess.copy_absolute(from, to)
		if error != OK:
			return error_string(error)
		if FileAccess.get_file_as_bytes(from) != FileAccess.get_file_as_bytes(to):
			return "a copy is not the same as its file"
	var slot: String = _folder.path_join(FOLDER % 1)
	if DirAccess.dir_exists_absolute(slot):
		# It has no save, or `open` stops before this.
		var problem: String = _remove(slot)
		if not problem.is_empty():
			return problem
	error = DirAccess.rename_absolute(target, slot)
	return "" if error == OK else error_string(error)


func _is_marked() -> bool:
	var file: ConfigFile = ConfigFile.new()
	return file.load(_folder.path_join(MARK_FILE)) == OK \
			and file.get_value("slots", "has_old_save", false) == true


func _mark() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("slots", "has_old_save", true)
	var error: Error = file.save(_folder.path_join(MARK_FILE))
	if error != OK:
		push_warning("The game cannot mark the old save: %s" % error_string(error))


func _remove(folder: String) -> String:
	for file: String in DirAccess.get_files_at(folder):
		var error: Error = DirAccess.remove_absolute(folder.path_join(file))
		if error != OK:
			return "The game cannot delete %s: %s." % [file, error_string(error)]
	var error: Error = DirAccess.remove_absolute(folder)
	return "" if error == OK else "The game cannot delete the slot: %s." % error_string(error)
