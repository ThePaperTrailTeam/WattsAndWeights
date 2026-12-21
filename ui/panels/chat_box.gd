class_name ChatBox
extends PanelContainer
## A talk with one model. The player selects a question, and the answer comes word by word.
## A better model answers faster.

## The model gave an answer, so the memory of the answers changed.
signal answered

const SLOWEST: float = 3.0
const WORDS_FOR_QUALITY: float = 0.12
## The free space at the side of a text, so that a person sees who talks.
const INDENT: int = 40

## Set the book before the first question.
var book: ChatBook
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _model: AiModel
var _title: Label
var _log: VBoxContainer
var _log_scroll: ScrollContainer
var _start_label: Label
var _questions: VBoxContainer
## The words of the answer that comes now, and how many of them show.
var _words: PackedStringArray = PackedStringArray()
var _shown: float = 0.0
var _answer_label: Label


func _init() -> void:
	rng.randomize()
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	head.add_child(UiKit.icon("chat", 20, Palette.AMBER))
	_title = UiKit.label("", "HeadLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_title)
	var well: PanelContainer = UiKit.panel("Well")
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(well)
	_log = UiKit.column(Palette.S12)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll = UiKit.scroll(_log)
	well.add_child(_log_scroll)
	_start_label = UiKit.paragraph("Select a question below. The model answers as well as it can.",
			"DimLabel")
	_log.add_child(_start_label)
	body.add_child(UiKit.label("Ask a question", "CapsLabel"))
	_questions = UiKit.column(0)
	var list: ScrollContainer = UiKit.scroll(_questions)
	list.size_flags_vertical = Control.SIZE_FILL
	list.custom_minimum_size.y = 176.0
	body.add_child(list)


## The number of words in one second for a model of this quality.
static func words_per_second(quality: float) -> float:
	return SLOWEST + WORDS_FOR_QUALITY * clampf(quality, 0.0, 100.0)


## Starts a new talk if this is a different model.
func talk_to(model: AiModel) -> void:
	if _questions.get_child_count() == 0 and book != null:
		_make_questions()
	if model == _model:
		return
	_model = model
	_answer_label = null
	_words.clear()
	for child: Node in _log.get_children():
		if child != _start_label:
			_log.remove_child(child)
			child.queue_free()
	_start_label.visible = true
	_title.text = "Talk to %s" % model.name if model != null else "Chat"


func ask(question_id: String) -> void:
	if _model == null or book == null:
		return
	_finish()
	_start_label.visible = false
	_add_text(book.question(question_id), true)
	_words = book.answer(question_id, _model.quality, rng).split(" ", false)
	_shown = 0.0
	_answer_label = _add_text("", false)
	answered.emit()


## The part of the newest answer that shows now.
func answer_text() -> String:
	return "" if _answer_label == null else _answer_label.text


## Moves the answer by some seconds. `_process` calls it.
func advance(delta: float) -> void:
	if _answer_label == null or _words.is_empty():
		return
	_shown += delta * words_per_second(_model.quality)
	_show_words(mini(floori(_shown), _words.size()))
	if _shown >= float(_words.size()):
		_words.clear()


func _process(delta: float) -> void:
	if _words.is_empty() or not is_visible_in_tree():
		return
	advance(delta)
	_log_scroll.scroll_vertical = ceili(_log_scroll.get_v_scroll_bar().max_value)


func _show_words(count: int) -> void:
	var text: String = " ".join(_words.slice(0, count))
	if _answer_label.text != text:
		_answer_label.text = text


## Shows the rest of an answer at once.
func _finish() -> void:
	if not _words.is_empty():
		_show_words(_words.size())
		_words.clear()


func _add_text(text: String, is_player: bool) -> Label:
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left" if is_player else "margin_right", INDENT)
	var bubble: PanelContainer = UiKit.panel("Card" if is_player else "Toast")
	margin.add_child(bubble)
	var lines: VBoxContainer = UiKit.column(2)
	bubble.add_child(lines)
	var who: Label = UiKit.label("You" if is_player else _model.name, "SmallLabel")
	UiKit.tint(who, Palette.TEXT_DIM if is_player else Palette.AMBER)
	lines.add_child(who)
	var label: Label = UiKit.paragraph(text)
	lines.add_child(label)
	_log.add_child(margin)
	return label


func _make_questions() -> void:
	for id: String in book.ids():
		var line: Button = UiKit.button(book.question(id), "", "FlatButton")
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.add_theme_font_size_override("font_size", Palette.FONT_SMALL + 1)
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.clip_text = true
		line.pressed.connect(ask.bind(id))
		_questions.add_child(line)
