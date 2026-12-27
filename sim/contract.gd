class_name Contract
extends RefCounted
## A company pays for its own users, and the office promises to serve them at all hours. An offer
## is a contract with no start.

## The hours in one month of a contract that can be down for no money.
const FREE_HOURS: int = 7
## One more hour down costs this many times the pay of the hour.
const PENALTY: float = 3.0
## The customer leaves after this many hours down in one month.
const LEAVE_HOURS: int = 72
const MONTH: int = 720
const TERM_DAYS: int = 180
## The part of the fair price that a company pays for each user, at the quality `BASE`.
const SHARE: float = 0.8
const BASE: float = 40.0
## Above this quality, each `STEP` points more multiply the pay by `STEP_PAY`. A model there needs
## many more cards for each user, and the rule below this quality does not pay for them.
const HIGH: float = 60.0
const STEP: float = 10.0
const STEP_PAY: float = 2.5
## A model above `HIGH` earns more only up to this many points above the quality of the contract. A company
## that wants a dentist bot does not pay for a professor.
const MORE: float = 5.0

var id: int = 0
## The key of the texts in `contracts.json`.
var customer: String = ""
var users: int = 0
## The live model must have at least this quality.
var quality: int = 0
## The hour in which an offer goes away, or 0 for an offer that stays.
var until: int = 0
## The first hour of the service, and the hour after the last one. Both are 0 for an offer.
var start: int = 0
var end: int = 0
## The hours down in the present month.
var down_hours: int = 0
var is_down: bool = false


## The money of one hour. A better model must pay more, because it needs more cards. `live` is the
## quality of the model that serves. The company pays for it if it is better than the contract asks.
func pay_per_hour(live: float = 0.0) -> float:
	var paid: float = maxf(float(quality), minf(roundf(live), best_paid()))
	var low: float = minf(paid, HIGH)
	return float(users) * SHARE * Market.fair_price(low) * pow(low / BASE, 3.0) / Market.HOURS_PER_MONTH \
			* pow(STEP_PAY, (paid - low) / STEP)


## The best quality that the company pays for.
func best_paid() -> float:
	return maxf(HIGH, float(quality) + MORE)


## The penalty never grows with the model, so the player knows it before the signature.
func penalty_per_hour() -> float:
	return PENALTY * pay_per_hour()


func is_running(hour: int) -> bool:
	return start > 0 and hour >= start and hour < end


## The free hours that are left in this month.
func free_hours() -> int:
	return maxi(FREE_HOURS - down_hours, 0)


## The money of the hour that is now, below zero for a penalty.
func money_now(live: float = 0.0) -> float:
	if not is_down:
		return pay_per_hour(live)
	return -penalty_per_hour() if down_hours > FREE_HOURS else 0.0


func to_dict() -> Dictionary:
	return {
		"id": id, "customer": customer, "users": users, "quality": quality, "until": until,
		"start": start, "end": end, "down_hours": down_hours, "is_down": is_down,
	}


## `read.ok` is false after a value that is not possible.
static func from_dict(d: Dictionary, read: SaveReader) -> Contract:
	var made: Contract = Contract.new()
	made.id = read.integer(d, "id", 1, GameState.MAX_COUNT)
	made.customer = read.text(d, "customer")
	made.users = read.integer(d, "users", 1, GameState.MAX_COUNT)
	made.quality = read.integer(d, "quality", 1, 100)
	made.until = read.integer(d, "until", 0, GameState.MAX_COUNT)
	made.start = read.integer(d, "start", 0, GameState.MAX_COUNT)
	made.end = read.integer(d, "end", 0, GameState.MAX_COUNT)
	made.down_hours = read.integer(d, "down_hours", 0, LEAVE_HOURS)
	made.is_down = read.flag(d, "is_down")
	if not ContractBook.CUSTOMERS.has(made.customer) or (made.start > 0) != (made.end > made.start):
		read.ok = false
	return made
