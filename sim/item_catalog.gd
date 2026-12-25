class_name ItemCatalog
extends RefCounted
## All items that the store sells. A bad item adds one line to `errors` and does not enter.

const FILE: String = "res://data/items.json"
const KINDS: Array[String] = [
	"scheme", "wallpaper", "cursor", "saver", "desk", "program", "joke", "garage",
]
## The values of `Equipment`. Only the kind `garage` has them.
const EQUIPMENT: Array[String] = ["room_cut", "machine_cut", "watts", "limit_w", "ports"]
## The looks that each player has from the start. The kinds in this list are the looks.
const STANDARD_LOOKS: Dictionary[String, String] = {
	"scheme": "scheme_slat", "wallpaper": "wall_shutter", "cursor": "cursor_arrow",
	"saver": "saver_none",
}
const SMALLEST_BUFF: float = 0.01
const LARGEST_BUFF: float = 0.03

static var _standard: ItemCatalog = null

var errors: PackedStringArray = PackedStringArray()

## A dictionary keeps the order in which the items came.
var _items: Dictionary[String, StoreItem] = {}


## The items of the game. The file is read one time.
static func standard() -> ItemCatalog:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> ItemCatalog:
	var catalog: ItemCatalog = ItemCatalog.new()
	catalog._read(json)
	return catalog


## Null if no item has this id.
func find(id: String) -> StoreItem:
	return _items.get(id)


func all() -> Array[StoreItem]:
	return _items.values()


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	if not parser.data is Array:
		errors.append("the file is not a list of items")
		return
	for entry: Variant in parser.data:
		if not entry is Dictionary:
			errors.append("an entry is not an item")
			continue
		var problem: String = _problem(entry)
		if problem.is_empty():
			_items[entry["id"]] = StoreItem.from_dict(entry)
		else:
			errors.append("item %s: %s" % [entry.get("id", "?"), problem])


## The first thing that is wrong, or an empty text.
func _problem(d: Dictionary) -> String:
	for key: String in ["id", "kind", "name"]:
		if not d.get(key) is String or d[key] == "":
			return "%s is absent or is not a text" % key
	if _items.has(d["id"]) or STANDARD_LOOKS.values().has(d["id"]):
		return "a second item has this id"
	if not KINDS.has(d["kind"]):
		return "unknown kind %s" % d["kind"]
	if not _is_number(d.get("price")) or d["price"] < 0.0:
		return "price is absent or is less than zero"
	var value: Variant = d.get("value", "")
	var amount: Variant = d.get("amount", 0.0)
	if not value is String or not _is_number(amount):
		return "value is not a text, or amount is not a number"
	var problem: String = _equipment_problem(d)
	if not problem.is_empty():
		return problem
	if value == "":
		return "" if amount == 0.0 else "it has an amount and no value"
	if not Buffs.VALUES.has(value):
		return "unknown value %s" % value
	if STANDARD_LOOKS.has(d["kind"]):
		return "a look has no buff"
	if d["kind"] == "garage":
		return "garage equipment has no buff"
	if absf(amount) < SMALLEST_BUFF or absf(amount) > LARGEST_BUFF:
		return "a buff is 1 to 3 percent"
	return ""


func _equipment_problem(d: Dictionary) -> String:
	for key: String in EQUIPMENT:
		if not d.has(key):
			continue
		if d["kind"] != "garage":
			return "only garage equipment has %s" % key
		if not _is_number(d[key]) or d[key] < 0.0 or (key.ends_with("_cut") and d[key] >= 1.0):
			return "%s is not possible" % key
		if key == "ports" and d[key] != floorf(d[key]):
			return "ports is not a whole number"
	if d["kind"] == "garage" and not ["room_cut", "machine_cut", "limit_w", "ports"].any(
			func(key: String) -> bool: return d.get(key, 0.0) > 0.0):
		return "garage equipment must have an effect"
	return ""


func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)
