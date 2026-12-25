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


## The most milliseconds that a step can take. The limit is for the computer of a player. A build runner is
## slower, so its workflow sets `TEST_TIME_FACTOR` to a number above 1. No value makes the limit smaller.
static func time_limit(ms: float) -> float:
	return ms * maxf(OS.get_environment("TEST_TIME_FACTOR").to_float(), 1.0)


## Removes a folder of a test with all that is in it.
static func remove_folder(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_directories_at(folder):
		remove_folder(folder.path_join(name))
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


## GDScript stops with an error when it compares two types that do not match.
func _same(got: Variant, want: Variant) -> bool:
	if got == null or want == null:
		return got == null and want == null
	if typeof(got) == typeof(want) or (_is_number(got) and _is_number(want)):
		return got == want
	return false


func _is_number(value: Variant) -> bool:
	return value is int or value is float
