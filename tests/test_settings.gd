extends TestCase
## The settings as data, the keys, the wait for a new picture, and what each one changes in the
## game. Each test has its own folder.

const SCENE: String = "res://ui/main.tscn"
const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]},' \
		+ '"delivery":{"fact":"Parts.","dry":["Here."],"absurd":["Boxes."]}}'

static var SAVES: String = "user://test_settings_%d" % OS.get_process_id()


func _open() -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in TYPES:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	return main


## The engine keeps the keys, the frame limit, and the text size, so each test gives them back.
func _close(main: Main) -> void:
	main.settings.reset_keys()
	main.settings.choose("frame_limit", 0)
	main.settings.choose("large_text", false)
	main.free()
	GameSettings.active = null
	remove_folder(SAVES)


func _press(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


# ---------------------------------------------------------------- the data

func test_each_setting_stays_after_a_restart() -> void:
	var settings: GameSettings = GameSettings.open(SAVES)
	var want: Dictionary = {}
	for key: String in GameSettings.CHOICES:
		equal(settings.get(key), GameSettings.CHOICES[key][0], "%s has its usual value" % key)
		want[key] = GameSettings.CHOICES[key][-1]
		check(settings.choose(key, want[key]), "%s takes a value of its list" % key)
	equal([settings.language, settings.choose("language", "xx")], ["en", false], "English, and no unknown language")
	check(settings.choose("language", "sq"), "a language with a file")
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
	equal([settings.language, Language.active.locale], ["sq", "sq"], "the language")
	Language.use(Language.ENGLISH)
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


## Writes a file with these values of the part `game`, and opens it.
func _open_file(values: Dictionary) -> GameSettings:
	var file: ConfigFile = ConfigFile.new()
	for key: String in values:
		file.set_value("game", key, values[key])
	DirAccess.make_dir_recursive_absolute(SAVES)
	file.save(SAVES.path_join(GameSettings.FILE))
	return GameSettings.open(SAVES)


func test_a_new_player_starts_in_the_full_screen() -> void:
	remove_folder(SAVES)
	equal(GameSettings.open(SAVES).window_mode, "full_screen", "with no file")
	GameSettings.active = null


## The older versions wrote "window" also for a player who never selected it.
func test_a_file_of_an_older_version_gets_the_full_screen_one_time() -> void:
	var old: Dictionary = {"scene_move": false, "resolution": Vector2i(1600, 900), "frame_limit": 60, "used_keys": "aw"}
	var others: Callable = func(settings: GameSettings) -> Array:
		return [settings.scene_move, settings.resolution, settings.frame_limit, settings.used_keys]
	for pair: Array in [["window", "full_screen"], ["full_screen", "full_screen"], ["exclusive", "exclusive"]]:
		var settings: GameSettings = _open_file(old.merged({"window_mode": pair[0]}))
		equal(settings.window_mode, pair[1], "an old file with " + pair[0])
		equal(others.call(settings), [false, Vector2i(1600, 900), 60, "aw"], "the other values stay")
	for was_full: bool in [false, true]:
		equal(_open_file(old.merged({"full_screen": was_full})).window_mode, "full_screen", "a file with only the first setting")
	var player: GameSettings = _open_file(old.merged({"window_mode": "window"}))
	player.choose_display("window", Vector2i(1600, 900))
	player = GameSettings.open(SAVES)
	equal(player.window_mode, "window", "after that, the choice of the player stays")
	equal(others.call(player), [false, Vector2i(1600, 900), 60, "aw"], "with the other values")
	player.choose("hints", false)
	equal(GameSettings.open(SAVES).window_mode, "window", "also after a different change")
	GameSettings.active = null
	remove_folder(SAVES)


# ---------------------------------------------------------------- the window

func test_a_window_has_room_and_shows_its_bar() -> void:
	for screen: Array in [[Rect2i(0, 66, 2940, 1846), 64, Vector2i(2560, 1440)], [Rect2i(0, 0, 1920, 1040), 32, Vector2i(1600, 900)],
			[Rect2i(1920, 0, 1366, 728), 32, Vector2i(1229, 623)]]:
		var room: Rect2i = screen[0]
		equal(GameWindow.good_size(room.size, screen[1]), screen[2], "a good size in %s" % room)
		for wanted: Vector2i in [screen[2], Vector2i(1280, 720), Vector2i(3840, 2160)]:
			var area: Rect2i = GameWindow.place_in(room, wanted, screen[1])
			check(room.encloses(area.grow_side(SIDE_TOP, screen[1])), "%s with its bar is in %s: %s" % [wanted, room, area])


func test_the_settings_follow_the_button_of_the_window() -> void:
	var settings: GameSettings = GameSettings.new()
	var window: Window = Window.new()
	var game: GameWindow = GameWindow.new(window, settings)
	check(not game.follow(5.0, Window.MODE_FULLSCREEN, false), "the settings agree")
	check(not game.follow(5.0, Window.MODE_MINIMIZED, false), "a minimized window says nothing")
	check(not game.follow(5.0, Window.MODE_WINDOWED, true), "a new picture waits for its answer")
	check(not game.follow(0.6, Window.MODE_WINDOWED, false), "a change of the mode takes a moment")
	check(not game.follow(0.6, Window.MODE_FULLSCREEN, false) and not game.follow(0.6, Window.MODE_WINDOWED, false), "and the wait starts again")
	check(game.follow(0.6, Window.MODE_WINDOWED, false), "the player used the button")
	equal(settings.window_mode, "window", "the settings know it")
	check(game.follow(1.1, Window.MODE_FULLSCREEN, false) and settings.window_mode == "full_screen", "and the way back")
	settings.window_mode = "exclusive"
	check(not game.follow(5.0, Window.MODE_FULLSCREEN, false), "both are a full screen")
	window.free()
	DirAccess.remove_absolute(GameWindow.START_FILE)


func test_control_command_f_changes_the_full_screen() -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_F
	event.pressed = true
	check(not GameWindow.is_swap_key(event), "the letter alone is a letter")
	event.meta_pressed = true
	check(not GameWindow.is_swap_key(event), "Command+F is a different key")
	event.ctrl_pressed = true
	check(GameWindow.is_swap_key(event), "Control+Command+F is the key of the system")
	event.echo = true
	check(not GameWindow.is_swap_key(event), "a key that stays down works one time")
	event.echo = false
	event.pressed = false
	check(not GameWindow.is_swap_key(event), "and its end does nothing")
	var window: Window = Window.new()
	var game: GameWindow = GameWindow.new(window, GameSettings.new())
	window.mode = Window.MODE_WINDOWED
	game.swap()
	equal(window.mode, Window.MODE_FULLSCREEN, "a window becomes a full screen")
	game.swap()
	equal(window.mode, Window.MODE_WINDOWED, "and a full screen becomes a window")
	window.free()


func test_the_next_start_knows_the_mode_before_the_window_opens() -> void:
	var settings: GameSettings = GameSettings.new()
	settings.window_mode = "window"
	var window: Window = Window.new()
	GameWindow.new(window, settings).remember()
	var file: ConfigFile = ConfigFile.new()
	file.load(GameWindow.START_FILE)
	equal(file.get_section_keys("display"), PackedStringArray(["window/size/mode.template"]), "only for a download")
	equal(file.get_value("display", "window/size/mode.template"), Window.MODE_WINDOWED, "the mode")
	equal(ProjectSettings.get_setting("application/config/project_settings_override"), GameWindow.START_FILE, "the engine reads this file")
	equal(ProjectSettings.get_setting("display/window/size/mode.template"), Window.MODE_FULLSCREEN, "with no file, a download has the full screen")
	window.free()
	DirAccess.remove_absolute(GameWindow.START_FILE)


func test_the_page_shows_only_sizes_that_the_screen_has() -> void:
	equal(GameSettings.resolutions(Vector2i(1600, 900)),
			[Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900)] as Array[Vector2i], "a small screen")
	equal(GameSettings.choices("interface_size")[0], 75, "from the smallest")
	equal(GameSettings.choices("interface_size")[-1], 200, "to the largest")


