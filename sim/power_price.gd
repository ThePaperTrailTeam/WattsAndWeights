class_name PowerPrice
extends RefCounted
## The price of electricity by the hour and by the season, around `Market.DOLLARS_PER_KWH`. The garage has one price for
## all hours. A company with an office has a business contract, where the night is cheap and the evening is not.
## The mean of a full year is exactly the usual price. All functions are static.

## The part of the price that the time of the day moves, and the most expensive hour.
const DAY_PART: float = 0.2
const DEAR_HOUR: float = 18.0
## The part that the season moves, and the most expensive day of the year.
const SEASON_PART: float = 0.08
const DEAR_DAY: float = 15.0
const DAYS: float = 365.25


## The price of this hour as a factor of the usual price.
static func factor(hour: int) -> float:
	return of_hour(hour % 24) * of_season(hour)


static func of_hour(hour_of_day: int) -> float:
	return 1.0 + DAY_PART * cos(TAU * (float(hour_of_day) - DEAR_HOUR) / 24.0)


static func of_season(hour: int) -> float:
	return 1.0 + SEASON_PART * cos(TAU * (float(hour / 24) - DEAR_DAY) / DAYS)
