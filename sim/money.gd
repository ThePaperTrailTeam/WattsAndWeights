class_name Money
extends RefCounted
## Dollars as text. Each reason, screen, and label uses this one form.


## Dollars and cents, such as `$1,234.50` or `-$12.00`.
static func text(value: float) -> String:
	var cents: int = roundi(absf(value) * 100.0)
	var sign: String = "-" if value < 0.0 and cents > 0 else ""
	return "%s$%s.%02d" % [sign, count(cents / 100), cents % 100]


## The money that a player with this cash still needs for a price. It is rounded up, so the
## purchase is possible with it.
static func missing(price: float, cash: float) -> String:
	return text(ceilf((price - cash) * 100.0 - 0.0001) / 100.0)


## A whole number with a comma after each three digits, such as `3,680`.
static func count(value: int) -> String:
	var digits: String = str(absi(value))
	var made: String = ""
	while digits.length() > 3:
		made = "," + digits.right(3) + made
		digits = digits.left(-3)
	return ("-" if value < 0 else "") + digits + made


## The values of an event or a mail as they show in its text.
static func in_text(values: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for name: Variant in values:
		made[name] = count(values[name]) if values[name] is int else values[name]
	return made
