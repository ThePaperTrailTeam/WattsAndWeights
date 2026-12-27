class_name RecordsPage
extends RefCounted
## The page with all achievements: a box with a cross for each one that the player has, and what the others need.

const FILE: String = "res://data/text/records.json"

static var _texts: Dictionary = {}


static func text(id: String, part: String) -> String:
	if _texts.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if read is Dictionary:
			_texts = read
	return str((_texts.get(id, {}) as Dictionary).get(part, id))


## The words of the event: the name of one record, or the first name and the number of the others.
static func name_of(ids: Array) -> String:
	var first: String = text(ids[0], "name")
	return first if ids.size() == 1 else "%s, and %d more" % [first, ids.size() - 1]


static func build(page: ClipPage, dates: Dictionary[String, String]) -> void:
	page.title("Records")
	page.text("%d of %d, from all of your games. A free game gives none." % [dates.size(), Records.ALL.size()], true)
	page.space(4.0)
	page.line("back", "Back")
	page.space(4.0)
	for is_done: bool in [true, false]:
		for id: String in Records.ALL:
			if dates.has(id) != is_done:
				continue
			var line: PaperChoice = page.line("record_" + id, text(id, "name"), text(id, "about"))
			line.tick = 1 if is_done else 0
	page.space(8.0)
	page.line("back", "Back")
