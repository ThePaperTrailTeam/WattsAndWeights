class_name SaveReader
extends RefCounted
## Reads typed values from the data of a save. `ok` becomes false after any bad value.

var ok: bool = true


## The limits are part of the range, but infinity is never valid.
func number(d: Dictionary, key: String, low: float, high: float) -> float:
	var value: Variant = d.get(key)
	if (value is float or value is int) and is_finite(value) and value >= low \
			and value <= high:
		return value
	ok = false
	return maxf(low, 0.0)


## JSON has no integers, so a float with no fraction is valid.
func integer(d: Dictionary, key: String, low: int, high: int) -> int:
	var value: float = number(d, key, low, high)
	if value != floorf(value):
		ok = false
	return int(value)


## An integer of 64 bits, as a text.
func big_integer(d: Dictionary, key: String) -> int:
	var value: String = text(d, key)
	# An integer that is too large for 64 bits gives a different text.
	if value.is_valid_int() and absf(value.to_float()) < 9.3e18 \
			and str(value.to_int()) == value:
		return value.to_int()
	ok = false
	return 0


func text(d: Dictionary, key: String) -> String:
	var value: Variant = d.get(key)
	if value is String:
		return value
	ok = false
	return ""


func flag(d: Dictionary, key: String) -> bool:
	var value: Variant = d.get(key)
	if value is bool:
		return value
	ok = false
	return false


func dictionary(d: Dictionary, key: String) -> Dictionary:
	var value: Variant = d.get(key)
	if value is Dictionary:
		return value
	ok = false
	return {}


func texts(d: Dictionary, key: String) -> Array[String]:
	var result: Array[String] = []
	for entry: Variant in _list(d, key):
		if entry is String:
			result.append(entry)
		else:
			ok = false
	return result


func integers(d: Dictionary, key: String, low: int, high: int) -> Array[int]:
	var result: Array[int] = []
	for entry: Variant in _list(d, key):
		result.append(integer({"value": entry}, "value", low, high))
	return result


func dictionaries(d: Dictionary, key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in _list(d, key):
		if entry is Dictionary:
			result.append(entry)
		else:
			ok = false
	return result


func _list(d: Dictionary, key: String) -> Array:
	var value: Variant = d.get(key)
	if value is Array:
		return value
	ok = false
	return []
