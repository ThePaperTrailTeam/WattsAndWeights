extends TestCase
## The pages of the clipboard: what each one shows, what its lines do, and the questions.

const SCENE: String = "res://ui/main.tscn"
const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "gpu", "psu"]
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'

static var SAVES: String = "user://test_menu_%d" % OS.get_process_id()

var _main: Main
var _board: MenuBoard


func _open() -> void:
	var catalog: Catalog = Catalog.new()
	for type: String in TYPES:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	_main = (load(SCENE) as PackedScene).instantiate() as Main
	_main.catalog = catalog
	_main.deck = TextDeck.from_text(TEXTS)
	_main.save_folder = SAVES
	_main.starts_at_door = false
	_main.start()
	_main.advance(0.0)
	_board = MenuBoard.new(_main.front, _main.settings, _main.display)


func _close() -> void:
	_board.free()
	_main.free()
	Language.use(Language.ENGLISH)
	remove_folder(SAVES)


## The first part of the page with these words at its start, or null.
func _part(words: String) -> Control:
	for child: Node in _board.page.find_children("*", "Control", true, false):
		if (child is PaperChoice or child is PaperValue or child is PaperRuler) \
				and str(child.get("caption")).begins_with(words):
			return child as Control
	return null


func _select(words: String) -> void:
	var line: PaperChoice = _part(words) as PaperChoice
	check(line != null, "the page %s has the line %s" % [_board.page_id(), words])
	if line != null:
		check(not line.disabled, "the line %s works" % words)
		line.pressed.emit()


func _words() -> String:
	var found: PackedStringArray = PackedStringArray()
	for child: Node in _board.page.find_children("*", "Label", true, false):
		found.append((child as Label).text)
	return "\n".join(found)


func _question() -> String:
	var found: Array[Node] = _board.page.find_children("*", "PaperQuestion", true, false)
	return "" if found.is_empty() else (found[0] as PaperQuestion).text_label.text


## Puts a folder where the temporary file must be, so that no save can go into the slot.
func _block(number: int) -> void:
	DirAccess.make_dir_recursive_absolute(SAVES.path_join("slot_%d/save.tmp" % number))


func _damage(number: int) -> void:
	for file: String in ["save.json", "save.bak"]:
		var out: FileAccess = FileAccess.open(SAVES.path_join("slot_%d/%s" % [number, file]), FileAccess.WRITE)
		out.store_string("{")
		out.close()


func test_the_pause_says_that_it_is_saved_only_after_a_good_save() -> void:
	_open()
	_board.open_pause(_main.front.save_now())
	check(_words().contains("The game is paused and saved."), "a good save")
	_block(1)
	Engine.print_error_messages = false
	_select("Save")
	Engine.print_error_messages = true
	check(not _words().contains("paused and saved") and _words().contains("it is not saved. The game cannot write"),
			"a failed save says why: " + _words())
	DirAccess.remove_absolute(SAVES.path_join("slot_1/save.tmp"))
	_select("Save")
	check(_words().contains("The game is paused and saved."), "the next one is good")
	_select("Continue")
	check(not _board.is_open(), "the clipboard goes away")
	_close()


func test_each_step_back_goes_one_page_back() -> void:
	_open()
	_board.open_pause(_main.front.save_now())
	_select("Load")
	_select("1  Garage 1")
	equal(_board.page_id(), "slot", "the page of a slot")
	_select("Rename")
	_board.go_back()
	_board.go_back()
	equal(_board.page_id(), "load", "two steps back")
	_board.go_back()
	equal(_board.page_id(), "pause", "the first page")
	check(_words().contains("The game is paused and saved."), "it still says that the game is saved")
	_board.go_back()
	check(not _board.is_open(), "and then nothing")
	_close()


func test_an_empty_slot_says_only_that() -> void:
	_open()
	_main.front.new_game(2, "Second try")
	_main.state.hour = 300
	_main.front.save_now()
	_board.open_page("load")
	var empty: PaperChoice = _part("3  Empty") as PaperChoice
	equal([empty.disabled, empty.reason, empty.detail], [true, "", ""], "no reason and no detail")
	var line: PaperChoice = _part("2  Second try") as PaperChoice
	check(line.detail.contains("day 13.") and not line.detail.contains("300"), "the day of the game: " + line.detail)
	check(line.detail.contains("0 PCs. Saved 2"), "the PCs and the time: " + line.detail)
	check(line.detail.contains("This game is in play."), "the game in play")
	_close()


