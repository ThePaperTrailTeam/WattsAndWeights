extends TestCase
## Tests of the mail, the news, the settings of the display, and the programs of the store.

const SCENE: String = "res://ui/main.tscn"
const MAILS: Dictionary = {
	"item": [
		{"from": "Store", "subject": "Your {item}", "body": "One {item}."},
		{"from": "Store", "subject": "Again: {item}", "body": "Two {item}."},
	],
	"story_01": [{"from": "Robin", "subject": "Hello", "body": "I did it too."}],
}

static var SAVES: String = "user://test_os_apps_%d" % OS.get_process_id()


func _state(seed_value: int = 1) -> GameState:
	return GameState.create(Catalog.new(), seed_value)


func _open() -> Main:
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	main.advance(0.0)
	return main


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


func _computer(main: Main) -> ComputerScene:
	return main.scenes["computer"] as ComputerScene


# ---------------------------------------------------------------- the mail

func _mail(state: GameState) -> MailApp:
	var app: MailApp = MailApp.new()
	app.texts = MAILS
	app.bind(state)
	return app


func test_a_mail_has_the_text_of_its_variant_and_its_values() -> void:
	var state: GameState = _state()
	state.mailbox.add("item", {"item": "Brick"}, 30, 7)
	var app: MailApp = _mail(state)
	var mail: Dictionary = state.mailbox.mails()[-1]
	equal(app.text_of(mail)["subject"], "Again: Brick", "variant 7 of two texts")
	equal(app.list.rows[0].cells, PackedStringArray(["Store", "Again: Brick", "2 Jan 2020"]),
			"the newest mail is at the top")
	app.show_entry(str(mail["id"]))
	equal(app.body_label.text, "Two Brick.", "the body")
	state.mailbox.add("item", {"item": 4188}, 31, 7)
	equal(app.text_of(state.mailbox.mails()[-1])["subject"], "Again: 4,188", "a whole number")
	app.free()


func test_a_mail_is_new_until_its_text_shows() -> void:
	var state: GameState = _state()
	state.mailbox.add("item", {"item": "Brick"}, 0)
	var app: MailApp = _mail(state)
	equal(app.badge(), 2, "two are new")
	app.open("")
	equal(app.badge(), 2, "the list alone does not read a mail")
	check(app.list.rows[0].is_strong, "a new mail is bold")
	app.list.picked.emit(app.list.rows[0].id)
	equal(app.badge(), 1, "one is read")
	check(not app.list.rows[0].is_strong and app.list.rows[1].is_strong, "only this one")
	app.free()


func test_a_mail_with_no_text_is_no_error() -> void:
	var state: GameState = _state()
	state.mailbox.add("from_the_future", {}, 0)
	var app: MailApp = _mail(state)
	app.show_entry(str(state.mailbox.mails()[-1]["id"]))
	check(app.body_label.text.contains("no text"), app.body_label.text)
	app.free()


func test_the_icon_has_the_number_of_new_mails_after_a_load() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	main.state.mailbox.add("item", {"item": "Brick"}, 0)
	main.state.changed.emit()
	main.advance(0.0)
	equal(computer.desktop.badges["mail"], 2, "the mail of the first day and this one")
	main.go("computer/mail/%d" % main.state.mailbox.mails()[0]["id"])
	equal(computer.desktop.badges["mail"], 1, "the player read one")
	check(main.is_at("computer/mail/%d" % main.state.mailbox.mails()[0]["id"]), "the path")
	equal(main.save_now(), "", "the save")
	main.play(GameState.create(main.catalog, 5))
	equal(computer.desktop.badges["mail"], 1, "a new game has its own mail")
	main.play(main.store.load_latest(main.catalog))
	equal(computer.desktop.badges["mail"], 1, "the number after a load")
	check(main.state.mailbox.mails()[0]["is_read"], "this mail is still read")
	check(not main.state.mailbox.mails()[1]["is_read"], "and this one is new")
	_close(main)


# ---------------------------------------------------------------- the news

