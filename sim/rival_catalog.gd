class_name RivalCatalog
extends RefCounted
## The companies of `data/rivals.json`. A bad company adds one text to `errors` and does not enter.


class Company:
	var id: String
	var name: String
	## The name of its models. A number comes after it.
	var model: String
	var leader: String
	var about: String
	## The money and the speed of its cards on the first day.
	var cash: float
	var tflops: float
	## The part of its room for users that it can sell.
	var sales: float
	## The part of its money that it puts into cards. Above 1, it buys on credit.
	var risk: float
	## Its price as a part of the fair one.
	var price: float
	## The points that it adds when it speaks about the quality of its model.
	var boast: float
	## The weeks of a training run.
	var weeks: int
	## It gives its models away.
	var is_open: bool
	## It never runs away from the player, and it never goes bankrupt.
	var is_friend: bool
	## What a partnership gives: the key of `GameState.EFFECTS`, its factor, and a sentence for the player.
	var gift_key: String
	var gift: float
	var gift_text: String
	## The company talks only to a player with this fame and this trust.
	var needs_fame: float
	var needs_trust: float


const FILE: String = "res://data/rivals.json"
const TEXTS: Array[String] = ["id", "name", "model", "leader", "about"]
## The lowest and the highest value of each number.
const LIMITS: Dictionary[String, Array] = {
	"cash": [0.0, 1e9], "tflops": [0.01, 1e6], "sales": [0.0, 1.0], "risk": [0.0, 2.0],
	"price": [0.1, 5.0], "boast": [0.0, 100.0], "weeks": [1.0, 52.0],
}

static var _standard: RivalCatalog = null

var errors: PackedStringArray = PackedStringArray()

var _companies: Array[Company] = []


## The companies of the game. The file is read one time.
static func standard() -> RivalCatalog:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> RivalCatalog:
	var catalog: RivalCatalog = RivalCatalog.new()
	catalog._read(json)
	return catalog


## In the order of the file.
func all() -> Array[Company]:
	return _companies.duplicate()


## Null if no company has this id.
func find(id: String) -> Company:
	for company: Company in _companies:
		if company.id == id:
			return company
	return null


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	if not parser.data is Array:
		errors.append("the file is not a list of companies")
		return
	for entry: Variant in parser.data:
		var problem: String = _problem(entry) if entry is Dictionary else "it is not a company"
		if problem.is_empty():
			_companies.append(_company(entry))
		else:
			errors.append("company %s: %s" % [entry.get("id", "?") if entry is Dictionary else "?", problem])


## The first thing that is wrong, or an empty text.
func _problem(d: Dictionary) -> String:
	for key: String in TEXTS:
		if not d.get(key) is String or d[key] == "":
			return "%s is absent or is not a text" % key
	for key: String in LIMITS:
		var value: Variant = d.get(key)
		if not (value is float or value is int) or not is_finite(value) or value < LIMITS[key][0] or value > LIMITS[key][1]:
			return "%s is absent or is not possible" % key
	for key: String in ["is_open", "is_friend"]:
		if not d.get(key) is bool:
			return "%s is not true or false" % key
	var partner: Variant = d.get("partner")
	if not partner is Dictionary or not GameState.EFFECTS.has(str(partner.get("key"))) or not partner.get("text") is String:
		return "partner is absent or has no effect"
	for key: String in ["factor", "fame", "trust"]:
		if not (partner.get(key) is float or partner.get(key) is int) or partner[key] < 0.0 or partner[key] > 100.0:
			return "%s of the partner is not possible" % key
	return "another company has this id" if find(d["id"]) != null else ""


static func _company(d: Dictionary) -> Company:
	var made: Company = Company.new()
	for key: String in TEXTS:
		made.set(key, d[key])
	for key: String in LIMITS:
		made.set(key, d[key])
	made.is_open = d["is_open"]
	made.is_friend = d["is_friend"]
	var partner: Dictionary = d["partner"]
	made.gift_key = partner["key"]
	made.gift = partner["factor"]
	made.gift_text = partner["text"]
	made.needs_fame = partner["fame"]
	made.needs_trust = partner["trust"]
	return made
