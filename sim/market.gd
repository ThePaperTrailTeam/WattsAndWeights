class_name Market
extends RefCounted
## Users, capacity, and money. All functions are static.

const HOURS_PER_MONTH: float = 720.0
const DOLLARS_PER_KWH: float = 0.15
## Each day, the users close 5 percent of a gap above them, or 20 percent of a gap below them.
## These are the same shares for one hour.
const RISE_PER_HOUR: float = 1.0 - pow(0.95, 1.0 / 24.0)
const FALL_PER_HOUR: float = 1.0 - pow(0.8, 1.0 / 24.0)
## What a company pays to use a card, for each TFLOPS that the card gives in training.
const RENT_PER_TFLOPS_HOUR: float = 0.20
## The users find a price from 85 to 120 percent of the best one fair.
const FAIR_LOW: float = 0.85
const FAIR_HIGH: float = 1.2
## The users who want a model for each 10 points of its quality, at the fair price.
const USERS_WANTED: float = 100.0
## The share of the memory bandwidth that a PC gives to its users.
const SERVE_SHARE: float = 0.1
## Fewer users than this while the users fall means that nobody is left.
const NOBODY: float = 0.01


## The price that gives the highest income if the machines can serve all users.
static func fair_price(quality: float) -> float:
	return 4.0 + 0.4 * quality


## True if the users find a price fair: it is near the price with the highest income.
static func is_fair(price: float, fair: float) -> bool:
	return price >= FAIR_LOW * fair and price <= FAIR_HIGH * fair


## The users that a model gets if the machines can serve all of them.
static func target_users(quality: float, price: float) -> float:
	if not price > 0.0:
		return 0.0
	return USERS_WANTED * (quality / 10.0) * exp(1.0 - price / fair_price(quality))


## The users that machines with this memory bandwidth can serve.
static func capacity(bandwidth_gbs: float, params_b: float) -> float:
	if not params_b > 0.0:
		return 0.0
	return bandwidth_gbs / (2.0 * params_b) * SERVE_SHARE


## The users after one hour. `growth` is the buff of the rise. It does not change the fall.
static func next_users(users: float, goal: float, growth: float = 0.0) -> float:
	if goal >= users:
		return users + (goal - users) * RISE_PER_HOUR * (1.0 + growth)
	var next: float = users + (goal - users) * FALL_PER_HOUR
	return 0.0 if next < NOBODY else next


## The income of one hour.
static func income(paying_users: float, price: float) -> float:
	return paying_users * price / HOURS_PER_MONTH


## The money of one hour for a card of this speed.
static func rent(tflops: float) -> float:
	return RENT_PER_TFLOPS_HOUR * tflops


## The electricity cost of one hour.
static func electricity(watts: float) -> float:
	return watts / 1000.0 * DOLLARS_PER_KWH