func test_a_slot_gets_a_new_name_and_goes_away_after_a_question() -> void:
	_open()
	_main.front.new_game(2)
	_board.open_page("load")
	_select("2  Garage 2")
	_select("Rename")
	equal([_board.field.text, _board.field.max_length], ["Garage 2", SaveSlots.NAME_LETTERS], "the name of now")
	_board.field.text = "Shed"
	_select("Use this name")
	check(_board.page_id() == "slot" and _words().contains("Shed"), "back at the slot with its new name")
	equal((_part("Delete") as PaperChoice).reason, GameFront.IN_PLAY, "the game in play does not go away")
	_main.front.to_door()
	_board.open_page("load")
	_select("2  Shed")
	_select("Delete")
	check(_question().contains("Delete Shed in slot 2?"), "a question: " + _question())
	_board.go_back()
	check(not _main.front.slots()[1].is_empty, "one step back deletes nothing")
	_select("Delete")
	_select("Delete it")
	check(_main.front.slots()[1].is_empty, "the slot is empty")
	equal(_board.page_id(), "load", "back at the list")
	check(_part("2  Empty") != null, "the list shows it")
	_close()


func test_a_damaged_save_says_why_and_can_only_go_away() -> void:
	_open()
	_main.front.save_now()
	_main.front.new_game(2)
	_main.front.save_now()
	_damage(1)
	_board.open_page("load")
	var line: PaperChoice = _part("1  Garage 1") as PaperChoice
	check(line.detail.contains("damaged") and not line.detail.contains("day"), "the reason: " + line.detail)
	_select("1  Garage 1")
	check((_part("Load") as PaperChoice).disabled, "it does not load")
	_select("Delete")
	_select("Delete it")
	check(_main.front.slots()[0].is_empty, "it goes away")
	_close()


func test_a_load_with_no_good_save_asks_first() -> void:
	_open()
	_main.front.save_now()
	_main.front.new_game(2)
	_main.state.cash += 5.0
	_main.state.changed.emit()
	_block(2)
	var state: GameState = _main.state
	Engine.print_error_messages = false
	_board.open_page("load")
	_select("1  Garage 1")
	_select("Load")
	Engine.print_error_messages = true
	check(_question().contains("not saved") and _main.state == state, "a question: " + _question())
	_board.go_back()
	equal(_main.front.current_slot(), 2, "one step back keeps the game")
	Engine.print_error_messages = false
	_select("Load")
	Engine.print_error_messages = true
	_select("Load it")
	equal([_main.front.current_slot(), _board.is_open()], [1, false], "after the answer, it loads")
	_close()


func test_a_new_game_takes_the_first_empty_slot() -> void:
	_open()
	_main.front.to_door()
	_board.open_new_game()
	check(_words().contains("slot 2"), "slot 1 has a game: " + _words())
	_board.field.text = "Mine"
	_select("Start")
	equal([_main.front.current_slot(), _main.front.slots()[1].name, _board.is_open()], [2, "Mine", false], "it starts")
	_close()


func test_the_player_selects_the_kind_of_a_new_game() -> void:
	_open()
	_main.front.to_door()
	_board.open_new_game()
	check(_words().contains("$850"), "the story is first: " + _words())
	_board.field.text = "Mine"
	_board._on_changed("kind", GameSetup.CHALLENGE)
	_board._on_changed("challenge", "sun")
	equal(_board.field.text, "Mine", "the name stays")
	check(_words().contains("Goal: a profit of $%d a day" % HouseRules.CHALLENGES["sun"]["profit"]), "the goal: " + _words())
	_board.field.text = ""
	_select("Start")
	equal([_main.state.rules().challenge, _main.front.slots()[1].name], ["sun", "Only the sun"], "the challenge")
	_main.front.to_door()
	_board.open_new_game()
	_board._on_changed("kind", GameSetup.SANDBOX)
	_board._on_changed("year", 2022)
	_board._on_changed("place", Site.OFFICE)
	_board._on_changed("has_faults", false)
	_select("Start")
	equal([_main.state.iso_date(), _main.state.has_office(), _main.state.rules().has_faults], ["2022-01-01", true, false], "a free game")
	_close()


