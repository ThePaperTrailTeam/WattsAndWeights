extends TestCase
## The commands of the title and the menu: the slots, the door, and the save in play.

const SCENE: String = "res://ui/main.tscn"
const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'

static var SAVES: String = "user://test_front_%d" % OS.get_process_id()


func _open(at_door: bool = false) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in TYPES:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.starts_at_door = at_door
	main.start()
	main.advance(0.0)
	return main


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


func _add_pc(main: Main) -> void:
	var build: PcBuild = PcBuild.new()
	for type: String in TYPES:
		main.state.inventory.append(type)
		build.place(main.catalog.find(type))
	equal(main.state.assemble(build, "Rig"), "", "a PC")


func _damage(number: int) -> void:
	for file: String in ["save.json", "save.bak"]:
		var out: FileAccess = FileAccess.open(SAVES.path_join("slot_%d/%s" % [number, file]), FileAccess.WRITE)
		out.store_string("{")
		out.close()


func test_the_first_start_is_a_game_in_slot_1() -> void:
	var main: Main = _open()
	equal([main.front.current_slot(), main.front.has_save(), main.front.is_at_door()], [1, false, false], "the start")
	equal(main.front.save_now(), "", "a save")
	check(main.front.has_save() and main.front.slots()[0].is_good, "it is in slot 1")
	_close(main)


func test_each_game_saves_in_its_own_slot() -> void:
	var main: Main = _open()
	_add_pc(main)
	main.state.cash = 111.0
	equal(main.front.new_game(3, "Second try"), "", "a new game")
	equal([main.front.current_slot(), main.state.machines.size(), main.state.cash], [3, 0, GameState.START_CASH],
			"it starts from the beginning")
	main.state.cash = 333.0
	equal(main.front.load_game(1), "", "back to the first one")
	equal([main.front.current_slot(), main.state.machines.size(), main.state.cash], [1, 1, 111.0], "with its values")
	var list: Array[SaveSlots.Info] = main.front.slots()
	equal([list[0].cash, list[2].cash, list[2].name], [111.0, 333.0, "Second try"], "the change of slot saved the other game")
	main.advance(1.0)
	for second: int in 31:
		main.advance(1.0)
	main.advance(0.0)
	check(main.front.slots()[0].hour > 0 and main.front.slots()[2].hour == 0, "the automatic save goes to the slot in play")
	_close(main)


func test_a_refused_command_changes_nothing() -> void:
	var main: Main = _open()
	main.front.save_now()
	var state: GameState = main.state
	for problem: String in [main.front.new_game(1), main.front.new_game(0), main.front.new_game(6),
			main.front.load_game(2), main.front.load_game(9), main.front.delete_slot(1)]:
		check(not problem.is_empty(), "it says why")
	equal([main.state == state, main.front.current_slot()], [true, 1], "the same game")
	check(main.front.slots()[0].is_good, "with its save")
	_close(main)


func test_a_change_of_slot_needs_a_good_save_first() -> void:
	var main: Main = _open()
	main.front.new_game(2)
	main.front.load_game(1) if main.front.slots()[0].is_good else main.front.save_now()
	var state: GameState = main.state
	state.cash = NAN
	check(not main.front.new_game(4).is_empty(), "the game in play cannot be saved")
	equal([main.state == state, main.front.slots()[3].is_empty], [true, true], "so it stays")
	_close(main)


func test_a_load_can_drop_a_game_that_is_not_saved() -> void:
	var main: Main = _open()
	main.front.new_game(2)
	check(main.front.is_saved(), "a new game has its first save")
	_add_pc(main)
	check(not main.front.is_saved(), "the new PC is not in a save")
	equal(main.front.save_now(), "", "a save")
	check(main.front.is_saved(), "now it is")
	main.front.new_game(3)
	main.state.cash = NAN
	main.state.changed.emit()
	var state: GameState = main.state
	check(not main.front.load_game(2).is_empty() and main.state == state, "with no answer, the game in play stays")
	equal(main.front.load_game(2, true), "", "after the question, it goes")
	equal([main.front.current_slot(), main.state.machines.size(), main.front.is_saved()], [2, 1, true], "the other garage")
	_close(main)


