class_name Catalog
extends RefCounted
## All parts. A bad part adds one line to `errors` and does not enter the catalog.

enum Kind { TEXT, TEXTS, POSITIVE, ZERO_OR_MORE, SHARE }

const TEXT_FIELDS: Array[String] = ["id", "type", "name", "maker", "launch", "source"]
const NUMBER_FIELDS: Array[String] = ["price", "watts"]
const SPECS: Dictionary = {
	"case": {
		"forms": Kind.TEXTS, "gpu_max_mm": Kind.POSITIVE, "cooler_max_mm": Kind.POSITIVE,
	},
	"motherboard": {
		"socket": Kind.TEXT, "ddr": Kind.POSITIVE, "form": Kind.TEXT,
		"pcie_slots": Kind.POSITIVE, "memory_slots": Kind.POSITIVE,
	},
	"cpu": {"socket": Kind.TEXT, "cores": Kind.POSITIVE},
	"cooler": {"sockets": Kind.TEXTS, "height_mm": Kind.POSITIVE},
	"memory": {"ddr": Kind.POSITIVE, "size_gb": Kind.POSITIVE, "sticks": Kind.POSITIVE},
	"storage": {"size_gb": Kind.POSITIVE},
	"gpu": {
		"vram_gb": Kind.POSITIVE, "tflops": Kind.POSITIVE, "bandwidth_gbs": Kind.POSITIVE,
		"length_mm": Kind.POSITIVE, "slots": Kind.POSITIVE, "efficiency": Kind.SHARE,
		"fans": Kind.ZERO_OR_MORE,
	},
	"psu": {"capacity_w": Kind.POSITIVE},
}
## The kinds of a case. A case with no kind is a tower.
const CASE_KINDS: Array[String] = ["tower", "rack", "server"]
## The specs that a rack case has, and a tower does not need. `depth_mm` is the size from
## the front to the rear, `card_slots` the places for cards at the rear, and
## `drive_places` the places for 2.5-inch drives. `front_fans` is the places for fans of
## 120 mm in the front, and `front_bays` the places for 5.25-inch devices.
const RACK_SPECS: Dictionary = {
	"rack_units": Kind.POSITIVE, "depth_mm": Kind.POSITIVE, "card_slots": Kind.POSITIVE,
	"drive_places": Kind.POSITIVE, "front_fans": Kind.POSITIVE, "front_bays": Kind.ZERO_OR_MORE,
}
## The specs that a server case has, and a rack case does not need. `supply_places` is the
## number of power supplies that it holds. A server case can have no place for a drive.
const SERVER_SPECS: Dictionary = {"supply_places": Kind.POSITIVE, "drive_places": Kind.ZERO_OR_MORE}

var errors: PackedStringArray = PackedStringArray()
## The day and the effects that the prices are for. `PriceCurve` writes it.
var priced_for: String = ""

## A dictionary keeps the order in which the parts came.
var _parts: Dictionary[String, Part] = {}
## The used parts that somebody asked for, by the id. No list of the shop has them.
var _used: Dictionary[String, Part] = {}


static func from_text(json: String) -> Catalog:
	var catalog: Catalog = Catalog.new()
	catalog._read(json, "")
	return catalog


## Reads each JSON file in one folder, in the order of the file names.
static func load_dir(path: String) -> Catalog:
	var catalog: Catalog = Catalog.new()
	var count: int = 0
	var files: PackedStringArray = PackedStringArray()
	if DirAccess.dir_exists_absolute(path):
		files = DirAccess.get_files_at(path)
	files.sort()
	for file: String in files:
		if file.ends_with(".json"):
			count += 1
			catalog._read(FileAccess.get_file_as_string(path.path_join(file)), file + ": ")
	if count == 0:
		catalog.errors.append("%s: no part file" % path)
	return catalog


func add(part: Part) -> void:
	_add(part, "")


## Null if no part has this id. The id of a used part makes that part.
func find(id: String) -> Part:
	var part: Part = _parts.get(id)
	if part != null or not id.begins_with(UsedPart.START):
		return part
	if not _used.has(id):
		part = UsedPart.from_id(id, self)
		if part == null:
			return null
		_used[id] = part
	return _used[id]


