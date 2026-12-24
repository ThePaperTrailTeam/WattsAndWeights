class_name LiveCase
extends TestCase
## The base of a test that plays the game with keys and pushes of the mouse.

const SCENE: String = "res://ui/main.tscn"
const PAST: String = "2019-01-31"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'
## A test never waits longer than this many frames for one thing.
const MOST_FRAMES: int = 3000

static var SAVES: String = "user://test_live_%d" % OS.get_process_id()

var tree: SceneTree


## Starts the game in the tree with these parts.
func open(parts: Array[Part], at_door: bool = false) -> Main:
	var catalog: Catalog = Catalog.new()
	for part: Part in parts:
		catalog.add(part)
	equal(catalog.errors.size(), 0, ", ".join(catalog.errors))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.starts_at_door = at_door
	tree.root.size = Vector2i(1280, 720)
	tree.root.add_child(main)
	await frames(3)
	return main


## Starts the game in front of the door, with the saves that are there.
func start_at_door() -> Main:
	var parts: Array[Part] = []
	for type: String in PcBuild.SLOTS:
		parts.append(TestParts.make(type, {"launch": PAST}))
	var main: Main = await open(parts, true)
	await arrive(main)
	return main


## Writes a game with some money into a slot.
func write_slot(number: int, cash: float) -> void:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	var state: GameState = GameState.create(catalog, number)
	state.cash = cash
	equal(SaveStore.new(SAVES.path_join("slot_%d" % number)).save(state), "", "a save in slot %d" % number)


## A game with a model on sale, and with two PCs that are too much for the breaker at work.
func start() -> Main:
	var parts: Array[Part] = []
	for type: String in PcBuild.SLOTS:
		var values: Dictionary = {"launch": PAST}
		if type == "gpu":
			values["watts"] = 2500
		elif type == "psu":
			values["capacity_w"] = 9000
		parts.append(TestParts.make(type, values))
	var main: Main = await open(parts)
	main.set_speed(0)
	for number: int in 2:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			main.state.inventory.append(type)
			build.place(main.catalog.find(type))
		equal(main.state.assemble(build, "Rig %d" % number), "", "a PC")
	var model: AiModel = AiModel.new()
	model.id = main.state._take_id()
	model.name = "Kevin 0.1"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 40.0
	main.state.models.append(model)
	equal(main.state.release(model.id), "", "the model is on sale")
	equal(main.state.serve(main.state.machines[0].id), "", "one PC serves it")
	return main


func computer(main: Main) -> ComputerScene:
	return main.scenes["computer"] as ComputerScene


## The second PC starts its job, the time runs, and the breaker trips.
func trip(main: Main) -> void:
	equal(main.state.serve(main.state.machines[1].id), "", "the second PC works too")
	main.set_speed(2)
	await wait_until(func() -> bool: return not main.state.breaker_on, "the trip")
	await frames(3)
	check(computer(main).is_dark(), "the screen is black")


## The player goes to the garage with the mouse, resets the breaker, and comes back with A.
func restart(main: Main) -> void:
	await click_note(main)
	equal(main.scene_name, "garage", "the note leads to the garage")
	main.state.stop(main.state.machines[1].id)
	(main.scenes["garage"] as GarageScene).room.breaker_selected.emit()
	await frames(3)
	check(main.state.breaker_on, "the power is back")
	await press(KEY_A, "a")
	await arrive(main)
	equal(main.scene_name, "computer", "the player is back")
	check(not computer(main).is_dark(), "the screen has light")


## Waits until the view is at the open place.
func arrive(main: Main) -> void:
	await wait_until(func() -> bool: return not main.stage.is_moving(), "the view arrives")
	await frames(3)


func close(main: Main) -> void:
	await stop(main)
	remove_folder(SAVES)


## Ends the game. The saves stay for the next start.
func stop(main: Main) -> void:
	tree.root.remove_child(main)
	main.free()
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


## Waits until the clipboard is up and takes a press.
func settle(main: Main) -> void:
	await frames(2)
	await wait_until(func() -> bool: return not main.menu.is_quiet() and main.menu._part == main.menu._goal, "the page is ready")
	await frames(4)


## The words of the line with the keyboard.
func focused() -> String:
	var control: Control = tree.root.gui_get_focus_owner()
	return "" if control == null else ("marks" if control is PaperMarks else str(control.get("caption")))


## The line of the clipboard with these words at its start, or null.
func menu_line(main: Main, words: String) -> Control:
	for child: Node in main.menu.page.find_children("*", "Control", true, false):
		if str(child.get("caption")).begins_with(words):
			return child as Control
	check(false, "the page %s has no line %s" % [main.menu.page_id(), words])
	return null


## Clicks on a line of the clipboard, and waits for the next page.
func click_line(main: Main, words: String) -> void:
	await settle(main)
	var line: Control = menu_line(main, words)
	if line != null:
		main.menu.scroll.ensure_control_visible(line)
		await frames(2)
		await click_at(line.get_global_transform() * Vector2(30.0, line.size.y / 3.0))


## Clicks on the paper note on the monitor.
func click_note(main: Main) -> void:
	await click_at(main.stage.get_global_transform() * main.stage.room.note_area().get_center())


func click(control: Control) -> void:
	await click_at(control.get_global_rect().get_center())


## Clicks on a point of the game.
func click_at(point: Vector2) -> void:
	var at: Vector2 = tree.root.get_final_transform() * point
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


## Turns the wheel down by one step at a point of the game.
func turn_wheel(point: Vector2) -> void:
	for is_down: bool in [true, false]:
		var push: InputEventMouseButton = InputEventMouseButton.new()
		push.button_index = MOUSE_BUTTON_WHEEL_DOWN
		push.pressed = is_down
		push.position = tree.root.get_final_transform() * point
		push.global_position = push.position
		Input.parse_input_event(push)
		await frames(1)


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


## Clicks on a row of a list. The row must show.
func click_row(list: OsList, id: String) -> void:
	list.select(list.selected)
	var place: int = list.index_of(id) - list.first_index()
	check(place >= 0 and place < list.visible_count(), "the row %s shows" % id)
	await click_at(list.global_position + Vector2(40.0,
			OsList.EDGE + OsList.HEAD + (float(place) + 0.5) * OsList.LINE))


## Clicks on a free part on the bench, and then on its place. The part moves into the place.
func move_part(main: Main, id: String) -> void:
	var scene: WorkshopScene = main.scenes["workshop"]
	for page: int in 10:
		if scene._shown_free.has(id) or not scene.more_button.visible:
			break
		await click(scene.more_button)
	var at: int = scene._shown_free.find(id)
	check(at >= 0, "%s lies on the bench" % id)
	if at < 0:
		return
	await click_at(main.stage.bench.free_rect(at).get_center())
	check(scene.desk.hand != null and scene.desk.hand.id == id, "%s is in the hand" % id)
	if scene.desk.hand == null:
		return
	var slot: String = scene.desk.hand.type
	var index: int = 0
	while index < scene.desk.places(slot) - 1 and not scene.desk.fits(slot, index):
		index += 1
	await click_at(main.stage.bench.slot_rect(slot, index).get_center())
	await wait_until(func() -> bool: return not main.stage.bench.is_snapping(), "the part is in its place")
	await frames(2)
	equal(scene.desk.hand, null, "%s: %s" % [id, scene.message_label.text])
