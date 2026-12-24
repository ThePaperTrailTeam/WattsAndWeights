extends TestCase
## The clipboard of the menu, and a page that the owner builds on it.


func _page() -> ClipPage:
	var page: ClipPage = ClipPage.new()
	page.size = Vector2(348.0, 470.0)
	return page


func test_a_page_tells_what_the_player_does() -> void:
	var page: ClipPage = _page()
	var chosen: Array[String] = []
	var changed: Array = []
	var marks: Array[String] = []
	page.chosen.connect(func(id: String) -> void: chosen.append(id))
	page.changed.connect(func(id: String, value: Variant) -> void: changed.append([id, value]))
	page.mark_chosen.connect(func(id: String) -> void: marks.append(id))
	page.marks(PackedStringArray(["video", "sound"]), PackedStringArray(["VIDEO", "SOUND"]), "video").step(1)
	equal(marks, ["sound"] as Array[String], "the marks tell the page that the player selected")
	equal(page.title("Sound").text, "Sound", "the page has its name")
	page.choice("continue", "Continue").pressed.emit()
	page.line("back", "Back", "To the page before").pressed.emit()
	equal(chosen, ["continue", "back"] as Array[String], "each choice tells its name")
	var box: PaperChoice = page.tick("large_text", "Large text", false)
	equal(box.tick, 0, "the box is empty")
	box.pressed.emit()
	equal(box.tick, 1, "a push puts a cross into it")
	box.pressed.emit()
	page.value("frame_limit", "Frame limit", [0, 60], PackedStringArray(["None", "60"]), 0).step(1)
	var ruler: PaperRuler = page.ruler("music", "Music", 0.8)
	near(ruler.value, 0.8, 0.0001, "the ruler shows the value of now")
	ruler.value = 0.25
	page.field("name", "Garage 1").text_submitted.emit("Shed")
	equal(changed, [["large_text", true], ["large_text", false], ["frame_limit", 60], ["music", 0.25], ["name", "Shed"]], "each line tells its name and its new value")
	equal(page.text("The game sends nothing.").autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "a long text has more than one line")
	page.clear()
	equal(page.get_child_count(), 0, "a page gives each part back")
	page.free()


func test_a_page_asks_a_question() -> void:
	var page: ClipPage = _page()
	var got: Array = []
	page.answered.connect(func(id: String, is_yes: bool) -> void: got.append([id, is_yes]))
	page.line("slot_3", "3  Second try")
	check(not page.is_asking() and not page.cancel_question(), "a page has no question at first")
	var question: PaperQuestion = page.ask("delete_3", "Delete the game in slot 3? You cannot get it back.", "Delete slot 3", "Keep it")
	check(page.is_asking(), "the question waits for its answer")
	question.yes.pressed.emit()
	equal(got, [["delete_3", true]], "the answer yes tells the name of the question")
	check(not page.is_asking(), "the question goes away after the answer")
	page.ask("quit", "Quit without a save?", "Quit without a save")
	check(page.cancel_question(), "one step back is the answer no")
	equal(got[1], ["quit", false], "and the page tells it")
	page.ask("first", "First question?", "Yes")
	page.ask("second", "Second question?", "Yes")
	equal(page.get_children().filter(func(child: Node) -> bool: return child is PaperQuestion).size(), 1, "a page has one question at a time")
	page.free()
