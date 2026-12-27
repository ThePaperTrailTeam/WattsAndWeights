class_name PriceCurve
extends RefCounted
## The price of each part through the years, as a factor of the price in its data file. In January 2020, each factor is 1.
## Old parts get cheaper slowly, and in some years a type of part is rare and expensive. All functions are static.

## A part keeps its full price for this many days, and then it loses this share each year, down to the least factor.
const FULL_DAYS: float = 365.0
const YEARLY_LOSS: float = 0.1
const LEAST: float = 0.5
## No event and no rare time makes a part more expensive than this. A part from the shop never sells for more than it cost.
const MOST: float = 1.55
## The rare times: the types, the days in which the price starts to rise, is at the top, starts to fall, and is
## normal again, and the part that the top adds. A card with no fan of its own is for data centers, so it stays the same.
const RARE: Array[Dictionary] = [
	{"types": ["gpu"], "days": ["2020-09-17", "2021-03-01", "2021-07-01", "2022-06-01"], "adds": 0.45},
	{"types": ["memory", "storage"], "days": ["2025-09-01", "2026-01-15", "2026-12-01", "2027-10-01"], "adds": 0.5},
]
const FIRST_DAY: String = "2020-01-01"
## The effect of the areas on a type, and the effect on all parts is `part_price`.
const EFFECT_OF_TYPE: Dictionary[String, String] = {"gpu": "card_price", "memory": "memory_price", "storage": "memory_price"}


## The factor of the price of this part on this date, with no effects.
static func factor(part: Part, date: String) -> float:
	return of_age(part.launch, date) * of_rare_time(part, date)


static func of_age(launch: String, date: String) -> float:
	var age: float = days(_later(launch, FIRST_DAY), date)
	return maxf(1.0 - maxf(age - FULL_DAYS, 0.0) / 365.25 * YEARLY_LOSS, LEAST)


static func of_rare_time(part: Part, date: String) -> float:
	var sum: float = 1.0
	if part.is_server():
		return sum
	for time: Dictionary in RARE:
		if not time["types"].has(part.type) or date <= time["days"][0] or date >= time["days"][3]:
			continue
		var up: float = days(time["days"][0], date) / days(time["days"][0], time["days"][1])
		var down: float = days(date, time["days"][3]) / days(time["days"][2], time["days"][3])
		sum += time["adds"] * minf(minf(up, down), 1.0)
	return sum


## Sets the price of each part for this day. It does nothing if the catalog has the prices of this day.
static func update(state: GameState) -> void:
	var date: String = state.iso_date()
	var effects: Dictionary[String, float] = {}
	for key: String in ["part_price", "card_price", "memory_price"]:
		effects[key] = state.effect(key)
	var now: String = "%s %s" % [date, effects.values()]
	if state.catalog.priced_for == now:
		return
	state.catalog.priced_for = now
	for part: Part in state.catalog.all():
		var full: float = minf(factor(part, date) * effects["part_price"] * effects.get(EFFECT_OF_TYPE.get(part.type, ""), 1.0), MOST)
		# A whole number of dollars reads better in the shop. A part at its usual price keeps the price of its file.
		part.price = part.base_price if is_equal_approx(full, 1.0) else maxf(roundf(part.base_price * full), 1.0)
	for part: Part in state.catalog.used():
		UsedPart.set_price(part, state.catalog.find(part.origin_id))


## How the price of today differs from the price in the data file, or an empty text for a small difference.
static func text(part: Part) -> String:
	var share: int = roundi((part.price / part.base_price - 1.0) * 100.0) if part.base_price > 0.0 else 0
	if absi(share) < 3:
		return ""
	return "%d percent %s its first price of %s." % [absi(share), "above" if share > 0 else "below", Money.text(part.base_price)]


static func _later(a: String, b: String) -> String:
	return a if a > b else b


## The days from one date to a later one.
static func days(from: String, to: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(to) - Time.get_unix_time_from_datetime_string(from)) / 86400.0
