extends SceneTree
## Runs each method that starts with `test_` in each `tests/test_*.gd` file.
## The exit code is 1 after a failure, or if there is no test.

const FOLDER: String = "res://tests"
const BASE_FILE: String = "test_case.gd"

var _count: int = 0
var _failed: int = 0


func _initialize() -> void:
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.begins_with("test_") and file.ends_with(".gd") and file != BASE_FILE:
			_run_file(file)
	if _count == 0:
		print("FAIL: found no test")
	print("%d tests, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 or _count == 0 else 0)


func _run_file(file: String) -> void:
	var script: GDScript = load(FOLDER.path_join(file)) as GDScript
	if script == null or not script.can_instantiate():
		_fail(file, "the script does not load")
		return
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_"):
			_run_test(script, file, method_name)


## Each test gets a new object, so one test cannot change the next one.
func _run_test(script: GDScript, file: String, method_name: String) -> void:
	_count += 1
	var test: TestCase = script.new() as TestCase
	if test == null:
		_fail(file, "the script does not extend TestCase")
		return
	test.call(method_name)
	if not test.failures.is_empty():
		_fail("%s %s" % [file, method_name], "\n    ".join(test.failures))


func _fail(place: String, reason: String) -> void:
	_failed += 1
	print("FAIL: %s\n    %s" % [place, reason])
