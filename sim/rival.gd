class_name Rival
extends RefCounted
## One other AI company. It uses the formulas of the player for its training, its users, and its money. It decides
## one time each week. It has no PCs that the player can see, only the speed of all its cards.

const WEEK_HOURS: float = 168.0
## The part of the cards that serves. The others train.
const SERVING: float = 0.5
## The memory bandwidth in GB/s that comes with each TFLOPS of its cards.
const GBS_PER_TFLOPS: float = 47.0
## The dollars for each TFLOPS on the first day, with the PC around the card, and the part of the price that is
## left one year later.
const TFLOPS_PRICE: float = 75.0
const PRICE_AFTER_YEAR: float = 0.8
## The part of the income that goes to people, rooms, and launch events.
const SPENDING: float = 0.35
## A TFLOPS costs this each week, in use or not.
const UPKEEP: float = 0.45
## A town gives a company only so much power. It runs this many TFLOPS on the first day. New cards need less power
## for the same speed, and this number grows as the price falls.
const MOST_TFLOPS: float = 1500.0
## The users come and go with this part of the gap each week.
const USERS_PER_WEEK: float = 0.35
## The market of one company is this many times the users that want a model for themselves.
const MARKET: float = 60.0
## After this many weeks with no money, the company closes.
const WEEKS_OF_DEBT: int = 6
## In a bad week, a company loses users and money. The chance grows with the risk.
const TROUBLE: float = 0.02
const TROUBLE_COST: float = 0.4
## A new model needs this many points more. A smaller step stays in the house.
const LEAST_STEP: float = 0.5
## A friend waits when it is this far in front of the player.
const FRIEND_LEAD: float = 4.0
## A company keeps the money for this many weeks of costs, unless it buys on credit.
const RESERVE_WEEKS: float = 3.0

var company: RivalCatalog.Company
var cash: float = 0.0
var tflops: float = 0.0
var users: float = 0.0
## The model on sale. 0 is no model.
var quality: float = 0.0
var params_b: float = 0.0
## The number in the name of the model.
var version: int = 0
var weeks_left: int = 0
var weeks_of_debt: int = 0
var is_closed: bool = false
## The hour when it closed, or 0.
var closed_hour: int = 0


static func create(from: RivalCatalog.Company) -> Rival:
	var made: Rival = Rival.new()
	made.company = from
	made.cash = from.cash
	made.tflops = from.tflops
	made.weeks_left = from.weeks
	# The others are older than the garage. The friend starts from nothing.
	if not from.is_friend:
		made._end_run()
		made.users = made.room()
	return made


## The size of a model that a run of this many operations gives, with a good number of tokens for it.
static func best_size(tflops_now: float, hours: float) -> float:
	# The loss of the size and the loss of the data are equal at 20 tokens for each parameter.
	return sqrt(tflops_now * hours * 3600.0 * 1e12 / (6.0 * 1e18) / 20.0)


## What a company pays for each user and month, as in a contract of the player.
static func pay_per_user(model_quality: float) -> float:
	return ApiDesk.market_price(model_quality) * ApiDesk.TOKENS_PER_USER


static func price_of_tflops(day: int) -> float:
	return TFLOPS_PRICE * pow(PRICE_AFTER_YEAR, float(day) / 365.0)


## The TFLOPS that the power of its town can run.
static func most_tflops(day: int) -> float:
	return MOST_TFLOPS * TFLOPS_PRICE / price_of_tflops(day)


func model_name() -> String:
	return "%s %d" % [company.model, version] if version > 0 else "no model"


## The quality that the company tells the world.
func told_quality() -> float:
	return quality + company.boast if quality > 0.0 else 0.0


func price() -> float:
	return 0.0 if company.is_open else Market.fair_price(quality) * company.price


## The money of a week before the costs.
func income() -> float:
	if quality <= 0.0:
		return 0.0
	return users * pay_per_user(quality) * company.price * WEEK_HOURS / Market.HOURS_PER_MONTH


func costs() -> float:
	return income() * SPENDING + tflops * UPKEEP


## The users that its cards can serve and that it can sell.
func room() -> float:
	return Market.capacity(tflops * SERVING * GBS_PER_TFLOPS, params_b) * company.sales


## One week. `luck` is from 0 to 1, and a low one is a bad week. `player_quality` is the best model of the player.
## Returns what the world sees: `release`, `trouble`, `closed`, or an empty text.
func week(day: int, luck: float, player_quality: float) -> String:
	if is_closed:
		return ""
	var seen: String = ""
	cash += income() - costs()
	var wanted: float = MARKET * Market.target_users(quality, Market.fair_price(quality) * company.price) if quality > 0.0 else 0.0
	users += (minf(room(), wanted) - users) * USERS_PER_WEEK
	if luck < TROUBLE * company.risk and quality > 0.0 and not company.is_friend:
		users *= 1.0 - TROUBLE_COST
		cash -= TROUBLE_COST * maxf(cash, 4.0 * income())
		seen = "trouble"
	# Before the new cards: a company on credit is in debt only when a full week does not pay it back.
	weeks_of_debt = weeks_of_debt + 1 if cash < 0.0 else 0
	var waits: bool = company.is_friend and quality > player_quality + FRIEND_LEAD
	if not waits:
		_buy_cards(day)
	weeks_left -= 1
	if weeks_left <= 0 and not waits:
		if _end_run():
			seen = "release"
		weeks_left = company.weeks
	if weeks_of_debt > WEEKS_OF_DEBT and not company.is_friend:
		is_closed = true
		users = 0.0
		seen = "closed"
	return seen


## The part of `risk` above 1 is credit, for some weeks of income.
func _buy_cards(day: int) -> void:
	var money: float = maxf(cash - costs() * RESERVE_WEEKS, 0.0) * company.risk
	if company.risk > 1.0:
		money = maxf(cash, 0.0) + (company.risk - 1.0) * income()
	money = minf(money, maxf(most_tflops(day) - tflops, 0.0) * price_of_tflops(day))
	tflops += money / price_of_tflops(day)
	cash -= money


## True if the new model goes on sale.
func _end_run() -> bool:
	var size: float = best_size(tflops * (1.0 - SERVING), WEEK_HOURS * company.weeks)
	var made: float = ModelMath.quality(ModelMath.loss(size, 20.0 * size, 1.0))
	if made < quality + LEAST_STEP:
		return false
	quality = made
	params_b = size
	version += 1
	return true


func to_dict() -> Dictionary:
	return {
		"id": company.id, "cash": cash, "tflops": tflops, "users": users, "quality": quality, "params_b": params_b,
		"version": version, "weeks_left": weeks_left, "weeks_of_debt": weeks_of_debt, "is_closed": is_closed,
		"closed_hour": closed_hour,
	}


func read(d: Dictionary, reader: SaveReader) -> void:
	cash = reader.number(d, "cash", -1e15, 1e15)
	tflops = reader.number(d, "tflops", 0.0, 1e12)
	users = reader.number(d, "users", 0.0, 1e12)
	quality = reader.number(d, "quality", 0.0, 100.0)
	params_b = reader.number(d, "params_b", 0.0, 1e9)
	version = reader.integer(d, "version", 0, 100000)
	weeks_left = reader.integer(d, "weeks_left", -100000, 1000)
	weeks_of_debt = reader.integer(d, "weeks_of_debt", 0, 1000)
	is_closed = reader.flag(d, "is_closed")
	closed_hour = reader.integer(d, "closed_hour", 0, 1 << 40)