func test_each_challenge_has_its_words() -> void:
	for id: String in HouseRules.CHALLENGES:
		for part: String in ["name", "about"]:
			check(NewGamePage.challenge_text(id, part) != id, "%s: %s" % [id, part])
		check(NewGamePage.challenge_text(id, "name").length() <= SaveSlots.NAME_LETTERS, id)


func test_with_five_full_slots_a_question_comes_before_a_replace() -> void:
	_open()
	for number: int in range(2, 6):
		_main.front.new_game(number, "Number %d" % number)
	_main.front.to_door()
	_board.open_new_game()
	equal(_board.page_id(), "new", "the player selects a slot")
	_select("3  Number 3")
	_board.field.text = "Fresh"
	_select("Start")
	check(_question().contains("in the place of Number 3"), "the question: " + _question())
	_board.go_back()
	equal([_main.front.slots()[2].name, _main.front.is_at_door()], ["Number 3", true], "no answer changes nothing")
	equal(_board.field.text, "Fresh", "the name stays on the page")
	_select("Start")
	_select("Start the new game")
	equal([_main.front.current_slot(), _main.front.slots()[2].name], [3, "Fresh"], "the new game has the slot")
	_close()


func test_a_new_game_that_cannot_write_stays_on_its_page() -> void:
	_open()
	_main.front.to_door()
	var out: FileAccess = FileAccess.open(SAVES.path_join("slot_2"), FileAccess.WRITE)
	out.store_string("no folder")
	out.close()
	_board.open_new_game()
	_board.field.text = "Mine"
	Engine.print_error_messages = false
	_select("Start")
	Engine.print_error_messages = true
	check(_board.is_open() and _words().contains("cannot write"), "it says why: " + _words())
	equal([_board.field.text, _main.front.is_at_door()], ["Mine", true], "nothing changed")
	_close()


func test_quit_asks_only_after_a_failed_save() -> void:
	_open()
	_block(1)
	Engine.print_error_messages = false
	_board.open_pause(_main.front.save_now())
	_select("Quit")
	Engine.print_error_messages = true
	check(_question().contains("cannot write") and _question().contains("Quit without a save?"), "the question: " + _question())
	_board.go_back()
	check(_board.is_open() and _board.page_id() == "pause", "no answer stays in the game")
	check(_words().contains("it is not saved. The game cannot write"), "and the page says that it is not saved: " + _words())
	_board.go_back()
	_board.ask_quit("The disk is full.")
	check(_board.is_open() and _question().contains("The disk is full."), "the button of the window can also ask")
	_close()


func test_each_setting_has_a_line() -> void:
	_open()
	# Only a window has a resolution.
	_main.settings.window_mode = "window"
	var ids: Array = []
	_board.page.changed.connect(func(id: String, _value: Variant) -> void: ids.append(id))
	for id: String in OptionPages.PAGES:
		_board.open_page(id)
		var count: int = _board.page.get_child_count()
		for index: int in count:
			# A new value can change the lines of the page.
			_main.settings.choose("less_motion", false)
			_main.settings.choose("large_text", false)
			_board.open_page(id)
			var part: Node = _board.page.get_child(index)
			if part is PaperChoice and (part as PaperChoice).tick >= 0 and not (part as PaperChoice).disabled:
				(part as PaperChoice).pressed.emit()
			elif part is PaperValue and (part as PaperValue).values.size() > 1:
				(part as PaperValue).step(1)
			elif part is PaperRuler:
				(part as PaperRuler).value = 0.5
	for key: String in GameSettings.CHOICES:
		check(ids.has(key), "the setting %s has a line" % key)
	for type: String in GameSettings.PAUSES:
		check(ids.has(OptionPages.PAUSE + type), "the event %s has a line" % type)
	for kind: String in _main.settings.volumes:
		check(ids.has(kind), "the volume %s has a line" % kind)
		equal(_main.settings.volumes[kind], 0.5, "and it works at once")
	check(ids.has("resolution") and ids.has("language"), "the resolution and the language have a line")
	equal(Language.active.locale, "sq", "a new language works at once")
	_main.settings.choose("less_motion", false)
	_main.settings.choose("large_text", false)
	_close()


