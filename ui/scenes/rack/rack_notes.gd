class_name RackNotes
extends RefCounted
## The short notes of the owner on the machines. A bad text adds one line to `errors`.

## A machine that is off, a machine with no job for many days, and a hot machine.
const KINDS: Array[String] = ["off", "idle", "hot"]
## A note has this space, in the type of the owner.
const WIDTH: float = 134.0
const FONT_SIZE: int = 17
const MAX_LINES: int = 3

var errors: PackedStringArray = PackedStringArray()

var _texts: Dictionary[String, PackedStringArray] = {}


static func from_text(json: String) -> RackNotes:
	var notes: RackNotes = RackNotes.new()
	var reader: JSON = JSON.new()
	if reader.parse(json) != OK or not reader.data is Dictionary:
		notes.errors.append("The file of the notes is not a JSON object.")
		return notes
	for kind: String in KINDS:
		notes._read(kind, (reader.data as Dictionary).get(kind))
	return notes


func count(kind: String) -> int:
	return _texts.get(kind, PackedStringArray()).size()


## The same number always gives the same text. An empty text if there is none.
func text(kind: String, number: int) -> String:
	var all: PackedStringArray = _texts.get(kind, PackedStringArray())
	return "" if all.is_empty() else all[absi(number) % all.size()]


func _read(kind: String, value: Variant) -> void:
	if not value is Array:
		errors.append("%s is not a list." % kind)
		return
	var good: PackedStringArray = PackedStringArray()
	for entry: Variant in value:
		if not entry is String or (entry as String).strip_edges().is_empty():
			errors.append("%s has a text that is empty or not a text." % kind)
		elif Ink.line_count(ArtFonts.hand(), entry, FONT_SIZE, WIDTH) > MAX_LINES:
			errors.append("%s has a text that is too long: %s" % [kind, entry])
		else:
			good.append(entry)
	_texts[kind] = good