## The used parts that are known now.
func used() -> Array[Part]:
	return _used.values()


## The parts of a type, with no server part. The garage has no rack, so rack cases are in
## the result only if the caller asks for them.
func of_type(type: String, with_rack: bool = false) -> Array[Part]:
	var found: Array[Part] = []
	for part: Part in _parts.values():
		if part.type == type and not part.is_server() and (with_rack or not part.is_rack()):
			found.append(part)
	return found


## All parts, in the order in which they came.
func all() -> Array[Part]:
	return _parts.values()


## The parts of a type for the data center: all of them, with the server parts.
func for_hall(type: String) -> Array[Part]:
	var found: Array[Part] = []
	for part: Part in _parts.values():
		if part.type == type:
			found.append(part)
	return found


## `place` starts each error, so that a person can find the file.
func _read(json: String, place: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("%sline %d: %s" % [
			place, parser.get_error_line(), parser.get_error_message(),
		])
		return
	if not parser.data is Array:
		errors.append(place + "the file is not a list of parts")
		return
	for entry: Variant in parser.data:
		if not entry is Dictionary:
			errors.append(place + "an entry is not a part")
			continue
		var problem: String = _field_problem(entry)
		if problem.is_empty():
			_add(Part.from_dict(entry), place)
		else:
			errors.append("%spart %s: %s" % [place, entry.get("id", "?"), problem])


func _add(part: Part, place: String) -> void:
	var problem: String = _value_problem(part)
	if problem.is_empty():
		_parts[part.id] = part
		priced_for = ""
	else:
		errors.append("%spart %s: %s" % [place, part.id, problem])


## `Part.from_dict` hides an absent field, so this check runs before it.
func _field_problem(d: Dictionary) -> String:
	for key: String in TEXT_FIELDS:
		if not d.get(key) is String:
			return "%s is absent or is not a text" % key
	for key: String in NUMBER_FIELDS:
		if not (d.get(key) is float or d.get(key) is int):
			return "%s is absent or is not a number" % key
	for key: String in ["starter", "server"]:
		if not d.get(key, false) is bool:
			return "%s is not true or false" % key
	if not d.get("specs") is Dictionary:
		return "specs is absent or is not an object"
	return ""


## The first thing that is wrong, or an empty text.
func _value_problem(part: Part) -> String:
	if part.id.is_empty() or part.name.is_empty() or part.maker.is_empty():
		return "id, name, or maker is empty"
	if _parts.has(part.id):
		return "a second part has this id"
	if not SPECS.has(part.type):
		return "unknown type %s" % part.type
	if not _is_date(part.launch):
		return "launch %s is not a date such as 2020-01-31" % part.launch
	if not part.source.begins_with("https://"):
		return "source is not an https address"
	for value: float in [part.price, part.watts]:
		if not is_finite(value) or value < 0.0:
			return "price or watts is less than zero or is not finite"
	var wanted: Dictionary = SPECS[part.type]
	if part.type == "case" and part.specs.has("kind"):
		if not CASE_KINDS.has(part.text("kind")):
			return "kind is not %s" % " or ".join(PackedStringArray(CASE_KINDS))
		if part.is_rack():
			wanted = wanted.merged(RACK_SPECS)
		if part.is_server():
			wanted = wanted.merged(SERVER_SPECS, true)
	for key: String in wanted:
		if not _fits(part.specs.get(key), wanted[key]):
			return "spec %s is absent or not possible" % key
	return ""


func _is_date(date: String) -> bool:
	var pattern: RegEx = RegEx.create_from_string(
			"^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])$")
	return pattern.search(date) != null


func _fits(value: Variant, kind: Kind) -> bool:
	match kind:
		Kind.TEXT:
			return value is String and value != ""
		Kind.TEXTS:
			return value is Array and not value.is_empty() and value.all(
					func(item: Variant) -> bool: return item is String and item != "")
	if not (value is int or value is float) or not is_finite(value):
		return false
	match kind:
		Kind.ZERO_OR_MORE:
			return value >= 0
		Kind.SHARE:
			return value > 0 and value <= 1
	return value > 0