func test_continue_takes_the_newest_good_slot() -> void:
	var main: Main = _open()
	main.front.new_game(2)
	_add_pc(main)
	main.front.save_now()
	main.free()
	# The first one is older, for a computer that saves two times in one second.
	var path: String = SAVES.path_join("slot_1/save.json")
	var text: String = FileAccess.get_file_as_string(path)
	if not text.is_empty():
		var out: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		out.store_string('{"saved_at":5,' + text.substr(text.find('"sha256"')))
		out.close()
	main = _open()
	equal([main.front.current_slot(), main.front.last_pc_count()], [2, 1], "the start goes on with slot 2")
	main.free()
	_damage(2)
	main = _open()
	equal(main.front.current_slot(), 1, "with a damaged slot, the next one")
	check(main.front.slots()[1].reason.contains("damaged"), "the list says why")
	_close(main)


func test_a_damaged_save_starts_a_new_game_in_a_free_slot() -> void:
	var main: Main = _open()
	main.front.save_now()
	main.front.save_now()
	main.free()
	_damage(1)
	main = _open()
	equal(main.front.current_slot(), 2, "the next slot")
	equal(main.notices.card_count(), 1, "the player knows it")
	main.front.save_now()
	equal(FileAccess.get_file_as_string(SAVES.path_join("slot_1/save.json")), "{", "nobody writes over the damaged file")
	_close(main)


func test_a_game_with_no_slot_is_not_saved_and_says_so() -> void:
	for number: int in range(1, 6):
		DirAccess.make_dir_recursive_absolute(SAVES.path_join("slot_%d" % number))
		_damage(number)
	var main: Main = _open()
	equal(main.front.current_slot(), 0, "no slot")
	equal(main.front.save_now(), GameFront.NO_SLOT, "it says why")
	equal(main.front.new_game(1) != "", true, "a damaged slot is not free")
	equal(main.front.delete_slot(1), "", "the player deletes it")
	equal(main.front.new_game(1), "", "and starts there")
	equal([main.front.current_slot(), main.front.slots()[0].is_good], [1, true], "all is good again")
	_close(main)


## Puts a file where the folder of a slot must be, so that no save can go there.
func _block(number: int) -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	var out: FileAccess = FileAccess.open(SAVES.path_join("slot_%d" % number), FileAccess.WRITE)
	out.store_string("no folder")
	out.close()


func test_a_new_game_that_cannot_write_leaves_the_door_closed() -> void:
	_block(1)
	var main: Main = _open(true)
	var state: GameState = main.state
	# The engine prints an error for the folder. This test expects it.
	Engine.print_error_messages = false
	var problem: String = main.front.new_game(1, "Shed")
	Engine.print_error_messages = true
	check(problem.contains("cannot write the save"), "it says why: " + problem)
	equal([main.front.is_at_door(), main.front.current_slot(), main.state == state], [true, 0, true], "nothing changed")
	equal(main.front.new_game(2, "Shed"), "", "a different slot works")
	equal([main.front.current_slot(), main.front.slots()[1].is_good, main.front.slots()[1].name], [2, true, "Shed"], "with its first save")
	_close(main)


func test_a_new_game_takes_the_place_of_an_old_one() -> void:
	var main: Main = _open()
	for number: int in range(2, 6):
		main.front.new_game(number, "Number %d" % number)
	equal(main.front.first_empty_slot(), 0, "five full slots")
	check(not main.front.new_game(2).is_empty(), "a new game does not take a full slot")
	equal(main.front.replace_game(5), GameFront.IN_PLAY, "the game in play stays")
	_add_pc(main)
	main.front.to_door()
	equal(main.front.replace_game(5, "Fresh"), "", "behind the door, it can go")
	equal([main.front.current_slot(), main.state.machines.size(), main.front.slots()[4].name, main.front.slots()[4].pcs],
			[5, 0, "Fresh", 0], "a new garage with a new name")
	main.front.replace_game(2, "")
	equal([main.front.slots()[1].name, main.front.slots()[2].name], ["Garage 2", "Number 3"], "the others stay")
	_close(main)


func test_a_replace_that_cannot_write_keeps_the_old_game() -> void:
	var main: Main = _open()
	_add_pc(main)
	main.front.to_door()
	# A folder with the name of the temporary file stops the write.
	DirAccess.make_dir_recursive_absolute(SAVES.path_join("slot_1/save.tmp"))
	Engine.print_error_messages = false
	var problem: String = main.front.replace_game(1, "Fresh")
	Engine.print_error_messages = true
	check(not problem.is_empty(), "it says why")
	var info: SaveSlots.Info = main.front.slots()[0]
	equal([info.name, info.pcs, info.is_good, main.front.is_at_door()], ["Garage 1", 1, true, true], "the old game is there")
	_close(main)


