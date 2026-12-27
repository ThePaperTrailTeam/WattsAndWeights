class_name Units
extends RefCounted
## Temperatures as text, in the unit that the player selected. The rules always count in degrees Celsius.

static var is_fahrenheit: bool = false


## A temperature, such as `84 °C` or `183 °F`.
static func heat(celsius: float, decimals: int = 0) -> String:
	return "%s %s" % [number(celsius, decimals), symbol()]


## A difference of two temperatures. It has no 32 degrees in it.
static func heat_step(celsius: float, decimals: int = 1) -> String:
	return "%.*f %s" % [decimals, celsius * (1.8 if is_fahrenheit else 1.0), symbol()]


## The number of a temperature, with no sign of its unit.
static func number(celsius: float, decimals: int = 0) -> String:
	return "%.*f" % [decimals, celsius * 1.8 + 32.0 if is_fahrenheit else celsius]


static func symbol() -> String:
	return "°F" if is_fahrenheit else "°C"
