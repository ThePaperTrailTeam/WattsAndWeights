extends TestCase
## The tests remove only the folders that they made.


func test_only_a_folder_of_a_test_can_go() -> void:
	var cache: String = OS.get_cache_dir()
	for folder: String in ["user://test_rack_12", "user://test_rack_12/slot_1", cache.path_join("ww_slots_1_2")]:
		check(is_test_folder(folder), "a folder of a test: " + folder)
	for folder: String in [
		"", ".", "/", "res://", "res://tests", "res://test_x", "user://", "user://slot_1", "user://test_x/../slot_1",
		cache, cache.path_join("other"), OS.get_user_data_dir(), ProjectSettings.globalize_path("res://"),
	]:
		check(not is_test_folder(folder), "not a folder of a test: \"%s\"" % folder)


func test_the_folder_goes_with_all_that_is_in_it() -> void:
	var folder: String = "user://test_remove_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder.path_join("one/two"))
	FileAccess.open(folder.path_join("one/file.txt"), FileAccess.WRITE).store_string("x")
	remove_folder(folder)
	check(not DirAccess.dir_exists_absolute(folder), "the folder is gone")
