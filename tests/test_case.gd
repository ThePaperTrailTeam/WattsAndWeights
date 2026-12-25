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


## True only for a folder that a test made: it is in the user folder or in the cache folder, and the name of the
## first folder there starts with `test_` or `ww_`. A script that does not load leaves its paths empty, and an empty
## path means the project.
static func is_test_folder(folder: String) -> bool:
	if folder.is_empty() or folder.contains(".."):
		return false
	var path: String = ProjectSettings.globalize_path(folder).simplify_path()
	for root: String in [OS.get_user_data_dir(), OS.get_cache_dir()]:
		var start: String = root.simplify_path() + "/"
		if path.begins_with(start):
			var name: String = path.trim_prefix(start).get_slice("/", 0)
			return name.begins_with("test_") or name.begins_with("ww_")
	return false


## Removes a folder of a test with all that is in it. It refuses each other folder.
static func remove_folder(folder: String) -> void:
	if not is_test_folder(folder):
		push_error("not a folder of a test: \"%s\"" % folder)
		return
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
