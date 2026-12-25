extends TestCase
## The settings of the program for its start.


func test_the_program_shows_the_door_from_its_first_picture() -> void:
	equal(ProjectSettings.get_setting("application/run/main_scene"), "res://ui/start.tscn", "the first scene")
	check(ResourceLoader.exists(StartScreen.GAME), "it finds the game")
	# The engine draws this file before the first script runs.
	equal(ProjectSettings.get_setting("application/boot_splash/image"), LoadingScreen.PICTURE.resource_path, "one picture")
	equal(ProjectSettings.get_setting("application/boot_splash/stretch_mode"), RenderingServer.SPLASH_STRETCH_MODE_KEEP_HEIGHT,
			"it keeps the height of the window, as the camera of the door does")
	check((ProjectSettings.get_setting("application/boot_splash/bg_color") as Color).is_equal_approx(Tone.NIGHT_0), "one color at its sides")


## A line about the first start must be true. The cache of the engine tells which start this is.
func test_a_cache_that_this_start_made_is_a_first_start() -> void:
	var folder: String = "user://test_start_%d" % OS.get_process_id()
	var now: float = Time.get_unix_time_from_system()
	check(not StartScreen.has_new_file(folder, now), "no folder")
	DirAccess.make_dir_recursive_absolute(folder.path_join("one/two"))
	check(not StartScreen.has_new_file(folder, now), "an empty folder")
	var file: FileAccess = FileAccess.open(folder.path_join("one/two/program.cache"), FileAccess.WRITE)
	file.store_string("x")
	file.close()
	check(StartScreen.has_new_file(folder, now), "the engine made a file in this start")
	check(not StartScreen.has_new_file(folder, now + 100.0), "the file is older than this start")
	remove_folder(folder)
