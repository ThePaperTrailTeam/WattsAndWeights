class_name MailApp
extends ReaderApp
## The mail. The state has the key and the values of each mail, and this program makes the
## text of them. A mail counts as read when its text shows. A topic is the id of a mail. The mail
## with the offer of the office has a key that pays for the move, and so has the one of the hall. The last question
## of Robin has a key for each answer.

## The player rents the office.
signal office_rented
## The player rents the hall.
signal hall_rented

## The answers to Robin, in the order of `Story.CHOICES`.
const ANSWERS: Array[String] = ["Take the desk", "Stay and try to beat me", "Come over. One garage"]

## The versions of the text for each key.
var texts: Dictionary = {}

## What the player gets for the price of the hall, and the rent.
var rent_terms: Label
var rent_button: Button
var rent_reason: Label
var answer_line: HBoxContainer
var answer_buttons: Array[Button] = []

## The key of the mail that shows now.
var _shown: String = ""

var _key: String = ""


func _init() -> void:
	super()
	app_id = "mail"
	title = "Mail"
	list.columns = [
		OsList.Column.make("From", 126.0, 0.45), OsList.Column.make("Subject", 150.0, 0.55),
		OsList.Column.make("Date", 104.0, 0.0),
	]
	rent_terms = UiKit.paragraph("")
	rent_reason = UiKit.paragraph("", "BadLabel")
	rent_button = UiKit.button("", "", "PrimaryButton")
	rent_button.pressed.connect(_on_rent)
	for made: Control in [rent_terms, rent_reason, rent_button]:
		made.visible = false
		list.get_parent().add_child(made)
	answer_line = UiKit.row(6)
	# The messages of the desktop stand at the left side.
	answer_line.alignment = BoxContainer.ALIGNMENT_END
	answer_line.visible = false
	list.get_parent().add_child(answer_line)
	for index: int in ANSWERS.size():
		var button: Button = UiKit.button(ANSWERS[index])
		button.pressed.connect(_ask_answer.bind(index))
		answer_buttons.append(button)
		answer_line.add_child(button)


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
	_show_offer()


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
			_shown = mail["key"]
			_show_offer()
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
		made[field] = PartNames.in_text(str(version.get(field, "")).format(Money.in_text(mail["values"])))
	return made


## The key for the move is there with the text of the offer, until the player has the place.
func _show_offer() -> void:
	var is_office: bool = _shown == Mailbox.OFFICE_OFFER and _state != null and not _state.has_office()
	var is_hall: bool = _shown == Mailbox.HALL_OFFER and _state != null and not _state.has_hall()
	rent_button.visible = is_office or is_hall
	rent_terms.visible = is_hall
	rent_reason.visible = false
	answer_line.visible = _shown == Story.QUESTION and _state != null and _state.story().is_waiting()
	if not rent_button.visible:
		return
	var problem: String = _state.hall_problem() if is_hall else _state.move_problem()
	rent_button.text = "Rent the %s for %s" % ["hall" if is_hall else "office",
		_dollars(SiteKind.HALL_MOVE_PRICE if is_hall else Site.MOVE_PRICE)]
	rent_button.disabled = not problem.is_empty()
	rent_reason.text = problem
	rent_reason.visible = not problem.is_empty()
	if is_hall:
		rent_terms.text = ("You get space for %d racks with %d servers in each, a power line of %s W, and the first rack. "
				+ "The rent is %s each day, and each rack adds %s. So you pay %s with the first rack, and %s with all %d. "
				+ "The garage and the office stay, and they still earn.") % [
				SiteKind.HALL_RACKS, SiteKind.HALL_RACK_PLACES, UiKit.count(roundi(SiteKind.HALL_LIMIT_W)),
				_dollars(SiteKind.HALL_RENT_PER_DAY), _dollars(SiteKind.HALL_RACK_RENT_PER_DAY),
				_dollars(SiteKind.HALL_RENT_PER_DAY + SiteKind.HALL_RACK_RENT_PER_DAY),
				_dollars(SiteKind.HALL_RENT_PER_DAY + SiteKind.HALL_RACK_RENT_PER_DAY * SiteKind.HALL_RACKS), SiteKind.HALL_RACKS]


static func _dollars(value: float) -> String:
	return UiKit.money(value).trim_suffix(".00")


func _on_rent() -> void:
	var is_hall: bool = _shown == Mailbox.HALL_OFFER
	var problem: String = _state.rent_hall() if is_hall else _state.rent_office()
	refresh()
	if not problem.is_empty():
		return
	if is_hall:
		hall_rented.emit()
	else:
		office_rented.emit()


## An answer to a friend counts for the full game, so there is a question first.
func _ask_answer(index: int) -> void:
	ask(title, "Write this to Robin? \"%s.\" You cannot take it back." % ANSWERS[index], ["Send", "Wait"], func(button: int) -> void:
		if button == 0 and _state.story().answer(_state, Story.CHOICES[index]).is_empty():
			refresh()
			changed.emit())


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
	_shown = ""
	_show_offer()
	show_text("", "Select a mail to read it. A new mail has bold text.", "")
