class_name GarageLight
extends RefCounted
## How much of each light layer of the garage shows at an hour. All functions are static.
## The light of the day comes and goes in soft steps. The lamps need the breaker.

## The hours at which the sun comes up and goes down.
const SUNRISE: float = 6.5
const SUNSET: float = 18.5


static func _ramp(value: float, from: float, to: float) -> float:
	return smoothstep(from, to, value)


## The part of the full day light at an hour, from 0 to 1.
static func day_part(hour: float) -> float:
	var time: float = fposmod(hour, 24.0)
	return _ramp(time, SUNRISE - 1.0, SUNRISE + 1.5) * (1.0 - _ramp(time, SUNSET - 1.5, SUNSET + 1.0))


## The part of the low, warm sun at an hour: it is strong near the sunrise and the sunset.
static func low_sun_part(hour: float) -> float:
	var time: float = fposmod(hour, 24.0)
	var morning: float = maxf(1.0 - absf(time - SUNRISE) / 1.6, 0.0)
	var evening: float = maxf(1.0 - absf(time - (SUNSET - 0.3)) / 1.8, 0.0)
	return maxf(morning * 0.8, evening)


## The color and the strength of each layer. A layer with black does not show.
static func mix(hour: float, has_power: bool) -> Dictionary[String, Color]:
	var day: float = day_part(hour)
	var low: float = low_sun_part(hour)
	var is_morning: bool = fposmod(hour, 24.0) < 12.0
	var out: Dictionary[String, Color] = {}
	out["day"] = Color(1.0, 1.0, 1.0) * (day * (1.0 - 0.55 * low))
	# The morning is colder than the evening.
	out["dusk"] = (Color(0.85, 0.9, 1.05) if is_morning else Color(1.0, 0.95, 0.9)) * low
	out["night"] = Color(1.0, 1.0, 1.0) * (1.0 - day)
	out["power"] = Color(1.0, 1.0, 1.0) if has_power else Color(0.0, 0.0, 0.0)
	return out


## The eye is less open by day, so the lamps look weaker then.
static func exposure(hour: float) -> float:
	return lerpf(1.0, 0.72, day_part(hour))
