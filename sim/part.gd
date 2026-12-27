class_name Part
extends RefCounted
## One part from a data file. `Catalog` checks the values.

var id: String
var type: String
## The name and the maker that the player reads. `PartNames` can give them invented words.
var name: String:
	get:
		return PartNames.of_part(real_name)
	set(value):
		real_name = value
var maker: String:
	get:
		return PartNames.of_maker(real_maker)
	set(value):
		real_maker = value
## The words of the data file. A rule that looks for a word in a name reads these.
var real_name: String
var real_maker: String
## The launch date as `YYYY-MM-DD`, so the order of the text is the order of time.
var launch: String
var source: String
## The price in the shop today, and the price in the data file. `PriceCurve` moves the first one.
var price: float
var base_price: float
var watts: float
var specs: Dictionary
## The id of the same part when it is new. It is `id` for a part that is new.
var origin_id: String = ""
## The values of a used part: its hours before the sale, its share of the new price, and if it dies soon. See `UsedPart`.
var used_hours: float = 0.0
var used_share: float = 1.0
var is_bad: bool = false
## True for a part of the first PC. The shop shows it first to a new player.
var is_starter: bool = false
## True for a part with the mark `server` in its data. `is_server` tells the full answer.
var is_marked_server: bool = false


## A field that is absent becomes an empty text or zero.
static func from_dict(d: Dictionary) -> Part:
	var part: Part = Part.new()
	part.id = _to_text(d.get("id"))
	part.origin_id = part.id
	part.type = _to_text(d.get("type"))
	part.name = _to_text(d.get("name"))
	part.maker = _to_text(d.get("maker"))
	part.launch = _to_text(d.get("launch"))
	part.source = _to_text(d.get("source"))
	part.price = _to_number(d.get("price"))
	part.base_price = part.price
	part.watts = _to_number(d.get("watts"))
	part.is_starter = d.get("starter") == true
	part.is_marked_server = d.get("server") == true
	var new_specs: Variant = d.get("specs")
	if new_specs is Dictionary:
		part.specs = (new_specs as Dictionary).duplicate(true)
	return part


## The same part with a different id.
func copy(new_id: String) -> Part:
	var part: Part = Part.new()
	for field: String in [
			"type", "real_name", "real_maker", "launch", "source", "price", "base_price", "watts", "is_starter",
			"is_marked_server"]:
		part.set(field, get(field))
	part.id = new_id
	part.origin_id = new_id
	part.specs = specs.duplicate(true)
	return part


func is_used() -> bool:
	return origin_id != id


## True for a case that goes in a rack. A case with no kind is a tower.
func is_rack() -> bool:
	return type == "case" and text("kind") in ["rack", "server"]


## True for a part that only the data center can use: a server case, a card with no fan of
## its own, or a part with the mark.
func is_server() -> bool:
	match type:
		"case":
			return text("kind") == "server"
		"gpu":
			return is_marked_server or num("fans") <= 0.0
	return is_marked_server


## True from the launch date on. `date` has the form `YYYY-MM-DD`.
func is_on_sale(date: String) -> bool:
	return launch <= date


## Zero if the spec is absent or is not a number.
func num(key: String) -> float:
	return _to_number(specs.get(key))


## An empty text if the spec is absent or is not a text.
func text(key: String) -> String:
	return _to_text(specs.get(key))


static func _to_number(value: Variant) -> float:
	return float(value) if value is int or value is float else 0.0


static func _to_text(value: Variant) -> String:
	return value if value is String else ""
