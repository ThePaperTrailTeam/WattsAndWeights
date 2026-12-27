class_name SaveStore
extends RefCounted
## Safe save files in one folder. `save.json` is the newest save, and `save.bak` is the
## save before it. A file that the game cannot read is kept as `save.bad`. The last save of
## each older version of the file stays, such as `save.v1.bak` from version 0.1 of the game.
##
## Godot reads about one of three decimal numbers back from JSON with a small error, and it
## reads each integer as a float. Thus the file holds each float as its 8 bytes in hex, next
## to a value for people. A bare number in the file is an integer.
##
## `saved_at` is the time of the computer at the save. It is not a part of the state, and an
## older version of the game ignores it.

## Version 2 added the orders and the ledger. Version 3 added the items and
## the mail. Version 4 added the repairs and the goals. Version 5 added the internet.
## Version 6 added the places of the company. Version 7 added the hall. An older game does not know this
## place, and it must say that the save is newer, not that it is damaged.
const VERSION: int = 7
const FILE: String = "save.json"
const BACKUP: String = "save.bak"
const TEMPORARY: String = "save.tmp"
const BAD: String = "save.bad"
const OLD_BACKUP: String = "save.v%d.bak"
## JSON numbers hold each integer up to this one.
const MAX_INTEGER: int = 9007199254740992

## What the player must know after `load_latest`, or an empty text.
var notice: String = ""
## The internet lines for a load. With null, these are the lines of the game.
var lines: LineCatalog = null
## The id of a part that the last load did not find, or an empty text.
var lost_part: String = ""

var _folder: String
## Why `_read_state` gave null.
var _fault: String = ""
## The MD5 of the last file that this store wrote and read back with success. While the file
## still has it, the file is good, and a save does not read it again.
var _good_md5: String = ""
## The text of `prepare`, and its data as a reader sees it.
var _text: String = ""
var _seen: Variant = null
## The version and the time of the last file that `_read_values` read with success.
var _version: int = 0
var _saved_at: int = 0


func _init(folder: String) -> void:
	_folder = folder


## An empty text on success, or a sentence that says why not.
## A failure does not change the older saves.
func save(state: GameState) -> String:
	prepare(state)
	return finish(state)


## The first part of a save: the text of this state. With `finish` in the next frame, no frame
## is slow. A new call takes the place of a text that waits.
func prepare(state: GameState) -> void:
	var data: String = JSON.stringify(_encode(state.to_dict()), "", true, true)
	# The sum and the check must use the data as a reader sees it.
	_seen = JSON.parse_string(data)
	_text = '{"saved_at":%d,"sha256":"%s","state":%s,"version":%d}' % [
		floori(Time.get_unix_time_from_system()), _sum(_seen), data, VERSION]


## True if a text waits for `finish`.
func is_prepared() -> bool:
	return not _text.is_empty()


## The second part of a save: writes the text of `prepare` and examines it. The result is the
## result of `save`.
func finish(state: GameState) -> String:
	var text: String = _text
	var seen: Variant = _seen
	forget()
	var error: Error = DirAccess.make_dir_recursive_absolute(_folder)
	if error != OK:
		return "The game cannot create the save folder: %s." % error_string(error)
	# After a crash between the two renames, the newest save is still in the temporary file.
	if not _exists(FILE) and _read_state(TEMPORARY, state.catalog, state.item_catalog) != null:
		_rename(TEMPORARY, FILE)
	var is_good: bool = _exists(FILE) and (_is_last_file()
			or _read_state(FILE, state.catalog, state.item_catalog) != null)
	if is_good or (_exists(BACKUP) and _read_state(BACKUP, state.catalog, state.item_catalog) != null):
		error = _keep_old_version(FILE if is_good else BACKUP, state)
		if error != OK:
			return "The game cannot copy the old save: %s." % error_string(error)
	var problem: String = _write(TEMPORARY, text)
	if not problem.is_empty():
		return problem
	# The file has the same bytes as the text, so the store does not parse them two times.
	if FileAccess.get_file_as_bytes(_folder.path_join(TEMPORARY)) != text.to_utf8_buffer() \
			or not seen is Dictionary \
			or GameState.from_dict(_decode(seen), state.catalog, state.item_catalog, state.internet.plans) == null:
		return "The game cannot read the new save, so it keeps the old one."
	if _exists(FILE):
		error = _rename(FILE, BACKUP if is_good else BAD)
		if error != OK:
			return "The game cannot move the old save: %s." % error_string(error)
	error = _rename(TEMPORARY, FILE)
	if error != OK:
		return "The game cannot move the new save: %s." % error_string(error)
	_good_md5 = text.md5_text()
	return ""


