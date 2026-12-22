extends TestCase
## Tests of the rack: the labels, the places, the keys, the papers, and the notes.

const NOTES: String = "res://data/text/rack.json"


func test_the_file_of_the_notes() -> void:
	var notes: RackNotes = RackNotes.from_text(FileAccess.get_file_as_string(NOTES))
	equal(notes.errors.size(), 0, "\n".join(notes.errors))
	for kind: String in RackNotes.KINDS:
		check(notes.count(kind) >= 6, "%s has six texts or more" % kind)
	var bad: RackNotes = RackNotes.from_text('{"off":["ok",""],"idle":"no","hot":["%s"]}' % "word ".repeat(30))
	check(bad.errors.size() >= 3, "an empty text, a wrong type, and a text that is too long")
	equal(RackNotes.from_text("no json").text("off", 3), "", "a damaged file gives no note")
