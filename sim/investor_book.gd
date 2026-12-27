class_name InvestorBook
extends RefCounted
## The people and the funds that want a part of the company, from `data/investors.json`. They write in this order.

const FILE: String = "res://data/investors.json"
## What an investor can ask for.
const GOALS: Array[String] = ["profit", "quality", "trust"]
## Who gets a letter: a company with profit, or one with less than no cash. An owner of the story writes no offer.
const WRITES: Array[String] = ["profit", "rescue", "story"]


class Investor:
	var id: String
	var name: String
	var about: String
	## The place that the company needs, and the profit of one day.
	var place: String
	var least_profit: float
	## The part of the company that they want, from 0 to 1.
	var share: float
	## They pay for the company this many times its worth.
	var times: float
	## One of `GOALS`. The company has `days` to reach `factor` times the value at the signature.
	var goal: String
	var factor: float
	var days: int
	## What the company gets from them while they own a part of it: a key of `GameState.EFFECTS`, and its factor.
	var effect: String
	var by: float
	var gives: String
	## One of `WRITES`.
	var writes: String


## Why an entry of the file is not in the list.
var errors: PackedStringArray = PackedStringArray()
var investors: Array[Investor] = []

static var _standard: InvestorBook = null


static func standard() -> InvestorBook:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> InvestorBook:
	var book: InvestorBook = InvestorBook.new()
	var data: Variant = JSON.parse_string(json)
	if not data is Array:
		book.errors.append("the file is not a list of investors")
		return book
	for entry: Variant in data:
		var one: Investor = _investor(entry) if entry is Dictionary else null
		if one == null or book.find(one.id) != null:
			book.errors.append("investor %s has a bad value" % [entry.get("id", "?") if entry is Dictionary else "?"])
		else:
			book.investors.append(one)
	return book


## Null if no investor has this id.
func find(id: String) -> Investor:
	for one: Investor in investors:
		if one.id == id:
			return one
	return null


## Null if a value is absent or wrong.
static func _investor(d: Dictionary) -> Investor:
	var read: SaveReader = SaveReader.new()
	var one: Investor = Investor.new()
	one.id = read.text(d, "id")
	one.name = read.text(d, "name")
	one.about = read.text(d, "about")
	one.place = read.text(d, "place")
	one.least_profit = read.number(d, "least_profit", 1.0, GameState.MAX_MONEY)
	one.share = read.number(d, "share", 0.01, 0.5)
	one.times = read.number(d, "times", 0.1, 10.0)
	one.goal = read.text(d, "goal")
	one.factor = read.number(d, "factor", 1.0, 10.0)
	one.days = read.integer(d, "days", 30, 1000)
	one.effect = read.text(d, "effect")
	one.by = read.number(d, "by", 0.5, 2.0)
	one.gives = read.text(d, "gives")
	one.writes = read.text(d, "writes")
	var is_known: bool = SiteKind.of(one.place) != null and GOALS.has(one.goal) and WRITES.has(one.writes) and GameState.EFFECTS.has(one.effect)
	return one if read.ok and is_known and not one.id.is_empty() and not one.name.is_empty() else null
