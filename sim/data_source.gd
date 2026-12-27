class_name DataSource
extends RefCounted
## One place where the text of a training run comes from. `data/sources.json` has all of them. The open web crawl is
## the usual one: a run with only this source has the quality of `ModelMath` with no change.

const FILE: String = "res://data/sources.json"
const USUAL: String = "web"
## The lowest and the highest value of each number.
const LIMITS: Dictionary[String, Array] = {
	"price": [0.0, 10000.0], "quality": [0.1, 5.0], "risk": [0.0, 10.0], "most": [0.0, 1e6],
}

var id: String
var name: String
var about: String
## Dollars for each billion tokens.
var price: float
## The data quality of `ModelMath.loss`. Half of the text with the quality 2 is as good as all of it with 1.
var quality: float
## How often a lawyer finds something in it. 0 is never.
var risk: float
## The billion tokens that exist, or 0 for no limit.
var most: float
## The points that a model of only this text has above or below its mean, by the id of the score.
var scores: Dictionary[String, float] = {}

static var _all: Array[DataSource] = []


## In the order of the file, which is read one time.
static func all() -> Array[DataSource]:
	if _all.is_empty():
		_all = from_text(FileAccess.get_file_as_string(FILE))
	return _all


## Null if no source has this id.
static func find(source_id: String) -> DataSource:
	for source: DataSource in all():
		if source.id == source_id:
			return source
	return null


## A bad source gives an error in the log, and it does not enter.
static func from_text(json: String) -> Array[DataSource]:
	var found: Array[DataSource] = []
	var data: Variant = JSON.parse_string(json)
	for entry: Variant in (data as Array if data is Array else []):
		var problem: String = _problem(entry)
		if problem.is_empty():
			found.append(_source(entry))
		else:
			push_error("a data source is not correct: %s" % problem)
	return found


static func _problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return "it is not a source"
	for key: String in ["id", "name", "about"]:
		if not entry.get(key) is String or entry[key] == "":
			return "%s is absent or is not a text" % key
	for key: String in LIMITS:
		var value: Variant = entry.get(key)
		if not (value is float or value is int) or value < LIMITS[key][0] or value > LIMITS[key][1]:
			return "%s of %s is absent or is not possible" % [key, entry["id"]]
	var points: Variant = entry.get("scores")
	if not points is Dictionary or points.size() != 4:
		return "%s does not have four scores" % entry["id"]
	for score: Variant in points:
		if not Scores.LEARNED.has(score) or absf(float(points[score])) > 50.0:
			return "a score of %s is not possible" % entry["id"]
	return ""


static func _source(entry: Dictionary) -> DataSource:
	var made: DataSource = DataSource.new()
	for key: String in ["id", "name", "about", "price", "quality", "risk", "most"]:
		made.set(key, entry[key])
	for score: String in entry["scores"]:
		made.scores[score] = float(entry["scores"][score])
	return made
