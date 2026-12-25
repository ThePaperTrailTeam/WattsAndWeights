class_name LineCatalog
extends RefCounted
## All internet lines that the garage can have: some plans, and one second line. A bad line adds
## one text to `errors` and does not enter.

const FILE: String = "res://data/internet.json"

static var _standard: LineCatalog = null

var errors: PackedStringArray = PackedStringArray()

var _plans: Array[LinePlan] = []
var _second: LinePlan = null


## The lines of the game. The file is read one time.
static func standard() -> LineCatalog:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> LineCatalog:
	var catalog: LineCatalog = LineCatalog.new()
	catalog._read(json)
	return catalog


## The plans, in the order of the file.
func all() -> Array[LinePlan]:
	return _plans.duplicate()


## The line that each garage has at the start.
func first() -> LinePlan:
	return _plans[0]


func second() -> LinePlan:
	return _second


## Null if no plan has this id.
func find(id: String) -> LinePlan:
	for plan: LinePlan in _plans:
		if plan.id == id:
			return plan
	return null


## The smallest plan that carries this many users, or the largest plan if none does.
func smallest_for(users: float) -> LinePlan:
	var best: LinePlan = first()
	for plan: LinePlan in _plans:
		if best.users() < users:
			if plan.users() > best.users():
				best = plan
		elif plan.users() >= users and plan.users() < best.users():
			best = plan
	return best


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	if not parser.data is Array:
		errors.append("the file is not a list of lines")
		return
	for entry: Variant in parser.data:
		if not entry is Dictionary:
			errors.append("an entry is not a line")
			continue
		var problem: String = _problem(entry)
		if not problem.is_empty():
			errors.append("line %s: %s" % [entry.get("id", "?"), problem])
		elif entry.get("is_second", false):
			_second = LinePlan.from_dict(entry)
		else:
			_plans.append(LinePlan.from_dict(entry))
	if _plans.is_empty() or _second == null:
		errors.append("the file needs one plan or more, and one second line")


## The first thing that is wrong, or an empty text.
func _problem(d: Dictionary) -> String:
	for key: String in ["id", "provider", "name"]:
		if not d.get(key) is String or d[key] == "":
			return "%s is absent or is not a text" % key
	for key: String in ["mbit", "fee", "install"]:
		if not _is_number(d.get(key)) or d[key] < 0.0:
			return "%s is absent or is not possible" % key
	if d["mbit"] == 0.0:
		return "it carries no user"
	for key: String in ["outage_days", "outage_low", "outage_high"]:
		var value: Variant = d.get(key, 0)
		if not _is_number(value) or value < 0.0 or value != floorf(value):
			return "%s is not possible" % key
	# An outage is shorter than a day, so it always ends in the days that it belongs to.
	if d.get("outage_days", 0) > 0 and (d.get("outage_low", 0) < 1 \
			or d.get("outage_high", 0) < d["outage_low"] or d["outage_high"] > 23):
		return "the hours of an outage are not possible"
	if not d.get("is_second", false) is bool:
		return "is_second is not true or false"
	if find(d["id"]) != null or (_second != null and (_second.id == d["id"] or d.get("is_second", false))):
		return "a second line has this id, or there are two second lines"
	return ""


func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)