# ---------------------------------------------------------------- the picture

func test_a_new_picture_goes_back_with_no_answer() -> void:
	var settings: GameSettings = GameSettings.new()
	var shown: Array = []
	settings.window_mode = "window"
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


## A player of an older game can have H for a different action. The hall does not take it away.
func test_the_key_of_the_hall_gives_way_to_a_key_of_the_player() -> void:
	var settings: GameSettings = GameSettings.new()
	equal(KeyMap.codes("scene_hall", settings.keys), [KEY_H] as Array[int], "the usual key")
	equal(settings.choose_key("scene_rack", KEY_H), "", "H for the rack")
	equal(KeyMap.codes("scene_hall", settings.keys), [KEY_J] as Array[int], "the next one")
	KeyMap.use(settings.keys)
	var event: InputEventKey = _press(KEY_H)
	check(event.is_action("scene_rack") and not event.is_action("scene_hall"), "H leads to the rack only")
	check(_press(KEY_J).is_action("scene_hall"), "J leads to the hall")
	KeyMap.use({} as Dictionary[String, int])
	equal(settings.choose_key("scene_hall", KEY_U), "", "a choice of the player")
	check(settings.choose_key("scene_garage", KEY_U) != "", "and it has one action")


func test_a_new_key_works_at_once_and_the_old_one_does_not() -> void:
	var main: Main = _open()
	main.show_scene("garage")
	equal(main.settings.choose_key("scene_rack", KEY_R), "", "R for the rack")
	main.handle_key(_press(KEY_W), false)
	equal(main.scene_name, "garage", "W does nothing")
	main.handle_key(_press(KEY_R), false)
	equal(main.scene_name, "rack", "R leads to the rack")
	main.settings.choose_key("speed_pause", KEY_P)
	check(main.status_bar._speed_text(0).contains("(P)"), "the texts name the new key")
	main.settings.reset_keys()
	main.show_scene("garage")
	main.handle_key(_press(KEY_W), false)
	equal(main.scene_name, "rack", "the standard key is back")
	check(main.status_bar._speed_text(0).contains("(Space)"), "in the texts too")
	_close(main)


