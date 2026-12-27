class_name ChatApp
extends OsApp
## A talk with one model, as in an old messenger. The player clicks a question, or writes
## words of it and sends them. The answer comes word by word, and a better model answers
## faster. A topic is the id of a model.

## The model gave an answer, so the memory of the answers changed.
signal answered

const SLOWEST: float = 3.0
const WORDS_FOR_QUALITY: float = 0.12
## The talk keeps this many lines.
const MOST_LINES: int = 60


## One thing that somebody said. An empty name is a note of the program.
class Said:
	var name: String
	var text: String
	var is_player: bool


## Set the book before the first question.
var book: ChatBook
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var log_text: RichTextLabel
var line_edit: LineEdit
var send_button: Button
## The buttons of the questions, by the id of the question.
var questions: Dictionary[String, Button] = {}

var _state: GameState
var _model: AiModel
var _talk: Array[Said] = []
## The words of the answer that comes now, and how many of them show.
var _words: PackedStringArray = PackedStringArray()
var _shown: float = 0.0
var _question_list: VBoxContainer
var _logo: ModelLogo
var _head: HBoxContainer
var _head_label: Label


func _init() -> void:
	rng.randomize()
	app_id = "chat"
	title = "Chat"
	short_name = "Chat"
	neighbor = "models"
	first_size = Vector2(430.0, 540.0)
	smallest = Vector2(320.0, 340.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(5)
	margin.add_child(body)
	_head = UiKit.row()
	body.add_child(_head)
	_logo = ModelLogo.new(28.0)
	_head.add_child(_logo)
	_head_label = UiKit.label("", "HeadLabel")
	_head_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_head_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.add_child(_head_label)
	var well: PanelContainer = UiKit.panel("Well")
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(well)
	log_text = RichTextLabel.new()
	log_text.bbcode_enabled = true
	log_text.scroll_following = true
	log_text.selection_enabled = true
	well.add_child(log_text)
	body.add_child(UiKit.label("Ask a question", "CapsLabel"))
	_question_list = UiKit.column(0)
	var scroll: ScrollContainer = UiKit.scroll(_question_list)
	# The lines go to the scroll bar.
	(_question_list.get_parent() as MarginContainer).add_theme_constant_override("margin_right", 0)
	scroll.size_flags_vertical = Control.SIZE_FILL
	scroll.custom_minimum_size.y = 128.0
	body.add_child(scroll)
	var row: HBoxContainer = UiKit.row(4)
	body.add_child(row)
	line_edit = LineEdit.new()
	line_edit.placeholder_text = "Write some words of a question"
	line_edit.max_length = 120
	line_edit.keep_editing_on_text_submit = true
	line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_edit.text_changed.connect(func(_text: String) -> void: _show_questions())
	line_edit.text_submitted.connect(func(_text: String) -> void: send())
	row.add_child(line_edit)
	send_button = UiKit.button("Send", "", "PrimaryButton")
	send_button.pressed.connect(send)
	row.add_child(send_button)


func bind(state: GameState) -> void:
	_state = state
	line_edit.text = ""
	_talk_to(null)
	refresh()


func refresh() -> void:
	if questions.is_empty() and book != null:
		_make_questions()
	if _model == null or _state.find_model(_model.id) == null:
		_talk_to(_first_model())
	_show_head()


## The logo and the name of the model, and its personality if it has one.
func _show_head() -> void:
	_head.visible = _model != null
	if _model == null:
		return
	_logo.model = _model
	_head_label.text = _model.name if _model.card.mood == "plain" else "%s, %s" % [_model.name, ModelCard.MOODS[_model.card.mood].to_lower()]


func open(topic: String) -> void:
	show_model(topic.to_int())
	refresh()
	if is_inside_tree() and line_edit.is_visible_in_tree():
		line_edit.grab_focus()


## Talks to this model, if there is one.
func show_model(model_id: int) -> void:
	var model: AiModel = _state.find_model(model_id)
	if model != null:
		_talk_to(model)


func is_at(topic: String) -> bool:
	return _model != null and topic == str(_model.id)


## The number of words in one second for a model of this quality.
static func words_per_second(quality: float) -> float:
	return SLOWEST + WORDS_FOR_QUALITY * clampf(quality, 0.0, 100.0)


func ask_question(question_id: String) -> void:
	if _model == null or book == null:
		return
	_finish()
	_say("You", book.question(question_id), true)
	_words = book.answer_of(question_id, _model, rng).split(" ", false)
	_shown = 0.0
	_say(_model.name, "", false)
	answered.emit()


## Sends the line of the player. The question that has all of its words gets the answer.
func send() -> void:
	var text: String = line_edit.text.strip_edges()
	if text.is_empty() or _model == null:
		return
	var id: String = find_question(text)
	line_edit.text = ""
	_show_questions()
	if not id.is_empty():
		ask_question(id)
		return
	_finish()
	_say("You", text, true)
	_say("", "%s has no answer to this. Select a question from the list." % _model.name, false)


## The id of the first question that has each word of a text, or an empty text.
func find_question(text: String) -> String:
	if book == null:
		return ""
	for id: String in book.ids():
		if _has_words(book.question(id), text):
			return id
	return ""


## The part of the newest answer that shows now.
func answer_text() -> String:
	return "" if _talk.is_empty() or _talk[-1].is_player else _talk[-1].text


## Moves the answer by some seconds. `_process` calls it.
func advance(delta: float) -> void:
	if _words.is_empty():
		return
	_shown += delta * words_per_second(_model.quality)
	_show_words(mini(floori(_shown), _words.size()))
	if _shown >= float(_words.size()):
		_words.clear()


func _process(delta: float) -> void:
	if not _words.is_empty() and is_visible_in_tree():
		advance(delta)


## Starts a new talk if this is a different model. The line that the player writes stays.
func _talk_to(model: AiModel) -> void:
	send_button.disabled = model == null
	if model == _model and not _talk.is_empty():
		return
	_model = model
	_words.clear()
	_talk.clear()
	title = "Chat" if model == null else "Talk to %s" % model.name
	changed.emit()
	_say("", "You have no model to talk to. Train one first." if model == null
			else "Select a question below. The model answers as well as it can.", false)


func _first_model() -> AiModel:
	if _state.live_model() != null:
		return _state.live_model()
	return null if _state.models.is_empty() else _state.models[-1]


func _show_words(count: int) -> void:
	var text: String = " ".join(_words.slice(0, count))
	if _talk[-1].text != text:
		_talk[-1].text = text
		_show_talk()


## Shows the rest of an answer at once.
func _finish() -> void:
	if not _words.is_empty():
		_show_words(_words.size())
		_words.clear()


func _say(name: String, text: String, is_player: bool) -> void:
	var said: Said = Said.new()
	said.name = name
	said.text = text
	said.is_player = is_player
	_talk.append(said)
	if _talk.size() > MOST_LINES:
		_talk.pop_front()
	_show_talk()


## A head with the name, and the text a little to the right. A bracket in a name is no code.
func _show_talk() -> void:
	var text: String = ""
	for said: Said in _talk:
		var clean: String = said.text.replace("[", "[lb]")
		if said.name.is_empty():
			text += "[i]%s[/i]\n" % clean
		else:
			var head: String = "You say:" if said.is_player \
					else "%s says:" % said.name.replace("[", "[lb]")
			text += "[b]%s[/b]\n[indent]%s[/indent]\n" % [head, clean]
	log_text.text = text


func _make_questions() -> void:
	for id: String in book.ids():
		var line: Button = UiKit.button(book.question(id), "", "MenuItem")
		line.custom_minimum_size.y = 22.0
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.clip_text = true
		line.pressed.connect(ask_question.bind(id))
		questions[id] = line
		_question_list.add_child(line)


## The list has only the questions with the words of the player.
func _show_questions() -> void:
	for id: String in questions:
		questions[id].visible = _has_words(book.question(id), line_edit.text)


static func _has_words(question: String, text: String) -> bool:
	return PartPicks.has_words(question.to_lower(), text.to_lower().split(" ", false))
