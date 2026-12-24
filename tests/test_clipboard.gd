extends TestCase
## The clipboard of the menu, and a page that the owner builds on it.


func _page() -> ClipPage:
	var page: ClipPage = ClipPage.new()
	page.size = Vector2(348.0, 470.0)
	return page


func _view(window: Vector2) -> ClipboardView:
	var view: ClipboardView = ClipboardView.new()
	# The view fills its owner. A test with no owner gives it a size.
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.size = window
	view.fit()
	return view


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


func test_the_top_sheet_is_in_the_view_and_has_room_for_a_page() -> void:
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(1024.0, 576.0)]:
		var view: ClipboardView = _view(window)
		var paper: Rect2 = view.sheet_rect()
		check(Rect2(Vector2.ZERO, window).encloses(paper.grow(-2.0)), "the top sheet is in the view of %s: %s" % [window, paper])
		near(paper.size.x / paper.size.y, WorldClipboard.SHEET.x / WorldClipboard.SHEET.y, 0.01, "the sheet has the shape of its paper")
		check(paper.size.y >= window.y * 0.7, "the sheet fills most of the height: %.0f of %.0f" % [paper.size.y, window.y])
		var area: Rect2 = view.page_rect()
		check(area.size.x >= paper.size.x * 0.85 and area.size.y >= paper.size.y * 0.8, "the page uses most of the sheet")
		check(area.position.y >= paper.size.y * WorldClipboard.CLIP_COVER / WorldClipboard.SHEET.y, "the page starts below the jaw of the clip")
		check(view.scroll.size.is_equal_approx(area.size), "the page scrolls in its area")
		view.free()
	var corners: PackedVector3Array = WorldClipboard.sheet_corners()
	check(absf(corners[0].y - corners[1].y) > 0.001, "the board is not exactly level, as a thing in a hand")
	check(corners[0].z < -0.4 and corners[0].z > -0.8, "the board is at the length of an arm")


func test_the_clipboard_opens_and_closes() -> void:
	var view: ClipboardView = _view(Vector2(1280.0, 720.0))
	check(not view.visible and not view.is_open(), "the clipboard does not show at first")
	view.open(PaperTheme.LAMP_LIGHT)
	check(view.visible and view.is_open(), "it shows after the call")
	equal(view.mouse_filter, Control.MOUSE_FILTER_STOP, "no click goes to the game behind it")
	check(view.page != null and view.scroll.is_ancestor_of(view.page), "the page is on the sheet, in the area that scrolls")
	view.close()
	check(not view.is_open(), "it goes away")
	view.free()