## Drops a text that waits.
func forget() -> void:
	_text = ""
	_seen = null


## True if the newest save is the one that this store wrote, with no change since then.
func _is_last_file() -> bool:
	if _good_md5.is_empty() or FileAccess.get_md5(_folder.path_join(FILE)) != _good_md5:
		return false
	_version = VERSION
	return true


## The newest save that is good. Null if there is none.
func load_latest(parts: Catalog, shop: ItemCatalog = null) -> GameState:
	notice = ""
	var state: GameState = _load(parts, shop)
	if state != null and not state.load_notice.is_empty():
		notice = (notice + " " + state.load_notice).strip_edges()
	return state


## What a list shows about the newest good save, with no parts and no state: `hour`, `cash`,
## `pcs`, and `saved_at` as Unix time. With no good save, it is empty, and `notice` says why. A
## folder with no save gives an empty text.
func look() -> Dictionary:
	notice = ""
	var reason: String = ""
	for file: String in [FILE, TEMPORARY, BACKUP]:
		if not _exists(file):
			continue
		var values: Dictionary = _read_values(file)
		var hour: Variant = values.get("hour")
		var cash: Variant = values.get("cash")
		var machines: Variant = values.get("machines")
		if hour is int and hour >= 0 and (cash is float or cash is int) and machines is Array:
			if not reason.is_empty():
				notice = reason + " The backup is a little older."
			return {
				"hour": hour, "cash": float(cash), "pcs": (machines as Array).size(),
				"saved_at": _saved_at if _saved_at > 0 else int(FileAccess.get_modified_time(_folder.path_join(file))),
			}
		if reason.is_empty():
			reason = _fault
	notice = reason
	return {}


## True if the folder has a file of a save, a good one or not.
func has_files() -> bool:
	return _exists(FILE) or _exists(BACKUP) or _exists(TEMPORARY)


func _load(parts: Catalog, shop: ItemCatalog) -> GameState:
	var reason: String = "The newest save is missing."
	lost_part = ""
	if _exists(FILE):
		var state: GameState = _read_state(FILE, parts, shop)
		if state != null:
			return state
		reason = _fault
		# The save is good, and only a mod is absent. An older save in its place would lose the newer days.
		lost_part = _find_lost_part(_read_values(FILE), parts)
		if not lost_part.is_empty():
			notice = "The save has the part %s, which this game does not have. It is from a mod: put the mod back." % lost_part
			return null
	if _exists(TEMPORARY):
		var state: GameState = _read_state(TEMPORARY, parts, shop)
		if state != null:
			return state
	if _exists(BACKUP):
		var state: GameState = _read_state(BACKUP, parts, shop)
		if state != null:
			notice = reason + " The game loaded the backup, which is a little older."
			return state
	if _exists(FILE) or _exists(BACKUP):
		notice = reason + " There is no good backup, so a new game starts."
	return null


## The id of the first part of a save that no data file has, or an empty text.
static func _find_lost_part(values: Dictionary, parts: Catalog) -> String:
	var lists: Array = [values.get("inventory")]
	if values.get("machines") is Array:
		for machine: Variant in values["machines"]:
			if machine is Dictionary:
				lists.append(machine.get("parts"))
	for list: Variant in lists:
		if list is Array:
			for id: Variant in list:
				if id is String and parts.find(id) == null:
					return id
	return ""


## Copies a good save of an older version, one time for each version. `_read_state` read this
## file last.
func _keep_old_version(file: String, state: GameState) -> Error:
	if _version == VERSION:
		return OK
	var copy: String = OLD_BACKUP % _version
	if _exists(copy) and _read_state(copy, state.catalog, state.item_catalog) != null:
		return OK
	return DirAccess.copy_absolute(_folder.path_join(file), _folder.path_join(copy))


func _exists(file: String) -> bool:
	return FileAccess.file_exists(_folder.path_join(file))


func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(_folder.path_join(from), _folder.path_join(to))


func _write(file: String, text: String) -> String:
	var out: FileAccess = FileAccess.open(_folder.path_join(file), FileAccess.WRITE)
	if out == null:
		return "The game cannot write the save: %s." % error_string(FileAccess.get_open_error())
	var is_written: bool = out.store_string(text)
	out.close()
	return "" if is_written else "The game cannot write the save. The disk can be full."


