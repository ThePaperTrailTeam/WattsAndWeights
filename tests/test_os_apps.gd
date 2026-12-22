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
	main.start()
	main.advance(0.0)
	return main


func _close(main: Main) -> void:
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)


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
	equal(news.list.rows.size(), 13, "one in each 3 days")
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
	equal(news.head_label.text, before[-1][0], "the first one")
	_close(main)
