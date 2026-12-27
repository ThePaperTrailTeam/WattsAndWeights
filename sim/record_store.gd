class_name RecordStore
extends RefCounted
## The achievements of all games of the player, with the real date of each one. They are in one file beside the
## saves, so they stay when a game goes away.

const FILE: String = "records.json"

## The date of each achievement, such as `2026-12-27`.
var dates: Dictionary[String, String] = {}
var _path: String = ""


static func open(folder: String) -> RecordStore:
	var made: RecordStore = RecordStore.new()
	made._path = folder.path_join(FILE)
	if not FileAccess.file_exists(made._path):
		return made
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(made._path)) == OK and json.data is Dictionary:
		for id: Variant in json.data:
			if id is String and Records.ALL.has(id) and json.data[id] is String:
				made.dates[id] = json.data[id]
	return made


## Adds the achievements that are new. False if the file cannot be written.
func add(ids: Array, date: String) -> bool:
	var is_new: bool = false
	for id: String in ids:
		if not dates.has(id):
			dates[id] = date
			is_new = true
	if not is_new:
		return true
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	# The new file takes the place of the old one only when it is complete.
	var file: FileAccess = FileAccess.open(_path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	var is_good: bool = file.store_string(JSON.stringify(dates, "\t"))
	file.close()
	return is_good and DirAccess.rename_absolute(_path + ".new", _path) == OK
