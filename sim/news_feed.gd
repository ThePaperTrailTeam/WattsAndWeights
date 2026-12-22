class_name NewsFeed
extends RefCounted
## The news of one game. The seed of the game selects them, so a save needs no list: the same
## seed always gives the same news on the same days.

## One new item comes each time after this number of days.
const DAYS: int = 3

var _entries: Array[Dictionary] = []
var _seed: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The news from the first day on, and the entries that did not come yet.
var _items: Array[Dictionary] = []
var _left: Array[Dictionary] = []
## The day of the last step.
var _day: int = 0


## `entries` is the list of `news.json`. An entry can come from the month `from` to the month
## `to`, or for ever if `to` is empty.
func _init(entries: Array[Dictionary], seed_value: int) -> void:
	_entries = entries
	_seed = seed_value
	_start()


## All news until this hour, from the oldest to the newest. Each one has `hour`, `source`,
## `headline`, and `text`.
func until(hour: int) -> Array[Dictionary]:
	var today: int = hour / 24
	if today < _day:
		_start()
	while _day + DAYS <= today:
		_day += DAYS
		_step()
	return _items


func _start() -> void:
	_rng.seed = hash("news %d" % _seed)
	_items.clear()
	_left = _entries.duplicate()
	_day = 0


## Takes one entry that fits the month. No entry comes two times before all of the others
## that fit came.
func _step() -> void:
	var month: String = Time.get_date_string_from_unix_time(
			GameState.START_UNIX + _day * 86400).left(7)
	var fits: Callable = func(entry: Dictionary) -> bool:
		return entry["from"] <= month and (entry["to"] == "" or month <= entry["to"])
	var found: Array[Dictionary] = _left.filter(fits)
	if found.is_empty():
		_left = _entries.duplicate()
		found = _left.filter(fits)
	if found.is_empty():
		return
	var entry: Dictionary = found[_rng.randi_range(0, found.size() - 1)]
	_left.erase(entry)
	_items.append({"hour": _day * 24, "source": entry["source"], "headline": entry["headline"],
		"text": entry["text"]})
