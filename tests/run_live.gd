extends SceneTree
## Runs the tests in `tests/live/`. They play the game in a real tree: the engine sends the
## keys and the pushes of the mouse on their usual way, and the frames go on. A test method
## starts with `test_`, and it can wait.

const FOLDER: String = "res://tests/live"

var _count: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	# The root is in the tree from the first frame.
	await process_frame
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.begins_with("test_") and file.ends_with(".gd"):
			await _run_file(FOLDER.path_join(file))
	if _count == 0:
		print("FAIL: found no live test")
	print("%d live tests, %d failed" % [_count, _failed])
	# The audio thread needs a moment to release the last players. Without it, they leak.
	await create_timer(0.3).timeout
	quit(1 if _failed > 0 or _count == 0 else 0)


func _run_file(path: String) -> void:
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_count += 1
		_fail(path, "the script does not load")
		return
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		_count += 1
		var test: LiveCase = script.new() as LiveCase
		test.tree = self
		await test.call(method_name)
		if not test.failures.is_empty():
			_fail("%s %s" % [path.get_file(), method_name], "\n    ".join(test.failures))


func _fail(place: String, reason: String) -> void:
	_failed += 1
	print("FAIL: %s\n    %s" % [place, reason])
