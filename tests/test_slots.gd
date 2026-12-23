extends TestCase
## The five save slots, and the way of an old save into slot 1. Each test has its own folder.

const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]
const OLD_SAVE: String = "res://tests/data/save_v3.json"

var _folder: String
var _slots: SaveSlots


func _init() -> void:
	_folder = OS.get_cache_dir().path_join("ww_slots_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_slots = SaveSlots.new(_folder)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		remove_folder(_folder)


func _catalog() -> Catalog:
	var catalog: Catalog = Catalog.new()
	for type: String in TYPES:
		catalog.add(TestParts.make(type, {"launch": "2019-01-01", "price": 33.3}))
	catalog.add(TestParts.make("gpu", {"id": "gpu_2", "launch": "2019-01-01", "price": 55.5}))
	return catalog


func _game(pcs: int, hours: int) -> GameState:
	var state: GameState = GameState.create(_catalog(), 7)
	for index: int in pcs:
		var build: PcBuild = PcBuild.new()
		for type: String in TYPES:
			state.inventory.append(type)
			build.place(state.catalog.find(type))
		equal(state.assemble(build, "Rig"), "", "a PC")
	for hour: int in hours:
		state.step_hour()
	return state


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_folder.path_join(path).get_base_dir())
	var out: FileAccess = FileAccess.open(_folder.path_join(path), FileAccess.WRITE)
	out.store_string(text)
	out.close()


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(_folder.path_join(path))


## Sets the time of a save, as if the player saved at that time.
func _set_time(number: int, time: int) -> void:
	var path: String = "slot_%d/save.json" % number
	var text: String = _read(path)
	_write(path, '{"saved_at":%d,%s' % [time, text.substr(text.find('"sha256"'))])


# ---------------------------------------------------------------- the list

func test_a_new_folder_has_five_empty_slots() -> void:
	_slots.open()
	equal(_slots.notice, "", "nothing to say")
	var list: Array[SaveSlots.Info] = _slots.list()
	equal(list.map(func(info: SaveSlots.Info) -> int: return info.number), [1, 2, 3, 4, 5], "five slots")
	check(list.all(func(info: SaveSlots.Info) -> bool: return info.is_empty and not info.is_good), "all are empty")
	equal([_slots.first_empty(), _slots.newest().size()], [1, 0], "the first one is free")


func test_the_list_shows_the_values_of_each_game() -> void:
	var state: GameState = _game(2, 24 * 40)
	state.cash = 1234.56
	var before: int = floori(Time.get_unix_time_from_system())
	equal(_slots.store(3).save(state), "", "a save")
	equal(_slots.rename(3, "  The cold garage  "), "", "a name")
	var info: SaveSlots.Info = _slots.look(3)
	equal([info.number, info.name, info.is_empty, info.is_good, info.reason],
			[3, "The cold garage", false, true, ""], "the slot")
	equal([info.hour, info.date, info.cash, info.pcs], [960, state.date_text(), 1234.56, 2], "the game")
	check(info.saved_at >= before and info.saved_at <= before + 60, "the time of the save")
	equal(_slots.first_empty(), 1, "the other slots are free")
	equal(_slots.rename(3, ""), "", "no name")
	equal(_slots.look(3).name, "Garage 3", "the usual name")


func test_the_newest_slot_comes_first() -> void:
	for pair: Array in [[1, 500], [2, 900], [4, 700]]:
		_slots.store(pair[0]).save(_game(0, pair[0]))
		_set_time(pair[0], pair[1])
	equal(_slots.newest().map(func(info: SaveSlots.Info) -> int: return info.number), [2, 4, 1], "the order")
	_write("slot_2/save.json", "{")
	equal(_slots.newest()[0].number, 4, "a damaged slot is not one of them")


func test_a_bad_slot_shows_its_reason_and_the_others_work() -> void:
	for number: int in [1, 2, 3, 4]:
		_slots.store(number).save(_game(1, number))
	_write("slot_1/save.json", _read("slot_1/save.json").replace('"hour":1', '"hour":9'))
	_write("slot_2/save.json", '{"version":999,"state":{},"sha256":""}')
	_slots.store(3).save(_game(1, 30))
	_write("slot_3/save.json", "")
	var list: Array[SaveSlots.Info] = _slots.list()
	check(not list[0].is_good and list[0].reason.contains("damaged"), "a changed file: " + list[0].reason)
	check(not list[1].is_good and list[1].reason.contains("newer version"), "a newer one: " + list[1].reason)
	check(list[2].is_good and list[2].reason.contains("backup"), "the backup is good: " + list[2].reason)
	equal(list[2].hour, 3, "it is the older one")
	check(list[3].is_good and list[3].reason.is_empty(), "the next slot works")
	check(not list[0].is_empty and _slots.first_empty() == 5, "a bad slot is not free")


