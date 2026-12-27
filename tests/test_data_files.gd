extends TestCase
## The mods: folders with changes of the data files.

const FOLDER: String = "user://test_mods"


func test_a_game_with_no_mods_reads_the_files_as_they_are() -> void:
	_end()
	DataFiles.open(FOLDER)
	equal(DataFiles.mods, [] as Array[String], "no folder")
	equal(DataFiles.text(ItemCatalog.FILE), FileAccess.get_file_as_string(ItemCatalog.FILE), "the same text")
	_end()


func test_a_list_gets_new_changed_and_removed_things() -> void:
	var base: Array = [{"id": "a", "price": 1.0, "name": "A"}, {"id": "b", "price": 2.0}]
	var change: Array = [{"id": "a", "price": 5.0}, {"id": "b", "remove": true}, {"id": "c", "price": 3.0}]
	equal(DataFiles.merged(base, change), [{"id": "a", "price": 5.0, "name": "A"}, {"id": "c", "price": 3.0}], "the list")
	equal(base.size(), 2, "the first list does not change")


func test_an_object_gets_the_keys_of_the_change() -> void:
	equal(DataFiles.merged({"a": {"x": 1, "y": 2}, "b": 1, "c": {"z": 1}}, {"a": {"y": 3}, "c": {"remove": true}, "d": [1]}),
			{"a": {"x": 1, "y": 3}, "b": 1, "d": [1]}, "the object")
	equal(DataFiles.merged([1, 2], [3]), [3], "a list with no ids is new")


func test_a_mod_adds_a_part_and_changes_one() -> void:
	_end()
	var before: Catalog = Catalog.load_dir("res://data/parts")
	var old: Part = before.of_type("gpu")[0]
	_write("a_mod/parts/gpu.json", [{"id": old.id, "price": old.base_price + 11.0}])
	var card: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/parts/gpu.json")) as Array)[0].duplicate(true)
	card.merge({"id": "toaster_9000", "name": "Toaster 9000"}, true)
	_write("b_mod/parts/kitchen.json", [card])
	DataFiles.open(FOLDER)
	equal(DataFiles.mods, ["a_mod", "b_mod"] as Array[String], "the mods")
	var catalog: Catalog = Catalog.load_dir("res://data/parts")
	check(catalog.errors.is_empty() and DataFiles.problems.is_empty(), "no problem: %s %s" % [catalog.errors, DataFiles.problems])
	equal(catalog.all().size(), before.all().size() + 1, "one part more")
	equal(catalog.find("toaster_9000").real_name, "Toaster 9000", "the new part")
	near(catalog.find(old.id).base_price, old.base_price + 11.0, 0.001, "the new price")
	equal(catalog.find(old.id).real_name, old.real_name, "the old name")
	_end()


func test_the_last_mod_wins() -> void:
	_end()
	var id: String = Catalog.load_dir("res://data/parts").of_type("gpu")[0].id
	_write("1_first/parts/gpu.json", [{"id": id, "name": "First"}])
	_write("2_second/parts/gpu.json", [{"id": id, "name": "Second"}])
	DataFiles.open(FOLDER)
	equal(Catalog.load_dir("res://data/parts").find(id).real_name, "Second", "the name")
	DataFiles.open(FOLDER, false)
	check(Catalog.load_dir("res://data/parts").find(id).real_name != "Second", "the player turned the mods off")
	_end()


func test_a_bad_file_changes_nothing_and_gives_its_reason() -> void:
	_end()
	_write("bad/items.json", {"a": 1})
	DirAccess.make_dir_recursive_absolute(FOLDER.path_join("worse"))
	var file: FileAccess = FileAccess.open(FOLDER.path_join("worse/items.json"), FileAccess.WRITE)
	file.store_string("[{]")
	file.close()
	DataFiles.open(FOLDER)
	var read: Array = JSON.parse_string(DataFiles.text(ItemCatalog.FILE))
	equal(read, JSON.parse_string(FileAccess.get_file_as_string(ItemCatalog.FILE)), "the items of the game")
	equal(DataFiles.problems.size(), 2, str(DataFiles.problems))
	check(DataFiles.problems[0].begins_with("bad/items.json") and DataFiles.problems[1].contains("line 1"), str(DataFiles.problems))
	_end()


## Each file of the data must come from `DataFiles`, or a mod cannot change it.
func test_no_reader_opens_a_data_file_alone() -> void:
	for folder: String in ["res://sim", "res://ui"]:
		_check_folder(folder)


func _check_folder(folder: String) -> void:
	for name: String in DirAccess.get_directories_at(folder):
		_check_folder(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		if name.ends_with(".gd") and name != "data_files.gd":
			for line: String in FileAccess.get_file_as_string(folder.path_join(name)).split("\n"):
				check(not (line.contains("get_file_as_string(") and line.contains("FILE)")), "%s: %s" % [name, line.strip_edges()])


## Takes the mods of a test away.
func _end() -> void:
	_clear(FOLDER)
	DataFiles.open("")


func _write(path: String, data: Variant) -> void:
	var full: String = FOLDER.path_join(path)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var file: FileAccess = FileAccess.open(full, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_directories_at(folder):
		_clear(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