func test_the_door_stops_the_game_and_saves_it() -> void:
	var main: Main = _open()
	var seen: Array[bool] = []
	main.front.door_changed.connect(func(is_on: bool) -> void: seen.append(is_on))
	equal(main.front.to_door(), "", "to the door")
	check(main.front.slots()[0].is_good, "the game is saved")
	var hour: int = main.state.hour
	for second: int in 60:
		main.advance(1.0)
	equal(main.state.hour, hour, "the time stops")
	equal(main.front.continue_game(), "", "continue")
	main.advance(0.25)
	main.advance(0.25)
	equal(main.state.hour, hour + 1, "the same game goes on")
	equal(seen, [true, false] as Array[bool], "the door closes and opens")
	_close(main)


func test_a_start_at_the_door_writes_nothing() -> void:
	var main: Main = _open(true)
	equal([main.front.is_at_door(), main.front.current_slot(), main.front.has_save()], [true, 0, false], "no game yet")
	for second: int in 60:
		main.advance(1.0)
	check(main.front.slots().all(func(info: SaveSlots.Info) -> bool: return info.is_empty), "no slot has a file")
	equal(main.front.continue_game(), GameFront.NO_SAVE, "there is nothing to continue")
	equal(main.front.new_game(4, "Mine"), "", "a new game")
	equal([main.front.is_at_door(), main.front.current_slot(), main.front.slots()[3].name], [false, 4, "Mine"], "it is open")
	_close(main)


func test_a_deleted_game_behind_the_door_is_gone() -> void:
	var main: Main = _open()
	main.front.new_game(2)
	main.front.load_game(2)
	main.front.to_door()
	equal(main.front.delete_slot(2), "", "the delete at the door")
	equal(main.front.current_slot(), 0, "no game is in play")
	check(main.front.slots()[1].is_empty, "the slot is empty")
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(main.front.slots()[1].is_empty, "the exit does not bring it back")
	_close(main)


func test_the_button_of_the_window_saves_or_asks() -> void:
	var main: Main = _open()
	main.state.cash = 42.0
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	equal([main.front.slots()[0].cash, main.menu.is_open()], [42.0, false], "a good save, and no question")
	DirAccess.make_dir_recursive_absolute(SAVES.path_join("slot_1/save.tmp"))
	Engine.print_error_messages = false
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	Engine.print_error_messages = true
	check(main.menu.is_open() and main.menu.page.is_asking(), "a failed save asks first")
	check(not main.menu.status().contains("paused and saved"), "and the page does not say that it is saved")
	main.press_escape()
	check(main.menu.is_open() and not main.menu.page.is_asking(), "one step back stays in the game")
	_close(main)


func test_the_newspaper_stops_the_time_until_the_player_continues() -> void:
	var main: Main = _open()
	main.advance(1.0)
	main.state.endings()._end(main.state, "leader")
	main.state._done()
	main.advance(0.0)
	check(main.ending.is_open(), "the page")
	var hour: int = main.state.hour
	main.set_speed(5)
	main.advance(1.0)
	equal(main.state.hour, hour, "no hour runs")
	main.press_escape()
	check(main.ending.is_open() and not main.menu.is_open(), "Esc does not close it")
	main.ending.go_on_pressed.emit()
	main.advance(0.0)
	check(not main.ending.is_open(), "the game goes on")
	main.set_speed(5)
	main.advance(1.0)
	check(main.state.hour > hour, "the hours run again")
	_close(main)


func test_the_last_page_comes_again_with_its_save() -> void:
	var main: Main = _open()
	main.state.endings()._end(main.state, "closed")
	main.advance(0.0)
	check(not main.ending.go_button.visible, "no way to continue")
	main.ending.door_pressed.emit()
	main.advance(0.0)
	check(main.front.is_at_door() and not main.ending.is_open(), "the door")
	equal(main.front.load_game(1), "", "the same game")
	main.advance(0.0)
	equal(main.ending.shown, "closed", "the page is there again")
	equal(main.front.new_game(2), "", "a new game")
	main.advance(0.0)
	check(not main.ending.is_open(), "it has no page")
	_close(main)
