class_name ApiDesk
extends RefCounted
## The API of the company: other companies send requests to the live model and pay for each million tokens.
## They want much in the day and little at night. `GameState` knows the servers, and this class has the
## rules of the customers. It changes no money.

const DAY: int = 24
## The hour with the most requests. Twelve hours later there are the fewest.
const NOON: int = 14
## The part of the peak that the customers want on average, and how far a day goes up and down from it.
const MIDDLE: float = 0.62
const SWING: float = 0.38
## The tokens, in millions, that one user reads and writes in a month.
const TOKENS_PER_USER: float = 10.0
## The companies want no model below this quality. Above `ZERO`, each point brings `USERS_PER_POINT`.
const MIN_QUALITY: float = 50.0
const ZERO: float = 40.0
const USERS_PER_POINT: float = 100.0
## The customers of the first day, as the users of their peak hour.
const START: float = 450.0
## The customers grow by this part each day at the market price. Half of the price brings them four times as
## fast, up to `FASTEST`, so a low price fills a new hall, and a higher one earns more in a full hall.
const GROWTH: float = 0.0045
const SLOWEST: float = 0.4
const FASTEST: float = 3.0
## The customers stay away faster above the market price than they come below it.
const DEAR: float = 6.0
## The part of a day's requests that must get an answer. Below `GOOD` nobody new comes, and below `BAD`
## the customers leave.
const GOOD: float = 0.9
const BAD: float = 0.6
const LEAVE: float = 0.03
## The part of the gap that goes away each day while there are more customers than the price allows.
const FALL: float = 0.2
const NOBODY: float = 1.0
const PRICE_MIN: float = 0.1
const PRICE_MAX: float = 1000.0

var is_open: bool = false
## The dollars for each million tokens, or 0 before the first price.
var price: float = 0.0
## The size of all customers: the users that they have in the peak hour.
var reach: float = 0.0
## True if so few requests got an answer yesterday that customers left.
var is_slow: bool = false
## The last 24 hours, each one at the place of its hour of the day. All of them are users, and `paid` is dollars.
var wanted: PackedFloat64Array = _empty()
var served: PackedFloat64Array = _empty()
var room: PackedFloat64Array = _empty()
var paid: PackedFloat64Array = _empty()


## The part of the peak that the customers want in this hour. It is 1 at the hill of the day.
static func curve(hour: int) -> float:
	return MIDDLE + SWING * cos(TAU * float(hour % DAY - NOON) / float(DAY))


## The price that other companies ask for a model of this quality. One user costs as much as in a contract.
static func market_price(quality: float) -> float:
	var one: Contract = Contract.new()
	one.users = 1
	one.quality = maxi(roundi(quality), 1)
	return one.pay_per_hour() * Market.HOURS_PER_MONTH / TOKENS_PER_USER


## The dollars of one hour for this many users.
static func income(users: float, price_now: float) -> float:
	return tokens(users) * price_now


## The tokens, in millions, that this many users need in one hour.
static func tokens(users: float) -> float:
	return users * TOKENS_PER_USER / Market.HOURS_PER_MONTH


## The largest size of all customers at this quality and price. `demand_now` is the effect `api_demand`.
static func goal(quality: float, price_now: float, demand_now: float = 1.0) -> float:
	if quality < MIN_QUALITY or not price_now > 0.0:
		return 0.0
	var over: float = price_now / market_price(quality) - 1.0
	return demand_now * USERS_PER_POINT * (quality - ZERO) * exp(-over * (DEAR if over > 0.0 else 1.0))


## The users that the customers want to serve in this hour.
func demand(hour: int) -> float:
	return reach * curve(hour) if is_open else 0.0


func open(quality: float) -> void:
	is_open = true
	is_slow = false
	if price <= 0.0:
		price = snappedf(market_price(quality), 0.01)
	reach = maxf(reach, minf(START, goal(quality, price)))


## Writes one hour in the log of the day.
func record(hour: int, served_now: float, room_now: float, money: float) -> void:
	var place: int = hour % DAY
	wanted[place] = demand(hour)
	served[place] = served_now
	room[place] = room_now
	paid[place] = money


## The part of the requests of the last 24 hours that got an answer. 1 with no request.
func answered() -> float:
	var all: float = sum(wanted)
	return sum(served) / all if all > 0.0 else 1.0


## The end of a day: customers come, stay, or leave. True on the first day on which they leave because
## they get no answer.
func end_day(quality: float, demand_now: float = 1.0) -> bool:
	var was_slow: bool = is_slow
	var part: float = answered()
	is_slow = is_open and part < BAD
	reach = next_reach(quality, part, demand_now)
	return is_slow and not was_slow


## The size of the customers after a day on which this part of the requests got an answer.
func next_reach(quality: float, part: float, demand_now: float = 1.0) -> float:
	var most: float = goal(quality, price, demand_now) if is_open else 0.0
	var next: float = reach
	if reach > most:
		next = reach + (most - reach) * FALL
	elif part >= GOOD:
		# An API with no customers starts again from a small number.
		var growth: float = GROWTH * clampf(pow(market_price(quality) / price, 2.0), SLOWEST, FASTEST)
		next = minf(maxf(reach, minf(START, most)) * (1.0 + growth), most)
	if part < BAD:
		next = minf(next, reach * (1.0 - LEAVE))
	return next if next >= NOBODY else 0.0


static func sum(hours: PackedFloat64Array) -> float:
	var total: float = 0.0
	for value: float in hours:
		total += value
	return total


func to_dict() -> Dictionary:
	return {
		"open": is_open, "price": price, "reach": reach, "slow": is_slow, "wanted": Array(wanted),
		"served": Array(served), "room": Array(room), "paid": Array(paid),
	}


## Reads the entry of a save. An older save has none, and a damaged one gives a closed API. Never makes a
## save unreadable.
static func from_dict(entry: Variant) -> ApiDesk:
	if not entry is Dictionary or (entry as Dictionary).is_empty():
		return ApiDesk.new()
	var d: Dictionary = entry
	var read: SaveReader = SaveReader.new()
	var made: ApiDesk = ApiDesk.new()
	made.is_open = read.flag(d, "open")
	made.price = read.number(d, "price", 0.0, PRICE_MAX)
	made.reach = read.number(d, "reach", 0.0, GameState.MAX_MONEY)
	made.is_slow = read.flag(d, "slow")
	made.wanted = _hours(d, "wanted", read)
	made.served = _hours(d, "served", read)
	made.room = _hours(d, "room", read)
	made.paid = _hours(d, "paid", read)
	if made.is_open and made.price < PRICE_MIN:
		read.ok = false
	return made if read.ok else ApiDesk.new()


static func _hours(d: Dictionary, key: String, read: SaveReader) -> PackedFloat64Array:
	var list: PackedFloat64Array = _empty()
	var value: Variant = d.get(key)
	if not value is Array or (value as Array).size() != DAY:
		read.ok = false
		return list
	for hour: int in DAY:
		list[hour] = read.number({"value": value[hour]}, "value", 0.0, GameState.MAX_MONEY)
	return list


static func _empty() -> PackedFloat64Array:
	var list: PackedFloat64Array = PackedFloat64Array()
	list.resize(DAY)
	return list
