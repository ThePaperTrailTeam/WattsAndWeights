class_name Ledger
extends RefCounted
## The money of each day. An income is above zero, and a cost is below zero, so all entries
## together are the change of the cash. `capital` is the money of a lender or an investor. It is no income and no
## cost. `shares` is the part of the profit that the other owners get, and it is no cost of the company either.

const KINDS: Array[String] = [
	"income", "electricity", "parts", "sales", "items", "rent", "repairs", "internet", "office",
	"contracts", "penalties", "wages", "api",
	"interest", "capital", "power", "rivals", "data", "products", "events", "shares", "last_run",
]
## Older days are removed.
const MAX_DAYS: int = 90

## The day, then the kind, then the sum. The days are in order, because the time only goes
## forward. A kind with no money is absent.
var _days: Dictionary[int, Dictionary] = {}


## `day` is 0 for the first day of the game. It is never before the newest day.
func add(day: int, kind: String, amount: float) -> void:
	if not _days.has(day):
		_days[day] = {}
		for old: int in _days.keys():
			if old <= day - MAX_DAYS:
				_days.erase(old)
	if amount != 0.0:
		var sums: Dictionary = _days[day]
		sums[kind] = sums.get(kind, 0.0) + amount


## Zero if the day or the kind has no money.
func day_total(day: int, kind: String) -> float:
	return _days[day].get(kind, 0.0) if _days.has(day) else 0.0


## All days that the ledger has, from the oldest to the newest.
func days() -> PackedInt32Array:
	return PackedInt32Array(_days.keys())


## One dictionary for each day, with `day` and the sums. It shares nothing with the ledger.
func to_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for day: int in _days:
		var entry: Dictionary = {"day": day}
		entry.merge(_days[day])
		list.append(entry)
	return list