func test_a_new_picture_asks_and_goes_back_by_itself() -> void:
	_open()
	var shown: Array[String] = []
	_main.display.apply = func(mode: String, _size: Vector2i) -> void: shown.append(mode)
	_board.open_page("video")
	check((_part("Use this picture") as PaperChoice).disabled, "there is no new picture")
	(_part("Window") as PaperValue).step(1)
	equal(shown, [] as Array[String], "a new value changes nothing yet")
	_select("Use this picture")
	check(_question().contains("in 15 seconds"), "the question: " + _question())
	_main.display.advance(3.5)
	_board.advance(0.1)
	check(_question().contains("in 12 seconds"), "the seconds go down: " + _question())
	_main.display.advance(12.0)
	equal([_question(), shown, _main.settings.window_mode], ["", ["window", "full_screen"] as Array[String], "full_screen"], "the old one is back")
	equal((_part("Window") as PaperValue).value(), "full_screen", "the page shows it")
	(_part("Window") as PaperValue).step(1)
	_select("Use this picture")
	_board.go_back()
	equal([_main.settings.window_mode, _main.display.is_waiting(), _board.page_id()], ["full_screen", false, "video"], "one step back is the answer no")
	(_part("Window") as PaperValue).step(1)
	_select("Use this picture")
	_select("Keep it")
	equal(_main.settings.window_mode, "window", "the answer yes keeps it")
	(_part("Window") as PaperValue).step(1)
	_select("Use this picture")
	_board.close()
	equal([_main.display.is_waiting(), _main.settings.window_mode], [false, "window"], "a closed page keeps nothing")
	_close()


func test_a_key_with_a_conflict_says_it_in_words() -> void:
	_open()
	_board.open_page("controls")
	_select("A  Go to the PC")
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_W
	_board._use_key(event)
	check(_words().contains("W already has the work: Go to the rack."), "the conflict: " + _words())
	equal(_board.page_id(), "key", "the page waits for a different key")
	event.keycode = KEY_P
	_board._use_key(event)
	check(_part("P  Go to the PC") != null, "the new key")
	_select("Use the standard keys")
	(_board.page.get_child(-1) as PaperQuestion).yes.pressed.emit()
	check(_part("A  Go to the PC") != null, "the way back")
	KeyMap.use({} as Dictionary[String, int])
	_close()


func test_the_credits_show_each_text() -> void:
	_open()
	_board.credits = [{"title": "Made with", "lines": ["An engine", "One line."]},
			{"title": "People", "lines": ["A person", 3]}, "damaged"]
	_board.open_page("credits")
	equal(_words(), "Credits\nMade with\nAn engine\nOne line.\nPeople\nA person", "all texts in their order")
	_board.open_text("The door stays closed", "The save is damaged.")
	check(_words().contains("The save is damaged."), "a page with one text")
	_close()


## A word of a language must not go into the text of a license.
func test_a_license_in_the_credits_stays_as_it_is() -> void:
	var words: Language = Language.new()
	words.locale = "sq"
	words.add("A game by us.", "Një lojë nga ne.")
	words.add("%s of %s", "{1} nga {2}")
	_open()
	Language.active = words
	var license: String = "Permission is granted, free of charge, to any person."
	_board.credits = [{"title": "Made with", "lines": ["A game by us.", license]}]
	_board.open_page("credits")
	var modes: Dictionary[String, int] = {}
	for label: Label in _board.page.find_children("*", "Label", true, false):
		modes[label.text] = label.auto_translate_mode
	Language.active = null
	equal(modes.get("A game by us."), Node.AUTO_TRANSLATE_MODE_INHERIT, "a text with its own words")
	equal(modes.get(license), Node.AUTO_TRANSLATE_MODE_DISABLED, "the text of a license")
	_close()
