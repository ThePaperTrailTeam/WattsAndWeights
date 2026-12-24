extends TestCase
## The parts of a page in the paper style: the choice, the line with a value, the ruler,
## the marks of the pages, and the question.

const WIDE: float = 348.0


func test_a_choice_has_large_letters_a_second_line_and_a_reason() -> void:
	var first: PaperChoice = PaperChoice.new("Continue")
	equal(first.caption, "Continue", "the choice shows its text")
	equal(first.focus_mode, Control.FOCUS_ALL, "the keyboard can go to the choice")
	check(first.letter() >= 20, "a main choice has large letters: %d" % first.letter())
	var pushes: Array[int] = [0]
	first.pressed.connect(func() -> void: pushes[0] += 1)
	first.pressed.emit()
	equal(pushes[0], 1, "a push tells the owner")
	var second: PaperChoice = PaperChoice.new("To the door")
	second.detail = "The game saves first."
	check(second.custom_minimum_size.y > first.custom_minimum_size.y, "a choice with a second line is higher")
	second.size = Vector2(120.0, 60.0)
	second.detail = "A long text about the game in this slot, with its date, its cash, and its PCs."
	var narrow: float = second.custom_minimum_size.y
	second.size = Vector2(WIDE, 60.0)
	second.detail = second.detail + " "
	check(narrow > second.custom_minimum_size.y, "a long second line has more lines on a narrow page: %.0f and %.0f" % [narrow, second.custom_minimum_size.y])
	var small: PaperChoice = PaperChoice.new("Back")
	small.is_small = true
	check(small.letter() < first.letter() and small.letter() >= 15, "a line of a list has smaller letters: %d" % small.letter())
	var was_large: bool = TextSize.is_large
	TextSize.is_large = true
	equal(small.letter(), 17, "with large text, a small line grows by two pixels")
	equal(first.letter(), 22, "a main choice is large already")
	TextSize.is_large = was_large
	second.reason = "All five slots are full."
	check(second.disabled, "a choice with a reason does not work")
	second.reason = ""
	check(not second.disabled, "with no reason, it works again")
	var box: PaperChoice = PaperChoice.new("Large text")
	box.tick = 0
	check(box.letter() < first.letter(), "a box with a cross is a small line")
	for made: PaperChoice in [first, second, small, box]:
		made.free()


func test_a_line_with_values_goes_around_its_list() -> void:
	var got: Array = []
	var line: PaperValue = PaperValue.new("Frame limit")
	line.value_chosen.connect(func(value: Variant) -> void: got.append(value))
	line.set_values([0, 60, 120], PackedStringArray(["None", "60", "120"]), 60)
	line.size = Vector2(WIDE, PaperValue.HIGH)
	equal(line.value(), 60, "the line shows the value of now")
	equal(got.size(), 0, "the first value tells nothing")
	line.step(1)
	line.step(1)
	line.step(-1)
	equal(got, [120, 0, 120], "after the last value, the first one comes")
	var arrows: Array[Rect2] = line.arrow_rects()
	check(arrows[0].end.x < arrows[1].position.x and arrows[1].end.x <= line.size.x + 0.01, "the two arrows are at the two sides of the value")
	var push: InputEventMouseButton = InputEventMouseButton.new()
	push.button_index = MOUSE_BUTTON_LEFT
	push.pressed = true
	push.position = arrows[0].get_center()
	line._gui_input(push)
	equal(line.value(), 60, "a click on the left arrow goes one value back")
	push.position = arrows[1].get_center()
	line._gui_input(push)
	equal(line.value(), 120, "a click on the right arrow goes to the next value")
	var other: PaperValue = PaperValue.new("Light")
	other.set_values(["high", "low"], PackedStringArray(["High", "Low"]), "low")
	other.size = line.size
	equal(other.arrow_rects()[0].position.x, arrows[0].position.x, "the arrows of two lines are in one column")
	var one: PaperValue = PaperValue.new("Window")
	one.set_values(["window"], PackedStringArray(["Window"]), "window")
	one.step(1)
	equal(one.value(), "window", "a list with one value does not change")
	for made: PaperValue in [line, other, one]:
		made.free()