func test_a_delete_empties_only_its_slot() -> void:
	for number: int in [1, 2]:
		_slots.store(number).save(_game(0, number))
		_slots.store(number).save(_game(0, number))
	_slots.rename(1, "Old")
	equal(_slots.delete(1), "", "the delete")
	check(_slots.look(1).is_empty and _slots.look(1).name == "Garage 1", "it is empty, with no name")
	check(_slots.look(2).is_good, "the other one stays")
	equal(_slots.delete(1), "", "an empty slot is no fault")
	for number: int in [0, 6, -1]:
		check(_slots.delete(number) != "" and _slots.rename(number, "x") != "", "there is no slot %d" % number)


# ---------------------------------------------------------------- the old save

func test_an_old_save_becomes_slot_1_with_all_its_files() -> void:
	var text: String = FileAccess.get_file_as_string(OLD_SAVE)
	_write("save.json", text)
	_write("save.bak", text + "\n")
	_write("save.v1.bak", "an older one")
	_write("settings.cfg", "[game]\n")
	_slots.open()
	equal(_slots.notice, "", "no fault")
	equal(_read("slot_1/save.json"), text, "the save")
	equal(_read("slot_1/save.bak"), text + "\n", "its backup")
	equal(_read("slot_1/save.v1.bak"), "an older one", "and the copy of an older version")
	check(not FileAccess.file_exists(_folder.path_join("slot_1/settings.cfg")), "the settings are for all slots")
	equal(_read("save.json"), text, "the old file stays")
	var info: SaveSlots.Info = _slots.look(1)
	equal([info.is_good, info.hour, info.pcs], [true, 800, 8], "the list knows it")
	check(info.saved_at > 0, "its time is the time of the file")
	var old: GameState = SaveStore.new(_folder).load_latest(_catalog())
	var new: GameState = _slots.store(1).load_latest(_catalog())
	equal(new.to_dict(), old.to_dict(), "all values")


func test_the_old_save_moves_only_one_time() -> void:
	_write("save.json", FileAccess.get_file_as_string(OLD_SAVE))
	_slots.open()
	var state: GameState = _slots.store(1).load_latest(_catalog())
	state.step_hour()
	_slots.store(1).save(state)
	_slots.open()
	equal(_slots.look(1).hour, 801, "the next start keeps the new save")
	_slots.delete(1)
	_slots.open()
	check(_slots.look(1).is_empty, "a slot that the player deleted stays empty")


func test_a_move_that_fails_keeps_the_old_save_in_play() -> void:
	_write("save.json", FileAccess.get_file_as_string(OLD_SAVE))
	# A folder inside the place of the copy stops the move.
	_write("slot_1.new/folder/file", "x")
	_slots.open()
	check(_slots.notice.contains("cannot move the old save"), "the player knows: " + _slots.notice)
	equal(_slots.look(1).hour, 800, "slot 1 is the old save")
	var state: GameState = _slots.store(1).load_latest(_catalog())
	state.step_hour()
	equal(_slots.store(1).save(state), "", "the game goes on")
	check(_slots.delete(1) != "", "no delete of the old files")
	equal(SaveStore.new(_folder).load_latest(_catalog()).hour, 801, "the save is at its old place")
	remove_folder(_folder.path_join("slot_1.new"))
	_slots.open()
	equal(_slots.notice, "", "the next start can move it")
	equal([_slots.folder_of(1), _slots.look(1).hour], [_folder.path_join("slot_1"), 801], "with the last hour")


func test_a_damaged_old_save_goes_to_slot_1_and_blocks_nothing() -> void:
	_write("save.json", "{")
	_slots.open()
	var info: SaveSlots.Info = _slots.look(1)
	check(not info.is_empty and not info.is_good and info.reason.contains("damaged"), info.reason)
	equal(_slots.first_empty(), 2, "a new game has a place")
