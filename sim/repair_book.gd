class_name RepairBook
extends RefCounted
## The repairs that the customers bring. The seed of the game selects them, as in `NewsFeed`:
## the same seed always gives the same repairs on the same days. A bad entry adds one line to
## `errors` and does not enter.

const FILE: String = "res://data/repairs.json"
## A new offer comes each time after this number of days, and it stays until the next one.
const DAYS: int = 5

static var _standard: RepairBook = null

var errors: PackedStringArray = PackedStringArray()

var _jobs: Array[RepairJob] = []
## The order of the round that `offer` read last, and the seed and the number of this round.
var _order: Array[RepairJob] = []
var _order_seed: int = 0
var _order_round: int = -1


## The repairs of the game. The file is read one time.
static func standard() -> RepairBook:
	if _standard == null:
		_standard = from_text(FileAccess.get_file_as_string(FILE))
	return _standard


static func from_text(json: String) -> RepairBook:
	var book: RepairBook = RepairBook.new()
	book._read(json)
	return book


## Null if no repair has this id.
func find(id: String) -> RepairJob:
	for job: RepairJob in _jobs:
		if job.id == id:
			return job
	return null


func all() -> Array[RepairJob]:
	return _jobs.duplicate()


## The first day of the offer that is there on this day, or 0 if there is none yet. The first day
## of the game is day 0, as in `Ledger`.
static func start_day(day: int) -> int:
	return maxi(day, 0) / DAYS * DAYS


## The repair of this day, or null before the first one. No repair comes two times before all of
## the others came.
func offer(seed_value: int, day: int) -> RepairJob:
	var number: int = start_day(day) / DAYS - 1
	if number < 0 or _jobs.is_empty():
		return null
	var turn: int = number / _jobs.size()
	if turn != _order_round or seed_value != _order_seed:
		_order = _shuffled(seed_value, turn)
		# The last repair of a round does not come again at once.
		if turn > 0 and _order.size() > 2 and _order[0] == _shuffled(seed_value, turn - 1)[-1]:
			_order[0] = _order[1]
			_order[1] = _shuffled(seed_value, turn - 1)[-1]
		_order_seed = seed_value
		_order_round = turn
	return _order[number % _jobs.size()]


func _shuffled(seed_value: int, turn: int) -> Array[RepairJob]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("repairs %d %d" % [seed_value, turn])
	var left: Array[RepairJob] = _jobs.duplicate()
	var order: Array[RepairJob] = []
	while not left.is_empty():
		order.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return order


func _read(json: String) -> void:
	var parser: JSON = JSON.new()
	if parser.parse(json) != OK:
		errors.append("line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return
	if not parser.data is Array:
		errors.append("the file is not a list of repairs")
		return
	for entry: Variant in parser.data:
		if not entry is Dictionary:
			errors.append("an entry is not a repair")
			continue
		var fault: String = problem(entry)
		if fault.is_empty() and find(entry["id"]) != null:
			fault = "a second repair has this id"
		if fault.is_empty():
			_jobs.append(RepairJob.from_dict(entry))
		else:
			errors.append("repair %s: %s" % [entry.get("id", "?"), fault])


## The first thing that is wrong with the data of a repair, or an empty text.
static func problem(d: Dictionary) -> String:
	if not d.get("id") is String or d["id"] == "":
		return "id is absent or is not a text"
	for key: String in ["parts", "dead", "open"]:
		if not d.get(key) is Array or not d[key].all(
				func(text: Variant) -> bool: return text is String and text != ""):
			return "%s is absent or is not a list of texts" % key
	for key: String in ["min_tflops", "min_vram_gb", "pay"]:
		var value: Variant = d.get(key)
		if not (value is float or value is int) or not is_finite(value) or value < 0.0 \
				or value > GameState.MAX_MONEY:
			return "%s is absent or is not possible" % key
	if d["parts"].is_empty() or d["open"].is_empty():
		return "it has no part or no open slot"
	for slot: String in d["open"]:
		if not PcBuild.SLOTS.has(slot):
			return "unknown slot %s" % slot
	var left: Array = d["parts"].duplicate()
	for part_id: String in d["dead"]:
		if not left.has(part_id):
			return "the dead part %s is not in the PC" % part_id
		left.erase(part_id)
	return ""