func test_a_ruler_moves_in_steps() -> void:
	var got: Array[float] = []
	var ruler: PaperRuler = PaperRuler.new("Music")
	ruler.value_changed.connect(func(value: float) -> void: got.append(value))
	ruler.set_value_no_signal(0.8)
	ruler.size = Vector2(WIDE, PaperRuler.HIGH)
	near(ruler.value, 0.8, 0.0001, "the ruler shows the value of now")
	equal(got.size(), 0, "the first value tells nothing")
	var line: Rect2 = ruler.ruler()
	check(line.position.x > 90.0 and line.end.x < ruler.size.x - 30.0, "the ruler is between the name and the number")
	ruler._put(line.position.x + line.size.x * 0.52)
	near(ruler.value, 0.5, 0.0001, "a click puts the mark at the nearest step")
	ruler._put(-50.0)
	equal(ruler.value, 0.0, "a click at the left of the ruler is the smallest value")
	ruler._put(9000.0)
	equal(ruler.value, 1.0, "a click at the right is the largest value")
	ruler.value += ruler.step
	equal(ruler.value, 1.0, "the mark does not go past the end")
	equal(got.size(), 3, "each change tells the new value, and no change tells nothing")
	ruler.free()


func test_the_marks_of_the_pages_fit_on_the_sheet() -> void:
	var ids: PackedStringArray = PackedStringArray(["video", "game", "controls", "access", "sound", "privacy"])
	var texts: PackedStringArray = PackedStringArray(["VIDEO", "GAME", "CONTROLS", "ACCESS", "SOUND", "PRIVACY"])
	var was_large: bool = TextSize.is_large
	for is_large: bool in [false, true]:
		TextSize.is_large = is_large
		var got: Array[String] = []
		var marks: PaperMarks = PaperMarks.new()
		marks.mark_chosen.connect(func(id: String) -> void: got.append(id))
		marks.size = Vector2(WIDE, 60.0)
		marks.set_marks(ids, texts, "sound")
		var areas: Array[Rect2] = marks.rects()
		equal(areas.size(), 6, "each page has a mark")
		for index: int in areas.size():
			check(areas[index].position.x >= 0.0 and areas[index].end.x <= WIDE, "the mark %s is on the sheet (large text %s): %s" % [texts[index], is_large, areas[index]])
			for other: int in index:
				check(not areas[index].intersects(areas[other]), "the mark %s does not cover the mark %s" % [texts[index], texts[other]])
		check(marks.custom_minimum_size.y >= areas[areas.size() - 1].end.y, "the row is as high as its last line")
		marks.step(1)
		marks.step(1)
		marks.step(-1)
		equal(got, ["privacy", "sound"] as Array[String], "the keys go to the next page, and not past the last one")
		var push: InputEventMouseButton = InputEventMouseButton.new()
		push.button_index = MOUSE_BUTTON_LEFT
		push.pressed = true
		push.position = areas[0].get_center()
		marks._gui_input(push)
		equal(marks.selected, "video", "a click on a name opens its page")
		marks.free()
	TextSize.is_large = was_large


func test_a_question_has_the_answers_yes_and_no() -> void:
	var got: Array[bool] = []
	var question: PaperQuestion = PaperQuestion.new("Delete the game in slot 3? You cannot get it back.", "Delete slot 3", "Keep it")
	question.answered.connect(func(is_yes: bool) -> void: got.append(is_yes))
	equal(question.text_label.text, "Delete the game in slot 3? You cannot get it back.", "the question shows its text")
	equal(question.get_child(1), question.no, "the answer no comes first, so that it has the keyboard")
	equal(question.yes.caption, "Delete slot 3", "the answer yes says what it does")
	equal(question.no.caption, "Keep it", "and the answer no also")
	question.no.pressed.emit()
	question.yes.pressed.emit()
	equal(got, [false, true] as Array[bool], "each answer tells the owner")
	question.free()
