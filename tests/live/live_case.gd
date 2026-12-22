class_name LiveCase
extends TestCase
## The base of a test that plays the game with keys and pushes of the mouse.

const SCENE: String = "res://ui/main.tscn"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'
## A test never waits longer than this many frames for one thing.
const MOST_FRAMES: int = 3000

static var SAVES: String = "user://test_live_%d" % OS.get_process_id()

var tree: SceneTree


## Starts the game in the tree with these parts.
func open(parts: Array[Part]) -> Main:
	var catalog: Catalog = Catalog.new()
	for part: Part in parts:
		catalog.add(part)
	equal(catalog.errors.size(), 0, ", ".join(catalog.errors))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	tree.root.size = Vector2i(1280, 720)
	tree.root.add_child(main)
	await frames(3)
	return main


func close(main: Main) -> void:
	tree.root.remove_child(main)
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)
	await frames(1)


func frames(count: int) -> void:
	for number: int in count:
		await tree.process_frame


func wait_until(test: Callable, what: String) -> void:
	for number: int in MOST_FRAMES:
		if test.call():
			return
		await tree.process_frame
	check(false, "it did not occur: %s" % what)


func click(control: Control) -> void:
	var at: Vector2 = tree.root.get_final_transform() * control.get_global_rect().get_center()
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	await frames(2)
	for is_down: bool in [true, false]:
		var push: InputEventMouseButton = InputEventMouseButton.new()
		push.button_index = MOUSE_BUTTON_LEFT
		push.pressed = is_down
		push.position = at
		push.global_position = at
		Input.parse_input_event(push)
		await frames(2)


func press(code: Key, letter: String = "") -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = is_down
		event.unicode = letter.unicode_at(0) if is_down and not letter.is_empty() else 0
		Input.parse_input_event(event)
		await frames(1)


## Writes small letters, numbers, and spaces as a player does.
func write(text: String) -> void:
	for letter: String in text:
		await press(OS.find_keycode_from_string("Space" if letter == " " else letter.to_upper()),
				letter)
