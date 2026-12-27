class_name UsedBook
extends RefCounted
## The sellers of used parts from `data/used.json`.

const FILE: String = "res://data/used.json"


class Seller:
	var id: String
	var name: String
	var about: String
	## The types that this person sells. An empty list is all of them.
	var types: Array[String] = []
	## The least and the most share of the new price.
	var share: Vector2
	## The least and the most share of the time since the launch in which the part was on.
	var wear: Vector2
	## The chance that the part dies soon.
	var bad: float
	## The days in which the seller takes the part back, or 0.
	var return_days: int
	var adverts: Array[String] = []


## Why an entry of the file is not in the list.
var errors: PackedStringArray = PackedStringArray()
var sellers: Array[Seller] = []

static var _standard: UsedBook = null


static func standard() -> UsedBook:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> UsedBook:
	var book: UsedBook = UsedBook.new()
	var data: Variant = JSON.parse_string(json)
	if not data is Array:
		book.errors.append("the file is not a list of sellers")
		return book
	for entry: Variant in data:
		var one: Seller = _seller(entry) if entry is Dictionary else null
		if one == null or book.find(one.id) != null:
			book.errors.append("seller %s has a bad value" % [entry.get("id", "?") if entry is Dictionary else "?"])
		else:
			book.sellers.append(one)
	return book


## Null if no seller has this id.
func find(id: String) -> Seller:
	for one: Seller in sellers:
		if one.id == id:
			return one
	return null


## Null if a value is absent or wrong.
static func _seller(d: Dictionary) -> Seller:
	var read: SaveReader = SaveReader.new()
	var one: Seller = Seller.new()
	one.id = read.text(d, "id")
	one.name = read.text(d, "name")
	one.about = read.text(d, "about")
	one.types = read.texts(d, "types")
	one.adverts = read.texts(d, "adverts")
	one.share = _pair(d.get("share"), read)
	one.wear = _pair(d.get("wear"), read)
	one.bad = read.number(d, "bad", 0.0, 1.0)
	one.return_days = read.integer(d, "return_days", 0, 60)
	var are_types: bool = one.types.all(func(type: String) -> bool: return UsedShop.TYPES.has(type))
	return one if read.ok and are_types and not one.id.is_empty() and not one.name.is_empty() and not one.adverts.is_empty() else null


## Two numbers from 0 to 1, with the smaller one first.
static func _pair(value: Variant, read: SaveReader) -> Vector2:
	if not value is Array or value.size() != 2:
		read.ok = false
		return Vector2.ZERO
	var low: float = read.number({"value": value[0]}, "value", 0.0, 1.0)
	return Vector2(low, read.number({"value": value[1]}, "value", low, 1.0))
