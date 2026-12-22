extends TestCase
## Tests of Odd Jobs: the offer, the repair of the player, and the number on the icon.

const TEXTS: Dictionary = {
	"first": {"customer": "Wanda, number 3", "title": "It beeps", "complaint": "It beeps at me."},
	"second": {"customer": "Gus, number 5", "title": "It is dark", "complaint": "No light."},
}

var _answers: Array[Callable] = []


## A game on the day of the first offer, with one PC. Both repairs have the same parts.
func _state() -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	var state: GameState = GameState.create(catalog, 1)
	var entries: Array[Dictionary] = []
	for id: String in TEXTS:
		entries.append({"id": id, "parts": PcBuild.SLOTS, "dead": ["memory"], "open": ["memory"],
			"min_tflops": 1.3, "min_vram_gb": 6, "pay": 110})
	state.repair_book = RepairBook.from_text(JSON.stringify(entries))
	equal(state.repair_book.errors.size(), 0, ", ".join(state.repair_book.errors))
	state.machines.append(Machine.new())
	state.hour = RepairBook.DAYS * 24
	return state


func _app(state: GameState) -> JobsApp:
	var app: JobsApp = JobsApp.new()
	app.texts = TEXTS
	app.empty_text = "No job now."
	app.can_finish = true
	_answers.clear()
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray,
			answer: Callable) -> void: _answers.append(answer))
	app.bind(state)
	return app


func test_the_offer_shows_the_customer_the_pay_and_the_days() -> void:
	var state: GameState = _state()
	var app: JobsApp = _app(state)
	var text: Dictionary = TEXTS[state.repair_offer().id]
	check(app.offer.visible and not app.taken.visible and not app.empty_label.visible, "one offer")
	equal(app.offer.title_label.text, text["title"], "the title")
	equal(app.offer.customer_label.text, "From " + text["customer"], "the customer")
	equal(app.offer.complaint_label.text, text["complaint"], "the complaint")
	check(app.offer.needs_label.text.contains("1.3 TFLOPS and have 6 GB"), app.offer.needs_label.text)
	check(app.offer.pay_label.text.contains("$110.00"), app.offer.pay_label.text)
	check(app.offer.state_label.text.contains("in 5 days"), app.offer.state_label.text)
	state.hour += 4 * 24
	app.refresh()
	check(app.offer.state_label.text.contains("today"), app.offer.state_label.text)
	check(not app.offer.problem_label.visible, "no problem")
	equal(app.badge(), 1, "the icon")
	app.free()


func test_the_player_takes_a_job_and_gives_it_back() -> void:
	var state: GameState = _state()
	var app: JobsApp = _app(state)
	var id: String = state.repair_offer().id
	app.take_button.pressed.emit()
	equal(state.repair.id, id, "the state has it")
	check(app.taken.visible and not app.offer.visible, "it is the job of the player")
	equal(app.taken.title_label.text, TEXTS[id]["title"], "the same job")
	equal(app.badge(), 0, "nothing is new")
	var paths: Array[String] = []
	app.go_wanted.connect(func(path: String) -> void: paths.append(path))
	app.workshop_button.pressed.emit()
	equal(paths, [JobsApp.WORKSHOP] as Array[String], "the way to the workshop")
	# The next offer comes while the workbench is full.
	state.hour += RepairBook.DAYS * 24
	app.refresh()
	check(app.taken.visible and app.offer.visible, "both show")
	check(app.take_button.disabled, "only one at a time")
	equal(app.offer.problem_label.text, state.take_repair_problem(), "the reason")
	equal(app.badge(), 0, "the player cannot take it")
	app.give_button.pressed.emit()
	check(state.repair != null, "it asks first")
	_answers[0].call(1)
	check(state.repair != null, "Cancel")
	_answers[0].call(0)
	equal(state.repair, null, "the customer has it again")
	check(not app.take_button.disabled and not app.taken.visible, "now the next one is possible")
	app.free()


func test_a_refused_job_does_not_come_back() -> void:
	var state: GameState = _state()
	var app: JobsApp = _app(state)
	app.refuse_button.pressed.emit()
	check(app.empty_label.visible and not app.offer.visible, "no job")
	equal(app.empty_label.text, "No job now.", "the text")
	equal(app.badge(), 0, "the icon")
	app.free()


## The program does not promise a repair that nobody can finish.
func test_the_program_says_that_a_repair_cannot_end_yet() -> void:
	var state: GameState = _state()
	var app: JobsApp = _app(state)
	app.can_finish = false
	app.refresh()
	check(app.offer.problem_label.visible, "the offer says it")
	check(not app.take_button.disabled, "but the player can take it")
	app.take()
	check(app.taken.problem_label.text.contains("cannot finish"), app.taken.problem_label.text)
	app.can_finish = true
	app.refresh()
	check(not app.taken.problem_label.visible, "later it is possible")
	app.free()
