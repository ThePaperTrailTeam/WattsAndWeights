class_name ResearchBook
extends RefCounted
## The steps of the research from `data/research.json`. Each branch has its steps in the order of the file.

const FILE: String = "res://data/research.json"
## The branches in the order of the screen, with a name and a sentence for the player.
const BRANCHES: Dictionary[String, Array] = {
	"training": ["Training", "Larger models on the same cards, and shorter runs."],
	"serving": ["Serving", "More users for each PC."],
	"data": ["Data", "Better text, and fewer letters from a court."],
	"models": ["Models", "New builds for a model, and better ones."],
	"machines": ["Machines", "Cooler rooms, a smaller bill, and a faster network."],
}
const TEXTS: Array[String] = ["id", "name", "about", "branch"]
## The rules that a step can open. `Lab.has` asks for them.
const OPENS: Array[String] = ["", "copies", "red_team", "experts", "tuning", "thinking"]


class Step:
	var id: String
	var branch: String
	var name: String
	var about: String
	var cost: float
	## The company must have this place, or the text is empty.
	var place: String
	var opens: String
	## Factors by the keys of `GameState.EFFECTS`.
	var effects: Dictionary[String, float] = {}


## Why an entry of the file is not in the list.
var errors: PackedStringArray = PackedStringArray()

var _steps: Array[Step] = []
static var _standard: ResearchBook = null


static func standard() -> ResearchBook:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> ResearchBook:
	var book: ResearchBook = ResearchBook.new()
	book._read(json)
	return book


func all() -> Array[Step]:
	return _steps.duplicate()


## Null if no step has this id.
func find(id: String) -> Step:
	for step: Step in _steps:
		if step.id == id:
			return step
	return null


func of_branch(branch: String) -> Array[Step]:
	return _steps.filter(func(step: Step) -> bool: return step.branch == branch)


## The step that comes before this one in its branch, or null.
func before(step: Step) -> Step:
	var branch: Array[Step] = of_branch(step.branch)
	var index: int = branch.find(step)
	return branch[index - 1] if index > 0 else null


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	if not parser.data is Array:
		errors.append("the file is not a list of steps")
		return
	for entry: Variant in parser.data:
		var problem: String = _problem(entry) if entry is Dictionary else "it is not a step"
		if problem.is_empty():
			_steps.append(_step(entry))
		else:
			errors.append("step %s: %s" % [entry.get("id", "?") if entry is Dictionary else "?", problem])


## The first thing that is wrong, or an empty text.
func _problem(d: Dictionary) -> String:
	for key: String in TEXTS:
		if not d.get(key) is String or d[key] == "":
			return "%s is absent or is not a text" % key
	if not BRANCHES.has(d["branch"]):
		return "there is no branch %s" % d["branch"]
	if not (d.get("cost") is float or d.get("cost") is int) or not is_finite(d["cost"]) or d["cost"] <= 0.0:
		return "cost is absent or is not possible"
	var place: Variant = d.get("place", "")
	if not place is String or not (place == "" or Site.LATER.has(place)):
		return "there is no such place"
	if not d.get("opens", "") is String or not OPENS.has(d.get("opens", "")):
		return "no rule has the name %s" % d.get("opens")
	var effects: Variant = d.get("effects", {})
	if not effects is Dictionary:
		return "effects is not a list of factors"
	for key: Variant in effects:
		var value: Variant = effects[key]
		if not key is String or not GameState.EFFECTS.has(key):
			return "no effect has the key %s" % key
		if not (value is float or value is int) or not (value >= 0.5 and value <= 2.0):
			return "the factor of %s is not from 0.5 to 2" % key
	return "another step has this id" if find(d["id"]) != null else ""


static func _step(d: Dictionary) -> Step:
	var made: Step = Step.new()
	for key: String in TEXTS:
		made.set(key, d[key])
	made.cost = d["cost"]
	made.place = d.get("place", "")
	made.opens = d.get("opens", "")
	var effects: Dictionary = d.get("effects", {})
	for key: String in effects:
		made.effects[key] = effects[key]
	return made
