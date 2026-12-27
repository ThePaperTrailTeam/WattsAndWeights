class_name UsedPart
extends RefCounted
## A used part has all of its history in its id, so a save, an order, and a PC need nothing more than the id:
## `used:<the id of the new part>:<percent of the new price>:<hours>:<number>:<1 if it dies soon>`.
## `Catalog.find` makes the part from the id. All functions are static.

const START: String = "used:"
const MOST_HOURS: int = 60000


static func make_id(part_id: String, percent: int, hours: int, number: int, is_bad: bool) -> String:
	return "%s%s:%d:%d:%d:%d" % [START, part_id, percent, hours, number, int(is_bad)]


## Null if the id is not the id of a used part of this catalog.
static func from_id(id: String, catalog: Catalog) -> Part:
	var words: PackedStringArray = id.split(":")
	if words.size() != 6 or not id.begins_with(START):
		return null
	for index: int in range(2, 6):
		if not words[index].is_valid_int() or words[index].to_int() < 0:
			return null
	var percent: int = words[2].to_int()
	var hours: int = words[3].to_int()
	if percent < 1 or percent > 99 or hours > MOST_HOURS or words[5].to_int() > 1 \
			or make_id(words[1], percent, hours, words[4].to_int(), words[5] == "1") != id:
		return null
	var origin: Part = catalog.find(words[1])
	if origin == null or origin.is_used():
		return null
	var part: Part = origin.copy(id)
	part.name = "%s (used)" % origin.name
	part.origin_id = origin.id
	part.is_starter = false
	part.used_hours = hours
	part.used_share = percent / 100.0
	part.is_bad = words[5] == "1"
	part.base_price = maxf(roundf(origin.base_price * part.used_share), 1.0)
	set_price(part, origin)
	return part


## A used part follows the price of the new one.
static func set_price(part: Part, origin: Part) -> void:
	part.price = maxf(roundf(origin.price * part.used_share), 1.0)