func test_a_load_gives_the_same_news() -> void:
	var main: Main = _open()
	var news: NewsApp = _computer(main).news
	main.go("computer/news")
	equal(news.list.rows.size(), 0, "no news on the first day")
	check(not news.list.empty_text.is_empty(), "the list says so")
	for hour: int in 40 * 24:
		main.state.step_hour()
	main.advance(0.0)
	# The ones about a real act of a rival have a different id.
	equal(news.list.ids().filter(func(id: String) -> bool: return id.is_valid_int()).size(), 13, "one in each 3 days")
	equal(news.list.rows.size(), 13 + main.state.rivals().news.size(), "and each act of a rival")
	var before: Array[PackedStringArray] = []
	for row: OsList.Row in news.list.rows:
		before.append(row.cells)
	equal(main.save_now(), "", "the save")
	main.play(GameState.create(main.catalog, 99))
	main.play(main.store.load_latest(main.catalog))
	main.go("computer/news")
	for index: int in before.size():
		equal(news.list.rows[index].cells, before[index], "line %d" % index)
	equal(news.head_label.text, before[0][0], "the newest one shows")
	news.list.picked.emit("0")
	# An act of a rival can be older than the first news of the world.
	equal(news.head_label.text, before[news.list.index_of("0")][0], "the first one")
	_close(main)


# ---------------------------------------------------------------- the settings of the display

## The game with these items for the player.
func _with_items(ids: Array[String]) -> Main:
	var main: Main = _open()
	main.state.cash = 1000.0
	for id: String in ids:
		equal(main.state.buy_item(id), "", "the player buys %s" % id)
	main.advance(0.0)
	main.go("computer/display")
	return main


func _choose(display: DisplayApp, kind: String, id: String) -> void:
	var index: int = display.ids_of(kind).find(id)
	check(index >= 0, "the list has %s" % id)
	display.choices[kind].select(index)
	display.choices[kind].item_selected.emit(index)


func test_the_settings_have_only_the_looks_of_the_player() -> void:
	var main: Main = _with_items(["wall_brick", "scheme_teal", "desk_plant"])
	var display: DisplayApp = _computer(main).display
	equal(display.choices["wallpaper"].item_count, 2, "the standard one and the brick")
	equal(display.choices["wallpaper"].get_item_text(1), "Brick", "its name")
	equal(display.choices["scheme"].get_item_text(0), "Slat Gray", "the standard one has a name")
	equal(display.choices["cursor"].item_count, 1, "no pointer is bought")
	equal(main.state.buy_item("cursor_big"), "", "a purchase")
	main.advance(0.0)
	equal(display.choices["cursor"].item_count, 2, "the new one is there at once")
	_close(main)


func test_a_choice_changes_the_computer_and_goes_back() -> void:
	var main: Main = _with_items(["wall_brick", "scheme_teal", "cursor_big", "saver_loss"])
	var computer: ComputerScene = _computer(main)
	for id: String in ["wall_brick", "scheme_teal", "cursor_big", "saver_loss"]:
		var kind: String = main.state.item_catalog.find(id).kind
		_choose(computer.display, kind, id)
		equal(main.state.active[kind], id, "the state")
	equal(computer.desktop.wallpaper.id, "wall_brick", "the wallpaper")
	equal(computer.desktop.scheme.id, "scheme_teal", "the colors")
	equal(computer.cursor_id, "cursor_big", "the pointer")
	equal(computer.desktop.saver.id, "saver_loss", "the saver")
	_choose(computer.display, "scheme", "scheme_slat")
	equal(computer.desktop.scheme.id, "scheme_slat", "the standard colors are back")
	_close(main)


func test_the_show_button_starts_the_saver() -> void:
	var main: Main = _with_items(["saver_loss"])
	var computer: ComputerScene = _computer(main)
	check(computer.display.show_button.disabled, "no saver is active")
	_choose(computer.display, "saver", "saver_loss")
	check(not computer.display.show_button.disabled, "now there is one")
	computer.display.show_button.pressed.emit()
	check(computer.desktop.saver.is_on, "it runs")
	_close(main)


func test_a_choice_ends_the_preview_of_the_store() -> void:
	var main: Main = _with_items(["scheme_teal"])
	var computer: ComputerScene = _computer(main)
	main.go("computer/store")
	computer.store.select("scheme_condiment")
	computer.store.try_look()
	_choose(computer.display, "scheme", "scheme_teal")
	equal(computer.desktop.scheme.id, "scheme_teal", "the choice shows")
	_close(main)


