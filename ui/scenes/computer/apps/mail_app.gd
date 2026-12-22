class_name MailApp
extends ReaderApp
## The mail. The state has the key and the values of each mail, and this program makes the
## text of them. A mail counts as read when its text shows. A topic is the id of a mail.

## The versions of the text for each key.
var texts: Dictionary = {}

var _key: String = ""


func _init() -> void:
	super()
	app_id = "mail"
	title = "Mail"
	list.columns = [
		OsList.Column.make("From", 126.0, 0.45), OsList.Column.make("Subject", 150.0, 0.55),
		OsList.Column.make("Date", 104.0, 0.0),
	]


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	list.selected = ""
	_show_none()
	refresh()
	changed.emit()


func refresh() -> void:
	var key: String = _find_key()
	if key != _key:
		_show_list()
		_key = key


func open(topic: String) -> void:
	_show_list()
	if list.index_of(topic) >= 0:
		list.select(topic)
		show_entry(topic)
	_focus_list()


func is_at(topic: String) -> bool:
	return topic.is_empty() or topic == list.selected


func badge() -> int:
	return 0 if _state == null else _state.mailbox.unread()


## Shows a mail. From now on the player knows it.
func show_entry(id: String) -> void:
	for mail: Dictionary in _state.mailbox.mails():
		if str(mail["id"]) == id:
			list.selected = id
			var text: Dictionary = text_of(mail)
			show_text(text["subject"], "From %s, %s" % [text["from"], date_of(mail["hour"])],
					text["body"])
			if not mail["is_read"]:
				_state.mailbox.read(mail["id"])
				_show_list()
				changed.emit()
			return


## The sender, the subject, and the body of a mail. The same mail always has the same text.
func text_of(mail: Dictionary) -> Dictionary:
	var versions: Variant = texts.get(mail["key"])
	if not versions is Array or (versions as Array).is_empty():
		return {"from": "Unknown", "subject": "No text", "body": "The game has no text for this mail."}
	var version: Dictionary = versions[int(mail["variant"]) % (versions as Array).size()]
	var made: Dictionary = {}
	for field: String in ["from", "subject", "body"]:
		made[field] = str(version.get(field, "")).format(Money.in_text(mail["values"]))
	return made


func _find_key() -> String:
	var mails: Array[Dictionary] = _state.mailbox.mails()
	return "%d %d" % [mails[-1]["id"] if not mails.is_empty() else 0, _state.mailbox.unread()]


func _show_list() -> void:
	if _state == null:
		return
	var rows: Array[OsList.Row] = []
	for mail: Dictionary in _state.mailbox.mails():
		var text: Dictionary = text_of(mail)
		var row: OsList.Row = OsList.Row.make(str(mail["id"]), PackedStringArray([
			text["from"], text["subject"], date_of(mail["hour"])]))
		row.is_strong = not mail["is_read"]
		rows.append(row)
	# The newest mail is at the top.
	rows.reverse()
	list.show_rows(rows)
	if list.selected.is_empty():
		_show_none()


func _show_none() -> void:
	show_text("", "Select a mail to read it. A new mail has bold text.", "")