# ---------------------------------------------------------------- the game

func test_the_player_selects_what_pauses_the_game() -> void:
	var main: Main = _open()
	equal(main.state.buy("gpu"), "", "a part")
	main.set_speed(2)
	main.state.happened.emit({"type": "delivery", "hour": 1, "count": 1, "names": "a card"})
	equal(main.clock.index, 2, "a delivery does not pause at the start")
	main.settings.choose_pause("delivery", true)
	main.state.happened.emit({"type": "delivery", "hour": 1, "count": 1, "names": "a card"})
	equal(main.clock.index, 0, "now it does")
	main.settings.choose_pause("breaker_tripped", false)
	main.set_speed(5)
	main.state.happened.emit({"type": "breaker_tripped", "hour": 1, "watts": 1, "limit": 1})
	equal(main.clock.index, 2, "a trip only slows the time")
	_close(main)


func test_only_the_first_dead_parts_slow_the_time() -> void:
	var main: Main = _open()
	for count: int in Main.FIRST_FAULTS + 1:
		main.set_speed(5)
		main.state.happened.emit({
			"type": "pc_fault", "hour": 1, "machine": "Rack PC", "machine_id": 1, "part": "A card", "has_spare": false})
		equal(main.clock.index, 2 if count < Main.FIRST_FAULTS else 5, "the dead part %d" % (count + 1))
	_close(main)


func test_the_time_between_two_saves() -> void:
	var main: Main = _open()
	main.settings.choose("save_seconds", 60)
	for second: int in 59:
		main.advance(1.0)
	main.advance(0.0)
	check(not main.front.has_save(), "no save after 59 seconds")
	main.advance(2.0)
	main.advance(2.0)
	main.advance(0.0)
	check(main.front.has_save(), "a save after one minute")
	_close(main)


func test_the_hints_can_go_away_but_not_the_warnings() -> void:
	var main: Main = _open()
	main.show_scene("garage")
	check(not main.guide.text().is_empty() and not main.key_hints.letters.is_empty(), "a new player gets help")
	main.settings.choose("hints", false)
	equal([main.guide.text(), main.stage.room.note_text(), main.key_hints.letters.size()], ["", "", 0], "no help")
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.step, "breaker", "a warning still comes")
	_close(main)


func test_less_motion_is_stronger_than_the_motion_of_the_view() -> void:
	var main: Main = _open()
	check(main.stage.room.motion, "the view moves")
	main.settings.choose("less_motion", true)
	check(not main.stage.room.motion and main.settings.scene_move, "it is still, and the other setting stays")
	var saver: OsSaver = main.scenes["computer"].desktop.saver
	saver.idle = 9999.0
	saver.advance(1.0)
	check(not saver.is_on, "no screen saver starts")
	main.settings.choose("less_motion", false)
	check(main.stage.room.motion, "the motion is back")
	main.settings.choose("scene_move", false)
	check(not main.stage.room.motion, "the first setting alone also works")
	_close(main)


func test_the_frame_limit_works_at_once() -> void:
	var main: Main = _open()
	main.settings.choose("frame_limit", 60)
	equal(Engine.max_fps, 60, "the engine has it")
	_close(main)
	equal(Engine.max_fps, 0, "no limit again")


func test_large_text_raises_only_small_text() -> void:
	var main: Main = _open()
	var paper: Theme = PaperTheme.build()
	var usual: int = paper.get_font_size("font_size", "SmallLabel")
	var title: int = paper.get_font_size("font_size", "TitleLabel")
	var font: Font = ArtFonts.sans()
	var wide: float = Ink.width_of(font, "750 W", 13)
	main.settings.choose("large_text", true)
	equal(paper.get_font_size("font_size", "SmallLabel"), usual + TextSize.MORE, "a small text of the paper")
	equal(paper.get_font_size("font_size", "TitleLabel"), title, "a title keeps its size")
	check(Ink.width_of(font, "750 W", 13) > wide, "a text that a control draws")
	main.settings.choose("large_text", true)
	TextSize.fill(paper)
	equal(paper.get_font_size("font_size", "SmallLabel"), usual + TextSize.MORE, "it does not grow two times")
	main.settings.choose("large_text", false)
	equal(paper.get_font_size("font_size", "SmallLabel"), usual, "and it goes back")
	_close(main)


func test_each_place_has_a_largest_interface() -> void:
	for place: String in ["computer", "workshop", "rack", "garage", "door", "clipboard"]:
		near(InterfaceSize.factor(75, place), 0.75, 0.001, "a small one works at the %s" % place)
		near(InterfaceSize.factor(200, place), InterfaceSize.LARGEST[place] / 100.0, 0.001, "the largest one at the %s" % place)
