extends TestCase
## The settings as data, the keys, the wait for a new picture, and what each one changes in the
## game. Each test has its own folder.


static var SAVES: String = "user://test_settings_%d" % OS.get_process_id()


# ---------------------------------------------------------------- the data

func test_each_setting_stays_after_a_restart() -> void:
	var settings: GameSettings = GameSettings.open(SAVES)
	var want: Dictionary = {}
	for key: String in GameSettings.CHOICES:
		equal(settings.get(key), GameSettings.CHOICES[key][0], "%s has its usual value" % key)
		want[key] = GameSettings.CHOICES[key][-1]
		check(settings.choose(key, want[key]), "%s takes a value of its list" % key)
	settings.choose_display("exclusive", Vector2i(1920, 1080))
	settings.choose_pause("breaker_tripped", false)
	settings.choose_pause("delivery", true)
	settings.choose_volume("music", 0.3)
	equal(settings.choose_key("scene_rack", KEY_R), "", "a new key")
	settings = GameSettings.open(SAVES)
	for key: String in want:
		equal(settings.get(key), want[key], "%s stays" % key)
	equal([settings.resolution, settings.pauses, settings.keys, settings.volumes["music"]],
			[Vector2i(1920, 1080), ["delivery"], {"scene_rack": KEY_R}, 0.3], "and the others")
	GameSettings.active = null
	remove_folder(SAVES)


func test_a_wrong_value_is_refused() -> void:
	var settings: GameSettings = GameSettings.new()
	var seen: Array[String] = []
	settings.changed.connect(func(key: String) -> void: seen.append(key))
	for pair: Array in [["interface_size", 500], ["interface_size", "100"], ["vertical_sync", 1],
			["frame_limit", 61], ["window_mode", "door"], ["no_such_setting", true]]:
		check(not settings.choose(pair[0], pair[1]), "%s = %s" % pair)
	check(not settings.choose_pause("rain", true) and not settings.choose_volume("rain", 1.0), "unknown names")
	check(not settings.choose_volume("music", NAN) and not settings.choose_display("window", Vector2i(3, 4)), "unknown sizes")
	equal(seen, [] as Array[String], "nobody hears of a change")
	settings.choose("hints", true)
	equal(seen, [] as Array[String], "the same value is no change")
	settings.choose("hints", false)
	equal(seen, ["hints"] as Array[String], "one change")


func test_a_damaged_file_gives_the_usual_values() -> void:
	var file: ConfigFile = ConfigFile.new()
	for key: String in GameSettings.CHOICES:
		file.set_value("game", key, "?")
	file.set_value("game", "resolution", Vector2i(7, 7))
	file.set_value("game", "pauses", ["rain", 3])
	file.set_value("keys", "scene_rack", KEY_ESCAPE)
	file.set_value("keys", "scene_garage", KEY_W)
	DirAccess.make_dir_recursive_absolute(SAVES)
	file.save(SAVES.path_join(GameSettings.FILE))
	var settings: GameSettings = GameSettings.open(SAVES)
	for key: String in GameSettings.CHOICES:
		equal(settings.get(key), GameSettings.CHOICES[key][0], key)
	equal([settings.resolution, settings.pauses, settings.keys], [Vector2i.ZERO, [], {}], "the others")
	GameSettings.active = null
	remove_folder(SAVES)


func test_the_full_screen_of_an_older_version_stays() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("game", "full_screen", true)
	file.set_value("game", "scene_move", false)
	DirAccess.make_dir_recursive_absolute(SAVES)
	file.save(SAVES.path_join(GameSettings.FILE))
	var settings: GameSettings = GameSettings.open(SAVES)
	equal([settings.window_mode, settings.full_screen, settings.scene_move], ["full_screen", true, false], "its values")
	GameSettings.active = null
	remove_folder(SAVES)


func test_the_page_shows_only_sizes_that_the_screen_has() -> void:
	equal(GameSettings.resolutions(Vector2i(1600, 900)),
			[Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900)] as Array[Vector2i], "a small screen")
	equal(GameSettings.choices("interface_size")[0], 75, "from the smallest")
	equal(GameSettings.choices("interface_size")[-1], 200, "to the largest")


# ---------------------------------------------------------------- the picture

func test_a_new_picture_goes_back_with_no_answer() -> void:
	var settings: GameSettings = GameSettings.new()
	var shown: Array = []
	var trial: DisplayTrial = DisplayTrial.new(settings,
			func(mode: String, size: Vector2i) -> void: shown.append([mode, size]),
			func() -> Vector2i: return Vector2i(1111, 777))
	check(trial.start("exclusive", Vector2i(1920, 1080)), "a trial")
	equal([trial.is_waiting(), trial.seconds_left(), settings.window_mode], [true, 15, "window"], "the settings wait")
	trial.advance(14.9)
	check(trial.is_waiting() and trial.seconds_left() == 1, "the last second")
	trial.advance(0.2)
	check(not trial.is_waiting(), "the wait ends")
	equal(shown, [["exclusive", Vector2i(1920, 1080)], ["window", Vector2i(1111, 777)]], "the old picture is back, with the size that the player gave it")
	trial.keep()
	equal(settings.window_mode, "window", "a late answer does nothing")
	trial.start("full_screen", Vector2i.ZERO)
	trial.start("exclusive", Vector2i.ZERO)
	trial.keep()
	trial.advance(60.0)
	equal([settings.window_mode, shown.size()], ["exclusive", 4], "the player keeps the last one")
	check(not trial.start("door", Vector2i.ZERO) and not trial.start("window", Vector2i(1, 1)), "no such picture")


# ---------------------------------------------------------------- the keys

func test_one_key_has_one_action() -> void:
	var settings: GameSettings = GameSettings.new()
	check(settings.choose_key("scene_rack", KEY_A).contains("Go to the PC"), "A has a work already")
	check(settings.choose_key("scene_rack", KEY_KP_ADD) != "", "a key of the keypad too")
	check(settings.choose_key("scene_rack", KEY_3) != "", "and a number")
	for code: int in [KEY_ESCAPE, KEY_TAB, KEY_ENTER, KEY_UP, KEY_SHIFT, KEY_NONE]:
		check(settings.choose_key("scene_rack", code) != "", "the menus need %s" % KeyMap.name_of(code))
	check(settings.choose_key("no_such_action", KEY_R) != "", "no such action")
	equal(settings.keys, {} as Dictionary[String, int], "nothing changed")
	equal(settings.choose_key("scene_rack", KEY_R), "", "R is free")
	check(settings.choose_key("scene_computer", KEY_R) != "", "and now it is not")
	equal(settings.choose_key("scene_computer", KEY_W), "", "but W is free")
	equal(settings.choose_key("speed_up", KEY_E), "", "a different key for faster")
	equal(KeyMap.codes("speed_up", settings.keys), [KEY_E, KEY_KP_ADD] as Array[int], "the keypad stays")


func test_the_standard_keys_have_no_conflict() -> void:
	var seen: Dictionary[int, String] = {}
	for action: String in KeyMap.ACTIONS:
		for code: int in KeyMap.codes(action, {}):
			check(not seen.has(code), "%s is in %s and in %s" % [KeyMap.name_of(code), action, seen.get(code, "")])
			seen[code] = action
	for action: String in InputMap.get_actions():
		check(action.begins_with("ui_") or KeyMap.ACTIONS.has(action), "the page has %s" % action)
