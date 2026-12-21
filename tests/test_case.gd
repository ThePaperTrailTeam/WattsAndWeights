class_name TestCase
extends RefCounted
## The base of each test file. A check that fails adds one line to `failures`.

var failures: PackedStringArray = PackedStringArray()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


func equal(got: Variant, want: Variant, message: String) -> void:
	if not _same(got, want):
		failures.append("%s: got %s, want %s" % [message, var_to_str(got), var_to_str(want)])


func near(got: float, want: float, tolerance: float, message: String) -> void:
	# A NaN makes the comparison false, so a NaN always fails.
	if not (absf(got - want) <= tolerance):
		failures.append("%s: got %s, want %s within %s" % [message, got, want, tolerance])


## GDScript stops with an error when it compares two types that do not match.
func _same(got: Variant, want: Variant) -> bool:
	if got == null or want == null:
		return got == null and want == null
	if typeof(got) == typeof(want) or (_is_number(got) and _is_number(want)):
		return got == want
	return false


func _is_number(value: Variant) -> bool:
	return value is int or value is float