## Null if the file is not a good save. `_fault` then says why.
func _read_state(file: String, parts: Catalog, shop: ItemCatalog) -> GameState:
	var values: Dictionary = _read_values(file)
	return null if values.is_empty() else GameState.from_dict(values, parts, shop, lines)


## The data of a file, in the form of the present version. It is empty if the file is damaged or
## from a newer version. `_fault` then says why.
func _read_values(file: String) -> Dictionary:
	_fault = "The newest save is damaged."
	var parser: JSON = JSON.new()
	# A text has no zero byte. A file with one is damaged, and the engine cannot read it.
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(_folder.path_join(file))
	if bytes.has(0) or parser.parse(bytes.get_string_from_utf8()) != OK:
		return {}
	if not parser.data is Dictionary:
		return {}
	var version: Variant = parser.data.get("version")
	if not version is float:
		return {}
	if version > VERSION:
		_fault = "The newest save is from a newer version of the game."
		return {}
	var data: Variant = parser.data.get("state")
	var sum: Variant = parser.data.get("sha256")
	if version < 1 or version != floorf(version) or not data is Dictionary \
			or not sum is String or sum != _sum(data):
		return {}
	var values: Dictionary = _decode(data)
	if version < 2:
		values["orders"] = []
		values["ledger"] = []
	if version < 3:
		values["items"] = []
		values["active"] = ItemCatalog.STANDARD_LOOKS.duplicate()
		values["mailbox"] = Mailbox.create(str(values.get("seed")).to_int()).to_dict()
		# The game then sends only the newest mail of the story that is due.
		values["story"] = 0
	if version < 4:
		values["repair"] = {}
		values["repair_day"] = 0
		values["repairs_done"] = 0
		# `GameState.from_dict` marks the goals that this save already reached.
	if version < 5:
		# `GameState.from_dict` gives the line that this save needs.
		values["internet"] = {}
	if version < 6:
		values["sites"] = []
		values["office_offered"] = false
		values["contracts"] = []
		values["next_offer"] = 0
		values["offer_count"] = 0
		values["staff"] = []
		values["left_count"] = 0
		for machine: Variant in values.get("machines", []):
			if machine is Dictionary:
				(machine as Dictionary).merge({"site": Site.GARAGE, "rack": 0, "slot": 0, "dead": ""})
		for run: Variant in values.get("runs", []):
			if run is Dictionary:
				(run as Dictionary)["machines"] = [(run as Dictionary).get("machine_id")]
				(run as Dictionary).erase("machine_id")
	# The first saves of version 7 are older than the offer of the hall.
	if not values.has("hall_offered"):
		values["hall_offered"] = false
	# They are also older than the server plans.
	for key: String in ["plans", "copy_orders"]:
		if not values.has(key):
			values[key] = []
	# And older than the API and the bank.
	for key: String in ["api", "bank"]:
		if not values.has(key):
			values[key] = {}
	_version = int(version)
	var time: Variant = parser.data.get("saved_at")
	_saved_at = int(time) if time is float and time > 0.0 else 0
	return values


func _sum(data: Variant) -> String:
	return JSON.stringify(data, "", true, true).sha256_text()


func _encode(value: Variant) -> Variant:
	if value is float:
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(8)
		bytes.encode_double(0, value)
		return {"f64": bytes.hex_encode(), "about": str(value)}
	if value is int and absi(value) > MAX_INTEGER:
		return {"i64": str(value)}
	if value is Array:
		return value.map(_encode)
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[key] = _encode(value[key])
		return result
	return value


func _decode(value: Variant) -> Variant:
	if value is float and value == floorf(value) and absf(value) <= MAX_INTEGER:
		return int(value)
	if value is Array:
		return value.map(_decode)
	if value is Dictionary:
		if value.size() == 2 and value.has("about") and _is_hex(value.get("f64")):
			return (value["f64"] as String).hex_decode().decode_double(0)
		if value.size() == 1 and value.get("i64") is String:
			return (value["i64"] as String).to_int()
		var result: Dictionary = {}
		for key: Variant in value:
			result[key] = _decode(value[key])
		return result
	return value


func _is_hex(value: Variant) -> bool:
	return value is String and value.length() == 16 and value.is_valid_hex_number()
