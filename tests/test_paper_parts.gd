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
