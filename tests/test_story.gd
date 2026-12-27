extends TestCase
## The story of Garage 2 after its question: the answer, the letters, the effects, and the save.

const DAY: int = 24


func test_nothing_comes_before_the_question() -> void:
	var s: GameState = _state()
	s._story = Story.LAST_MAIL - 1
	s.story().step(s)
	check(not s.story().is_waiting(), "no question")
	check(not s.story().answer(s, "desk").is_empty(), "no answer")


func test_an_old_save_gets_the_question_again() -> void:
	var s: GameState = _asked()
	check(s.story().is_waiting(), "Robin waits")
	equal(_count(s, Story.QUESTION), 1, "the mail")
	s.story().step(s)
	equal(_count(s, Story.QUESTION), 1, "not two times")


func test_no_answer_keeps_robin_across_the_street() -> void:
	var s: GameState = _asked()
	s.hour = s.story().until() - 1
	s.story().step(s)
	check(s.story().is_waiting(), "one more hour")
	s.hour += 1
	s.story().step(s)
	equal(s.story().choice, "rival", "the answer")
	check(not s.rivals().find(Story.GARAGE_2).is_closed, "the garage is open")


func test_each_answer_has_one_effect() -> void:
	for choice: String in Story.CHOICES:
		var s: GameState = _asked()
		var key: String = Story.EFFECTS[choice][0]
		var before: float = s.effect(key)
		equal(s.story().answer(s, choice), "", choice)
		near(s.effect(key) / before, Story.EFFECTS[choice][1], 1e-9, "the effect of %s" % choice)
		equal(s.rivals().find(Story.GARAGE_2).is_closed, choice != "rival", "the garage after %s" % choice)
		check(not s.story().answer(s, "rival").is_empty(), "one answer only")


func test_the_partner_owns_a_part_and_asks_for_nothing() -> void:
	var s: GameState = _asked()
	var cash: float = s.cash
	s.story().answer(s, "partner")
	var area: Investors = s.investors()
	near(area.own_part(), 0.9, 1e-9, "the part of the player")
	near(s.cash, cash, 1e-9, "no money moves")
	equal(area.share_of(Story.OWNER).until, 0, "no goal")
	s.cash = 1e9
	check(not area.buy_back(s, Story.OWNER).is_empty(), "Robin does not sell")


func test_the_letters_come_in_their_order() -> void:
	for choice: String in Story.CHOICES:
		var s: GameState = _asked()
		s.story().answer(s, choice)
		var start: int = s.hour
		for day: int in Story.LETTER_DAYS[-1] + 3:
			s.hour = start - start % DAY + day * DAY + Story.HOUR
			s.story().step(s)
		equal(s.story().letters, Story.LETTER_DAYS.size(), "all letters")
		for index: int in Story.LETTER_DAYS.size():
			equal(_count(s, "robin_%s_%d" % [choice, index + 1]), 1, "letter %d of %s" % [index + 1, choice])


func test_the_story_is_in_the_save() -> void:
	var s: GameState = _asked()
	s.story().answer(s, "partner")
	s.story().letters = 2
	var next: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog, s.internet.plans)
	equal(next.story().to_dict(), s.story().to_dict(), "the story")
	near(next.investors().own_part(), 0.9, 1e-9, "the part of Robin")
	check(next.rivals().find(Story.GARAGE_2).is_closed, "the garage")
	next.story().read({"choice": "boat", "asked": 1, "answered": 1, "letters": 1}, next)
	equal(next.story().choice, "partner", "a bad answer changes nothing")


func test_the_mail_has_a_key_for_each_answer() -> void:
	var s: GameState = _asked()
	var app: MailApp = MailApp.new()
	var asked: Array[Callable] = []
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray, answer: Callable) -> void: asked.append(answer))
	app.bind(s)
	check(not app.answer_line.visible, "no keys before the mail shows")
	app.show_entry(str(s.mailbox.mails().filter(func(mail: Dictionary) -> bool: return mail["key"] == Story.QUESTION)[0]["id"]))
	equal([app.answer_line.visible, app.answer_buttons.size()], [true, Story.CHOICES.size()], "the keys")
	app.answer_buttons[2].pressed.emit()
	asked[0].call(1)
	check(s.story().is_waiting(), "the player waits")
	app.answer_buttons[2].pressed.emit()
	asked[1].call(0)
	equal(s.story().choice, "partner", "the answer")
	check(not app.answer_line.visible, "the keys are gone")
	app.free()


## A game in which the last mail of the first year is there.
func _asked() -> GameState:
	var s: GameState = _state()
	s.hour = 351 * DAY
	s._story = Story.LAST_MAIL
	s.story().step(s)
	return s


func _state() -> GameState:
	var s: GameState = GameState.create(Catalog.new(), 7)
	TestParts.no_events(s)
	return s


func _count(s: GameState, key: String) -> int:
	return s.mailbox.mails().filter(func(mail: Dictionary) -> bool: return mail["key"] == key).size()