# ---------------------------------------------------------------- the programs of the store

func test_a_program_is_there_after_the_purchase() -> void:
	var main: Main = _open()
	var desktop: OsDesktop = _computer(main).desktop
	check(not desktop.icons["joke_memory"].visible, "no icon before the purchase")
	main.go("computer/joke_memory")
	check(desktop.front() != "joke_memory", "it does not open")
	equal(main.state.buy_item("joke_memory"), "", "the purchase")
	main.advance(0.0)
	check(desktop.icons["joke_memory"].visible, "the icon")
	main.go("computer/joke_memory")
	equal(desktop.front(), "joke_memory", "it opens")
	equal(main.save_now(), "", "the save")
	main.play(GameState.create(main.catalog, 2))
	check(not desktop.icons["joke_memory"].visible, "a new game does not have it")
	main.play(main.store.load_latest(main.catalog))
	equal(desktop.front(), "joke_memory", "the window is open after a load")
	_close(main)


func test_a_joke_program_runs_and_changes_nothing() -> void:
	for id: String in ProgramApp.STEPS:
		var main: Main = _with_items([id])
		var computer: ComputerScene = _computer(main)
		var app: ProgramApp = computer.programs[id]
		main.go("computer/" + id)
		var before: String = JSON.stringify(main.state.to_dict())
		check(app.boxes.size() >= 6, "%s has its messages" % id)
		var seen: Dictionary[String, bool] = {}
		for time: int in app.boxes.size():
			app.run_button.pressed.emit()
			check(app.is_running, "%s runs" % id)
			var last: float = 0.0
			for step: int in 7:
				app.advance(ProgramApp.SECONDS / 8.0)
				check(app.bar.value > last, "the bar moves")
				last = app.bar.value
			check(not computer.desktop.is_asking(), "no message before the end")
			app.advance(ProgramApp.SECONDS / 8.0 + 0.01)
			check(computer.desktop.is_asking(), "%s has a message at the end" % id)
			seen[computer.desktop.box.text()] = true
			computer.desktop.box.answer(time % 2)
		equal(seen.size(), app.boxes.size(), "each message comes one time")
		equal(JSON.stringify(main.state.to_dict()), before, "%s changes nothing" % id)
		_close(main)


func test_a_run_stops_when_nobody_sees_it() -> void:
	var main: Main = _with_items(["joke_registry"])
	var computer: ComputerScene = _computer(main)
	var app: ProgramApp = computer.programs["joke_registry"]
	var ends: Dictionary[String, Callable] = {
		"the button": func() -> void: app.run_button.pressed.emit(),
		"the window closes": func() -> void: computer.desktop.close_app("joke_registry"),
		"the task bar": func() -> void: computer.desktop.minimize_app("joke_registry"),
		"a different scene": func() -> void: main.show_scene("garage"),
		"a trip": func() -> void:
			main.state.breaker_on = false
			main.state.changed.emit()
			main.advance(0.0),
	}
	for what: String in ends:
		main.state.breaker_on = true
		main.state.changed.emit()
		main.advance(0.0)
		main.go("computer/joke_registry")
		app.run_button.pressed.emit()
		app.advance(1.0)
		ends[what].call()
		check(not app.is_running and app.bar.value == 0.0, "it stops: %s" % what)
		app.advance(100.0)
		check(not computer.desktop.is_asking(), "no message comes later: %s" % what)
	_close(main)


func test_a_useful_program_has_no_run() -> void:
	var main: Main = _with_items(["prog_power"])
	check(not _computer(main).programs["prog_power"].run_button.visible, "it works all the time")
	_close(main)


# ---------------------------------------------------------------- the smallest windows

func test_each_column_fits_in_the_smallest_window() -> void:
	var main: Main = _open()
	for app: ReaderApp in [_computer(main).mail, _computer(main).news]:
		var need: float = OsList.EDGE * 2.0 + OsList.BAR
		for column: OsList.Column in app.list.columns:
			need += column.width
		var room: float = app.smallest.x - OsWindow.EDGE * 2.0 - 12.0
		check(need <= room, "%s needs %d and has %d" % [app.app_id, need, room])
	_close(main)
